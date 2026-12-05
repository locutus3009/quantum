#!/usr/bin/env python3
"""Token-level lint for the Quantum library (CLAUDE.md §2, §5).

Role: a fast early warning with readable messages. It is the authoritative layer only for the
import rules and the index-file shape; the metaprogramming ban is enforced authoritatively by
the PARSE AUDIT (scripts/ParseAudit.lean, Lean's own parser), and kernel soundness by the axiom
audit and leanchecker. See the layer-authority table in CLAUDE.md §2.

Comments, docstrings and string/char literals are removed by a lexer that follows Lean's own
tokenizer (Lean/Parser/Basic.lean: `whitespace`, `finishCommentBlock`, `tokenFnAux`,
`strLitFnAux`, `charLitFnAux`, `rawStrLitFnAux`, `identFnAux`), so prose may mention forbidden
words. Exit code is nonzero on any violation.

Design: fail closed. Lean's token table is not known to this script (imports and local
`notation` extend it), so after a symbol, number or identifier that is not followed by
whitespace, the end of the current token is unknown until the next whitespace. Inside such an
"uncertain run" the lexer cannot tell whether `"`, `'x'`, `--`, `/-` or `«` opens a literal or
comment, or is part of a symbol token. Instead of guessing, it reports the position as a lint
failure (write a space before it). In an uncertain run every occurrence of a banned word counts,
whatever precedes it. Anything else the lexer cannot parse (unterminated comment or literal,
malformed char literal, a string containing `{`, which may be an interpolated string) also
fails. The one exception to "unknown token table" is DELIM_NEXT below: a short list of
delimiters whose tokens are known; it is verified against Lean's real token table by the TOKEN
AUDIT in scripts/check_integrity.sh, so a Mathlib bump that invalidates it fails `make check`.

Rules:
  Proven/, Statements/ : no sorry, admit, axiom, native_decide, and no metaprogramming or
                         kernel-bypass hooks (elab, macro, syntax, unsafe, extern, ...).
  Statements/          : additionally no theorem/lemma (definitions only).
  Conjectures/         : no sorry/admit (state hypotheses as `axiom`), no metaprogramming,
                         no private/protected axioms (names must stay checkable).
  Proven/, Statements/ : must not import Quantum.Conjectures.* or the root `Quantum`.
  Statements/          : must not import Quantum.Proven.* (statements come before proofs).
  index files          : only `module`, imports and comments (leanchecker crashes on
                         declaration-free modules, so index files are skipped by it and
                         must therefore contain nothing to check).

`python3 scripts/lint_lean.py --strip FILE` prints the stripped text (for debugging).
"""
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
INDEX_FILES = ["Quantum.lean", "Quantum/Proven.lean", "Quantum/Statements.lean",
               "Quantum/Conjectures.lean"]

META = ["elab", "elab_rules", "macro", "macro_rules", "syntax",
        "unsafe", "implemented_by", "extern", "initialize", "builtin_initialize",
        "run_cmd", "run_elab", "run_meta", "#eval", "#exit", "meta",
        "debug.skipKernelTC", "Lean.ofReduceBool", "ofReduceBool", "ofReduceNat",
        "trustCompiler", "native_decide", "decide!",
        # added after Pauli round 2 (PR #2); the PARSE AUDIT is authoritative, this is an
        # early warning with a readable message
        "run_tac", "by_elab", "binder_predicate", "simproc", "dsimproc", "simproc_decl",
        "dsimproc_decl", "declare_syntax_cat", "notation3"]
PROOF_HOLES = ["sorry", "admit"]

RULES = {
    "Proven": PROOF_HOLES + ["axiom"] + META,
    "Statements": PROOF_HOLES + ["axiom", "theorem", "lemma"] + META,
    "Conjectures": PROOF_HOLES + META,
}

# ---------------------------------------------------------------------------------------------
# Character classes, copied from Lean (Init/Meta/Defs.lean, Init/Data/Char/Basic.lean).
# `Char.isAlpha` / `isAlphanum` / `isDigit` are ASCII-only in Lean; Python's are not.

WHITESPACE = " \t\r\n"  # Char.isWhitespace (no Unicode spaces)

# Delimiters after which a new token certainly starts, unless the next character is one listed
# here: for each delimiter d, the second characters of all tokens longer than d that start with d.
# This is a claim about Lean's token table (Lean + Mathlib + this library, all scoped tokens
# activated). `scripts/check_integrity.sh` verifies it in Lean on every run (TOKEN AUDIT), and
# the lexer rejects string literals that could declare a local token starting with a delimiter.
DELIM_NEXT = {"(": "", ")": "₀", "[": "MPZ⋀S×T[|Xε", "]": "→'^_]", "{": ".", "}": "(_",
              "⟨": "", "⟩": "", "⦃": "", "⦄": "", ",": "+*"}


def is_ascii_alpha(c: str) -> bool:
    return ("a" <= c <= "z") or ("A" <= c <= "Z")


def is_digit(c: str) -> bool:
    return "0" <= c <= "9"


def is_letter_like(c: str) -> bool:
    v = ord(c)
    return ((0x3B1 <= v <= 0x3C9 and v != 0x3BB)
            or (0x391 <= v <= 0x3A9 and v not in (0x3A0, 0x3A3))
            or 0x3CA <= v <= 0x3FB
            or 0x1F00 <= v <= 0x1FFE
            or 0x2100 <= v <= 0x214F
            or 0x1D49C <= v <= 0x1D59F
            or (0x00C0 <= v <= 0x00FF and v not in (0xD7, 0xF7))
            or 0x0100 <= v <= 0x017F)


def is_subscript_alnum(c: str) -> bool:
    v = ord(c)
    return 0x2080 <= v <= 0x2089 or 0x2090 <= v <= 0x209C or 0x1D62 <= v <= 0x1D6A or v == 0x2C7C


def is_id_first(c: str) -> bool:
    return is_ascii_alpha(c) or c == "_" or is_letter_like(c)


def is_id_rest(c: str) -> bool:
    return (is_ascii_alpha(c) or is_digit(c) or c in "_'!?" or is_letter_like(c)
            or is_subscript_alnum(c))


def is_hex(c: str) -> bool:
    return is_digit(c) or ("a" <= c <= "f") or ("A" <= c <= "F")


# ---------------------------------------------------------------------------------------------
# Lexer


class LexError(Exception):
    def __init__(self, pos: int, msg: str):
        super().__init__(msg)
        self.pos, self.msg = pos, msg


def char_lit_end(src: str, i: int):
    """If a Lean char literal starts at src[i] == "'", return the index after it, else None
    (charLitFnAux + quotedCharFn)."""
    n = len(src)
    j = i + 1
    if j >= n:
        return None
    if src[j] == "\\":
        k = j + 1
        if k >= n:
            return None
        e = src[k]
        if e in "\\\"'rnt":
            k += 1
        elif e == "x":
            if not all(k + d < n and is_hex(src[k + d]) for d in (1, 2)):
                return None
            k += 3
        elif e == "u":
            if not all(k + d < n and is_hex(src[k + d]) for d in (1, 2, 3, 4)):
                return None
            k += 5
        else:
            return None
    else:
        k = j + 1
    return k + 1 if k < n and src[k] == "'" else None


def raw_str_hashes(src: str, i: int):
    """If a raw string literal r#…#"…"#…# starts at src[i] == 'r', return the number of #."""
    j = i + 1
    while j < len(src) and src[j] == "#":
        j += 1
    return j - i - 1 if j < len(src) and src[j] == '"' else None


def decode_str(body: str) -> str:
    """Value of a Lean string literal body (between the quotes); escapes as in quotedCharFn."""
    out, i, n = [], 0, len(body)
    while i < n:
        ch = body[i]
        if ch != "\\":
            out.append(ch); i += 1; continue
        e = body[i + 1] if i + 1 < n else ""
        if e in ("\\", '"', "'"):
            out.append(e); i += 2
        elif e in ("n", "t", "r"):
            out.append({"n": "\n", "t": "\t", "r": "\r"}[e]); i += 2
        elif e == "x":
            out.append(chr(int(body[i + 2:i + 4], 16))); i += 4
        elif e == "u":
            out.append(chr(int(body[i + 2:i + 6], 16))); i += 6
        elif e == "\n":  # string gap: backslash, newline, whitespace
            i += 2
            while i < n and body[i] in WHITESPACE:
                i += 1
        else:
            raise ValueError("invalid escape sequence")
    return "".join(out)


def check_str_value(pos: int, value: str):
    """Reject string literals that, used as a notation atom, would add a token that breaks the
    lexer's assumptions (`/-…` tokens, tokens starting with a delimiter)."""
    v = value.strip(WHITESPACE)  # Lean trims atoms (isValidAtom)
    if v.startswith("/-"):
        raise LexError(pos, "string literal starting with `/-` (as a notation atom it would "
                            "change how comments are lexed); not allowed")
    if len(v) > 1 and v[0] in DELIM_NEXT:
        raise LexError(pos, f"string literal starting with `{v[0]}` followed by more characters "
                            "(as a notation atom it would change how delimiters are lexed); "
                            "not allowed")


def comment_end(src: str, j: int):
    """finishCommentBlock 1, started at j: index after the matching `-/`, or None."""
    depth, n = 1, len(src)
    while depth:
        if j >= n:
            return None
        if src.startswith("-/", j):
            depth -= 1; j += 2
        elif src.startswith("/-", j):
            depth += 1; j += 2
        else:
            j += 1
    return j


class Lexed:
    def __init__(self):
        self.out = []      # stripped text; newlines preserved, so line numbers are unchanged
        self.idents = []   # (pos, [components]) identifiers that certainly start a token
        self.runs = []     # (pos, text) uncertain runs (token boundaries unknown)

    def blank(self, s: str):
        self.out.append("".join("\n" if ch == "\n" else " " for ch in s))


def lex(src: str) -> Lexed:
    n, i, L = len(src), 0, Lexed()
    # Invariant at the top of the loop: src[i] is at a certain token boundary (start of file,
    # after whitespace, after a literal or comment).
    while i < n:
        c = src[i]
        nxt = src[i + 1] if i + 1 < n else ""
        if c in WHITESPACE:
            L.out.append(c); i += 1; continue
        if c == "-" and nxt == "-":                       # line comment
            j = src.find("\n", i)
            j = n if j < 0 else j
            L.blank(src[i:j]); i = j; continue
        if c == "/" and nxt == "-":                       # block comment or doc comment
            # Lean skips the character after "/-" before it counts nesting (`whitespace`); for
            # `/--` and `/-!` the body starts after the token and plain whitespace
            # (docCommentOpen), which is the same position for nesting purposes.
            j = comment_end(src, i + 3)
            if j is None:
                raise LexError(i, "unterminated comment")
            L.blank(src[i:j]); i = j; continue
        if c == '"':                                      # string literal
            j = i + 1
            while True:
                if j >= n:
                    raise LexError(i, "unterminated string literal")
                if src[j] == "\\":
                    j += 2; continue
                if src[j] == '"':
                    break
                j += 1
            try:
                value = decode_str(src[i + 1:j])
            except (ValueError, IndexError):
                raise LexError(i, "invalid escape sequence in string literal")
            if "{" in src[i:j]:
                raise LexError(i, "string literal containing `{` (possibly an interpolated "
                                  "string, whose `{…}` parts are code); not allowed")
            check_str_value(i, value)
            L.blank(src[i:j + 1]); i = j + 1; continue
        if c == "'" and nxt != "'":                       # char literal
            j = char_lit_end(src, i)
            if j is None:
                raise LexError(i, "malformed character literal")
            L.blank(src[i:j]); i = j; continue
        if c == "r" and raw_str_hashes(src, i) is not None:  # raw string literal
            h = raw_str_hashes(src, i)
            close = '"' + "#" * h
            j = src.find(close, i + 2 + h)
            if j < 0:
                raise LexError(i, "unterminated raw string literal")
            check_str_value(i, src[i + 2 + h:j])
            L.blank(src[i:j + len(close)]); i = j + len(close); continue
        if c in DELIM_NEXT and (nxt == "" or nxt not in DELIM_NEXT[c]):  # delimiter token
            L.out.append(c); i += 1; continue
        start = i
        if c == "`" and (is_id_first(nxt) or nxt == "«"):  # name literal
            L.out.append("`"); i += 1
        if is_id_first(src[i]) or src[i] == "«":          # identifier (identFnAux)
            comps, pos = [], i
            while True:
                if src[i] == "«":
                    j = src.find("»", i + 1)
                    if j < 0:
                        raise LexError(i, "unterminated identifier escape «")
                    comps.append(src[i + 1:j]); i = j + 1
                else:
                    j = i + 1
                    while j < n and is_id_rest(src[j]):
                        j += 1
                    comps.append(src[i:j]); i = j
                if i + 1 < n and src[i] == "." and (is_id_first(src[i + 1]) or src[i + 1] == "«"):
                    i += 1; continue
                break
            raw = src[pos:i]
            L.out.append(".".join(comps) + "\n" * raw.count("\n"))
            L.idents.append((pos, comps))
            if i >= n or src[i] in WHITESPACE:
                continue
            start = i
        # Uncertain run: symbol, number, or anything glued to the previous token. Lean's token
        # table decides where tokens end; we only know that no token contains whitespace.
        j = start
        while j < n and src[j] not in WHITESPACE:
            ch = src[j]
            two = src[j:j + 2]
            bad = None
            if ch == '"':
                bad = '`"`'
            elif ch == "«":
                bad = "`«`"
            elif two in ("--", "/-"):
                bad = f"`{two}`"
            elif ch == "'" and j + 1 < n and src[j + 1] != "'" and char_lit_end(src, j):
                bad = "a character literal"
            if bad:
                raise LexError(j, f"{bad} glued to the preceding token: cannot tell whether "
                                  "it starts a literal/comment; insert a space before it")
            j += 1
        L.out.append(src[start:j]); L.runs.append((start, src[start:j]))
        i = j
    return L


# ---------------------------------------------------------------------------------------------
# Rules


def line_of(src: str, pos: int) -> int:
    return src.count("\n", 0, pos) + 1


def banned_hits(src: str, L: Lexed, banned):
    """Yield (pos, tok) for every banned token that Lean may read as that token."""
    for tok in banned:
        word = is_id_first(tok[0])
        parts = tok.split(".")
        if word:  # identifiers: a component sequence equal to the token's components
            for pos, comps in L.idents:
                for k in range(len(comps) - len(parts) + 1):
                    if comps[k:k + len(parts)] == parts:
                        yield pos, tok
                        break
        for pos, text in L.runs:  # uncertain runs: any occurrence, no look-behind
            k = text.find(tok)
            while k >= 0:
                end = k + len(tok)
                if not (word and end < len(text) and is_id_rest(text[end])):
                    yield pos + k, tok
                k = text.find(tok, k + 1)


IMPORT_RE = re.compile(r"^\s*((?:public|private|meta)\s+)*import\s+(all\s+)?([\w.']+)", re.M)
PRIVATE_AXIOM_RE = re.compile(r"(?<![\w.'])(private|protected)\s+(noncomputable\s+)?axiom(?![\w'])")


def lint_file(f: pathlib.Path, area, banned, errors):
    rel = f.relative_to(ROOT)
    src = f.read_text(encoding="utf-8")
    try:
        L = lex(src)
    except LexError as e:
        errors.append(f"{rel}:{line_of(src, e.pos)}: lexer: {e.msg}")
        return None
    code = "".join(L.out)
    assert code.count("\n") == src.count("\n")
    if area is None:
        return code
    for pos, tok in sorted(set(banned_hits(src, L, banned))):
        errors.append(f"{rel}:{line_of(src, pos)}: forbidden `{tok}` in {area}/")
    for m in IMPORT_RE.finditer(code):
        mod = m.group(3)
        ln = code[: m.start()].count("\n") + 1
        bad = (area in ("Proven", "Statements")
               and (mod == "Quantum" or mod.startswith("Quantum.Conjectures")))
        bad |= area == "Statements" and mod.startswith("Quantum.Proven")
        if bad:
            errors.append(f"{rel}:{ln}: {area}/ must not import {mod}")
    if area == "Conjectures":
        for m in PRIVATE_AXIOM_RE.finditer(code):
            errors.append(f"{rel}:{code[: m.start()].count(chr(10)) + 1}: "
                          "axioms in Conjectures/ must be public")
    return code


def main() -> int:
    if len(sys.argv) == 2 and sys.argv[1] == "--lean-delims":  # for the TOKEN AUDIT
        q = lambda t: '"' + t.replace("\\", "\\\\").replace('"', '\\"') + '"'
        print("[" + ", ".join(f"({q(d)}, {q(nx)})" for d, nx in DELIM_NEXT.items()) + "]")
        return 0
    if len(sys.argv) == 3 and sys.argv[1] == "--strip":
        print("".join(lex(pathlib.Path(sys.argv[2]).read_text(encoding="utf-8")).out), end="")
        return 0
    errors = []
    for area, banned in RULES.items():
        files = sorted((ROOT / "Quantum" / area).rglob("*.lean"))
        idx = ROOT / "Quantum" / f"{area}.lean"
        if idx.exists():
            files.append(idx)
        for f in files:
            lint_file(f, area, banned, errors)
    for rel in INDEX_FILES:
        f = ROOT / rel
        if not f.exists():
            errors.append(f"{rel}: index file missing"); continue
        code = lint_file(f, None, [], errors)
        if code is None:
            continue
        for ln, line in enumerate(code.split("\n"), 1):
            s = line.strip()
            if s and s != "module" and not IMPORT_RE.match(line):
                errors.append(f"{rel}:{ln}: index files may contain only `module` and imports")
    for e in errors:
        print("LINT FAIL:", e)
    if not errors:
        print("LINT OK")
    return 1 if errors else 0


if __name__ == "__main__":
    sys.exit(main())
