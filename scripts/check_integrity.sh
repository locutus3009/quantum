#!/usr/bin/env bash
# Enforces the integrity rules in CLAUDE.md. Exit code is nonzero on any violation.
set -euo pipefail
cd "$(dirname "$0")/.."
fail=0

# 1. Quantum/Proven/ does not import Quantum.Conjectures.
if grep -rnE '^import\s+Quantum\.Conjectures' Quantum/Proven Quantum/Proven.lean; then
  echo "FAIL: Quantum/Proven imports Quantum.Conjectures" >&2; fail=1
fi

# 2. Every axiom in Quantum/Conjectures/ is listed in CLAUDE.md.
while IFS= read -r name; do
  if ! grep -q "\`$name\`" CLAUDE.md; then
    echo "FAIL: axiom $name not listed in CLAUDE.md" >&2; fail=1
  fi
done < <(grep -rhoE '^\s*axiom\s+[A-Za-z0-9_.'"'"']+' Quantum/Conjectures | awk '{print $2}')

# 3. The build succeeds, and no `sorry` warning appears anywhere.
out=$(lake build 2>&1) || { echo "$out"; echo "FAIL: lake build" >&2; exit 1; }
if grep -qE "declaration uses .sorry." <<<"$out"; then
  grep -E "declaration uses .sorry." <<<"$out"; echo "FAIL: sorry in build" >&2; fail=1
fi

# 4. Axiom audit: Quantum.Proven depends only on propext, Classical.choice, Quot.sound.
#    Catches sorry (sorryAx), admit, and user-declared axioms, including transitive use.
{
  echo "module"; echo "public import Lean.Elab.Command"
  find Quantum/Proven -name '*.lean' | sort | sed -e 's|\.lean$||' -e 's|/|.|g' -e 's|^|import all |'
  cat scripts/AxiomAudit.lean.in
} > .lake/AxiomAudit.lean
audit=$(lake env lean .lake/AxiomAudit.lean 2>&1) || true
echo "$audit"
grep -q "AXIOM AUDIT OK" <<<"$audit" || { echo "FAIL: axiom audit" >&2; fail=1; }

[ "$fail" -eq 0 ] && echo "OK: integrity checks passed"
exit "$fail"
