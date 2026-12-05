#!/usr/bin/env python3
"""Token-level lint for the Quantum library (CLAUDE.md §2, §5).

Comments, docstrings and string literals are stripped before matching, so prose may
mention forbidden words. Exit code is nonzero on any violation.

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
        "debug.skipKernelTC", "Lean.ofReduceBool", "native_decide", "decide!"]
PROOF_HOLES = ["sorry", "admit"]

RULES = {
    "Proven": PROOF_HOLES + ["axiom"] + META,
    "Statements": PROOF_HOLES + ["axiom", "theorem", "lemma"] + META,
    "Conjectures": PROOF_HOLES + META,
}


def strip(src: str) -> str:
    """Remove nested block comments, line comments and string literals, keeping newlines."""
    out, i, depth, n = [], 0, 0, len(src)
    while i < n:
        if src.startswith("/-", i):
            depth += 1; i += 2; continue
        if depth and src.startswith("-/", i):
            depth -= 1; i += 2; continue
        if depth:
            out.append("\n" if src[i] == "\n" else " "); i += 1; continue
        if src.startswith("--", i):
            while i < n and src[i] != "\n":
                i += 1
            continue
        if src[i] == '"':
            i += 1
            while i < n and src[i] != '"':
                i += 2 if src[i] == "\\" else 1
            i += 1; out.append('""'); continue
        out.append(src[i]); i += 1
    return "".join(out)


def token_re(tok: str) -> re.Pattern:
    return re.compile(r"(?<![\w.'#!])" + re.escape(tok) + r"(?![\w'!])")


IMPORT_RE = re.compile(r"^\s*((?:public|private|meta)\s+)*import\s+(all\s+)?([\w.']+)", re.M)


def main() -> int:
    errors = []
    for area, banned in RULES.items():
        files = sorted((ROOT / "Quantum" / area).rglob("*.lean"))
        idx = ROOT / "Quantum" / f"{area}.lean"
        if idx.exists():
            files.append(idx)
        for f in files:
            rel = f.relative_to(ROOT)
            code = strip(f.read_text())
            lines = code.split("\n")
            for tok in banned:
                rx = token_re(tok)
                for ln, line in enumerate(lines, 1):
                    if rx.search(line):
                        errors.append(f"{rel}:{ln}: forbidden `{tok}` in {area}/")
            for m in IMPORT_RE.finditer(code):
                mod = m.group(3)
                ln = code[: m.start()].count("\n") + 1
                bad = (area in ("Proven", "Statements")
                       and (mod == "Quantum" or mod.startswith("Quantum.Conjectures")))
                bad |= area == "Statements" and mod.startswith("Quantum.Proven")
                if bad:
                    errors.append(f"{rel}:{ln}: {area}/ must not import {mod}")
            if area == "Conjectures":
                for ln, line in enumerate(lines, 1):
                    if re.search(r"(?<![\w.])(private|protected)\s+(noncomputable\s+)?axiom\b", line):
                        errors.append(f"{rel}:{ln}: axioms in Conjectures/ must be public")
    for rel in INDEX_FILES:
        f = ROOT / rel
        if not f.exists():
            errors.append(f"{rel}: index file missing"); continue
        for ln, line in enumerate(strip(f.read_text()).split("\n"), 1):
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
