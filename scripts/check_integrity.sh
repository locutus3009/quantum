#!/usr/bin/env bash
# Enforces the integrity rules in CLAUDE.md §2. Exit code is nonzero on any violation.
# Steps: lint → build → parse audit → generated Lean library audit → registry vs CLAUDE.md §6
#        → leanchecker. Which layer is authoritative for which rule: CLAUDE.md §2.
set -uo pipefail
cd "$(dirname "$0")/.."
fail=0
LEANCHECKER=${LEANCHECKER:-$(command -v leanchecker || echo /opt/lean/bin/leanchecker)}

# 1. Token lint (fail-closed lexer strips comments/literals): sorry/admit/axiom/metaprogramming
#    bans, forbidden imports, index-file shape. See scripts/lint_lean.py.
# SKIP_LINT=1 is for scripts/test_integrity.sh only (tests that deeper layers work alone).
if [ "${SKIP_LINT:-0}" != 1 ]; then python3 scripts/lint_lean.py || fail=1; fi

# 2. Build; any `declaration uses sorry` warning anywhere is a failure.
out=$(lake build 2>&1) || { echo "$out" | grep -vE '^trace'; echo "FAIL: lake build" >&2; exit 1; }
if grep -qE "declaration uses .sorry." <<<"$out"; then
  grep -E "declaration uses .sorry." <<<"$out"; echo "FAIL: sorry in build" >&2; fail=1
fi

# 2b. PARSE AUDIT (scripts/ParseAudit.lean): every Proven/Statements file is parsed by Lean's
#     own parser, command by command, in the library's environment (and elaborated after the
#     check, because notation changes later parsing). Commands must be in an allowlist; known
#     meta-escape tactics/terms/attributes/options are denied. Authoritative for the
#     metaprogramming ban (CLAUDE.md §2). Uses the package's leanOptions from lakefile.toml.
popts=$(python3 -c '
import tomllib
def flat(d, p=""):  # TOML dotted keys (pp.unicode.fun) arrive as nested tables
    for k, v in d.items():
        yield from flat(v, p + k + ".") if isinstance(v, dict) else [(p + k, v)]
o = tomllib.load(open("lakefile.toml", "rb")).get("leanOptions", {})
print(" ".join("-D%s=%s" % (k, str(v).lower() if isinstance(v, bool) else v) for k, v in flat(o)))')
pfiles=$(for a in Proven Statements; do
  { find "Quantum/$a" -name '*.lean'; echo "Quantum/$a.lean"; } | sort | sed "s|^|$a:|"; done)
# One process per file: Lean cannot import a second environment into the same process.
for pf in $pfiles; do
  # shellcheck disable=SC2086
  paudit=$(lake env lean --run scripts/ParseAudit.lean $popts "$pf" 2>&1)
  grep -q "^PARSE AUDIT OK" <<<"$paudit" || { echo "$paudit" | tail -5; echo "FAIL: parse audit ($pf)" >&2; fail=1; }
done
echo "PARSE AUDIT done: $(wc -w <<<"$pfiles") files"

# 3. Library audit in Lean (axioms, transitive imports, orphans, registry, manuscript markers).
mods=$( { echo Quantum.lean; find Quantum -name '*.lean'; } | sort | sed -e 's|\.lean$||' -e 's|/|.|g')
names() {  # extract \marker{Name} occurrences from the manuscript (macros.tex excluded)
  grep -rhoE "\\\\$1\{[^}]+\}" manuscript --include='*.tex' --exclude=macros.tex \
    | sed -E "s/^\\\\$1\{(.*)\}$/\1/" | sort -u | sed 's/^/`/' | paste -sd, -
}
{
  echo "module"
  echo "public import Lean.Elab.Command"
  echo "public meta import Lean.Compiler.ExternAttr"         # for the META AUDIT (3c)
  echo "public meta import Lean.Compiler.ImplementedByAttr"
  # Only modules that exist as built oleans can be imported; orphans are reported by the audit.
  for m in $mods; do
    [ -f ".lake/build/lib/lean/$(tr . / <<<"$m").olean" ] && echo "import all $m"
  done
  echo "meta def expectedModules : List Lean.Name := [$(sed 's/^/`/' <<<"$mods" | paste -sd, -)]"
  echo "meta def markerProven : List Lean.Name := [$(names proven)]"
  echo "meta def markerStmt : List Lean.Name := [$(names stmt)]"
  echo "meta def markerConj : List Lean.Name := [$(names conj)]"
  cat scripts/AxiomAudit.lean.in
  # 3b. TOKEN AUDIT: the lint's assumptions about Lean's token table (DELIM_NEXT, no `/-…`
  #     tokens besides `/--`, `/-!`) hold for every token of the library's environment, with
  #     all scoped tokens activated. 3c. META AUDIT: the metaprogramming ban, checked on the
  #     environment (independent of the lint's lexer): no unsafe, extern, implemented_by,
  #     IO/elaborator-typed constants, and no `meta` constants except the ParserDescr/Macro/
  #     Unexpander that `notation` generates. (`macro`, `#eval`, `run_cmd` leave nothing that
  #     differs from `notation`, or nothing at all; for them the lint is the check.)
  echo "meta def lintDelimNext : List (String × String) := $(python3 scripts/lint_lean.py --lean-delims)"
  cat <<'LEAN'

elab "#audit_tokens" : command => do
  let mut env ← getEnv
  let st := Parser.parserExtension.ext.getState (asyncMode := .local) env
  for (ns, _) in st.scopedEntries.map.toList do
    env := Parser.parserExtension.activateScoped env ns
  let tks := (Parser.getTokenTable env).values
  let mut bad : Array String := #[]
  for t in tks do
    if t.startsWith "/-" && t != "/--" && t != "/-!" then bad := bad.push t
    for (d, nexts) in lintDelimNext do
      if t.startsWith d && t.length > d.length then
        unless nexts.contains (t.drop d.length).toString.front do bad := bad.push t
  if bad.isEmpty then logInfo m!"TOKEN AUDIT OK: {tks.size} tokens"
  else logError m!"TOKEN AUDIT FAIL: tokens {bad} break the assumptions of scripts/lint_lean.py (DELIM_NEXT)"

meta def metaTypeOk : List Name :=
  [``Lean.ParserDescr, ``Lean.TrailingParserDescr, ``Lean.Macro, ``Lean.PrettyPrinter.Unexpander]
meta def effectPrefixes : List Name :=
  [`IO, `EIO, `BaseIO, `ST, `Lean.Elab, `Lean.Meta, `Lean.Core, `Lean.CoreM, `Lean.MetaM,
   `Lean.Environment, `Lean.MacroM]

elab "#audit_meta" : command => do
  let env ← getEnv
  let mut errs : Array MessageData := #[]
  for (n, ci) in env.constants.toList do
    let some mod := moduleOf env n | continue
    unless isAudited mod do continue
    let head := ci.type.getForallBody.getAppFn.constName?
    if ci.isUnsafe then errs := errs.push m!"META AUDIT FAIL: {n} is unsafe"
    if isExtern env n then errs := errs.push m!"META AUDIT FAIL: {n} is @[extern]"
    if (Compiler.implementedByAttr.getParam? env n).isSome then
      errs := errs.push m!"META AUDIT FAIL: {n} has @[implemented_by]"
    if isMarkedMeta env n && !(head.any metaTypeOk.contains) then
      errs := errs.push m!"META AUDIT FAIL: {n} is a meta definition (type {ci.type})"
    let effects := ci.type.getUsedConstants.filter fun c => effectPrefixes.any (·.isPrefixOf c)
    unless effects.isEmpty do
      errs := errs.push m!"META AUDIT FAIL: {n} has an effectful/elaborator type ({effects.toList})"
  if errs.isEmpty then logInfo m!"META AUDIT OK"
  else for e in errs do logError e

#audit_tokens
#audit_meta
LEAN
} > .lake/AxiomAudit.lean
audit=$(lake env lean .lake/AxiomAudit.lean 2>&1)
sed 's|^\.lake/AxiomAudit\.lean:[0-9:]* ||' <<<"$audit" | grep -v '^REGISTRY_AXIOM'
grep -q "LIBRARY AUDIT OK" <<<"$audit" || { echo "FAIL: library audit" >&2; fail=1; }
grep -q "TOKEN AUDIT OK" <<<"$audit" || { echo "FAIL: token audit" >&2; fail=1; }
grep -q "META AUDIT OK" <<<"$audit" || { echo "FAIL: meta audit" >&2; fail=1; }

# 4. Registry: axioms in Quantum.Conjectures.* ⟷ rows of the CLAUDE.md §6 table (first column).
declared=$(grep -oE 'REGISTRY_AXIOM \S+' <<<"$audit" | awk '{print $2}' | sort -u)
registered=$(awk '/^## 6\./{f=1;next} /^## /{f=0} f' CLAUDE.md \
  | grep -oE '^\| *`[^`]+`' | sed -E 's/^\| *`([^`]+)`/\1/' | sort -u)
for a in $(comm -23 <(echo "$declared") <(echo "$registered")); do
  echo "FAIL: axiom $a is not registered in CLAUDE.md §6" >&2; fail=1; done
for a in $(comm -13 <(echo "$declared") <(echo "$registered")); do
  echo "FAIL: CLAUDE.md §6 lists $a, which is not an axiom in Quantum.Conjectures" >&2; fail=1; done

# 5. Independent kernel re-check of every non-index module (catches debug.skipKernelTC and
#    other routes that add declarations without kernel checking). Index files contain only
#    imports (enforced by the lint) and are skipped: leanchecker segfaults on them.
for m in $mods; do
  case $m in Quantum|Quantum.Proven|Quantum.Statements|Quantum.Conjectures) continue;; esac
  if ! res=$(lake env "$LEANCHECKER" "$m" 2>&1); then
    echo "$res" | tail -5; echo "FAIL: leanchecker rejected $m" >&2; fail=1
  fi
done

[ "$fail" -eq 0 ] && echo "OK: integrity checks passed"
exit "$fail"
