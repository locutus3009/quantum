#!/usr/bin/env bash
# Enforces the integrity rules in CLAUDE.md §2. Exit code is nonzero on any violation.
# Steps: lint → build → generated Lean library audit → registry vs CLAUDE.md §6 → leanchecker.
set -uo pipefail
cd "$(dirname "$0")/.."
fail=0
LEANCHECKER=${LEANCHECKER:-$(command -v leanchecker || echo /opt/lean/bin/leanchecker)}

# 1. Token lint (comments/strings stripped): sorry/admit/axiom/metaprogramming bans,
#    forbidden imports, index-file shape. See scripts/lint_lean.py.
# SKIP_LINT=1 is for scripts/test_integrity.sh only (tests that deeper layers work alone).
if [ "${SKIP_LINT:-0}" != 1 ]; then python3 scripts/lint_lean.py || fail=1; fi

# 2. Build; any `declaration uses sorry` warning anywhere is a failure.
out=$(lake build 2>&1) || { echo "$out" | grep -vE '^trace'; echo "FAIL: lake build" >&2; exit 1; }
if grep -qE "declaration uses .sorry." <<<"$out"; then
  grep -E "declaration uses .sorry." <<<"$out"; echo "FAIL: sorry in build" >&2; fail=1
fi

# 3. Library audit in Lean (axioms, transitive imports, orphans, registry, manuscript markers).
mods=$( { echo Quantum.lean; find Quantum -name '*.lean'; } | sort | sed -e 's|\.lean$||' -e 's|/|.|g')
names() {  # extract \marker{Name} occurrences from the manuscript (macros.tex excluded)
  grep -rhoE "\\\\$1\{[^}]+\}" manuscript --include='*.tex' --exclude=macros.tex \
    | sed -E "s/^\\\\$1\{(.*)\}$/\1/" | sort -u | sed 's/^/`/' | paste -sd, -
}
{
  echo "module"
  echo "public import Lean.Elab.Command"
  # Only modules that exist as built oleans can be imported; orphans are reported by the audit.
  for m in $mods; do
    [ -f ".lake/build/lib/lean/$(tr . / <<<"$m").olean" ] && echo "import all $m"
  done
  echo "meta def expectedModules : List Lean.Name := [$(sed 's/^/`/' <<<"$mods" | paste -sd, -)]"
  echo "meta def markerProven : List Lean.Name := [$(names proven)]"
  echo "meta def markerStmt : List Lean.Name := [$(names stmt)]"
  echo "meta def markerConj : List Lean.Name := [$(names conj)]"
  cat scripts/AxiomAudit.lean.in
} > .lake/AxiomAudit.lean
audit=$(lake env lean .lake/AxiomAudit.lean 2>&1)
sed 's|^\.lake/AxiomAudit\.lean:[0-9:]* ||' <<<"$audit" | grep -v '^REGISTRY_AXIOM'
grep -q "LIBRARY AUDIT OK" <<<"$audit" || { echo "FAIL: library audit" >&2; fail=1; }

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
