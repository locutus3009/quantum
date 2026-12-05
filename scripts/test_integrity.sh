#!/usr/bin/env bash
# Negative tests for scripts/check_integrity.sh: each case injects one violation into a clean
# tree and expects the check to fail with a specific message. Run on a clean worktree:
#   ./scripts/test_integrity.sh        (≈ 1–2 min)
set -uo pipefail
cd "$(dirname "$0")/.."
git diff --quiet && git diff --cached --quiet || { echo "needs a clean worktree" >&2; exit 2; }
restore() {
  git checkout -q -- Quantum.lean Quantum/Proven.lean Quantum/Statements.lean Quantum/Conjectures.lean CLAUDE.md
  rm -f Quantum/Proven/T_*.lean Quantum/Statements/T_*.lean Quantum/Conjectures/T_*.lean manuscript/chapters/zz-test.tex
}
trap restore EXIT
pass=0; failn=0
# case NAME EXPECTED_REGEX [SKIP_LINT]; the setup has already been done by the caller
expect() {
  local name=$1 rx=$2
  out=$(SKIP_LINT=${3:-0} ./scripts/check_integrity.sh 2>&1); rc=$?
  if [ $rc -ne 0 ] && grep -qE "$rx" <<<"$out"; then echo "PASS  $name"; pass=$((pass+1))
  else echo "FAIL  $name (rc=$rc, expected /$rx/)"; echo "$out" | tail -5 | sed 's/^/      /'; failn=$((failn+1)); fi
  restore
}
hdr='module
public import Mathlib.Init
public section'
addp() { echo "public import Quantum.Proven.$1" >> Quantum/Proven.lean; }

printf '%s\ntheorem tBad : (1:Nat) = 2 := by sorry\nend\n' "$hdr" > Quantum/Proven/T_Sorry.lean; addp T_Sorry
expect "sorry in Proven (lint)" "forbidden .sorry."
printf '%s\ntheorem tBad : (1:Nat) = 2 := by sorry\nend\n' "$hdr" > Quantum/Proven/T_Sorry.lean; addp T_Sorry
expect "sorry in Proven (build + audit only)" "sorry in build" 1

printf 'module\npublic import Quantum.Conjectures\n' > Quantum/Proven/T_Imp.lean; addp T_Imp
expect "public import of Conjectures (lint)" "must not import Quantum.Conjectures"
printf 'module\npublic import Quantum.Conjectures.Registry\npublic section\ndef tX : Nat := 1\nend\n' > Quantum/Proven/T_Imp.lean; addp T_Imp
expect "transitive Conjectures import (Lean audit)" "IMPORT FAIL" 1

printf '%s\n@[simp] axiom tAx : (1:Nat) = 2\nend\n' "$hdr" > Quantum/Proven/T_Ax.lean; addp T_Ax
expect "attributed axiom in Proven (Lean audit)" "AXIOM AUDIT FAIL" 1
printf '%s\nprivate axiom tAx : False\nprivate theorem tUse : (1:Nat) = 2 := tAx.elim\nend\n' "$hdr" > Quantum/Proven/T_Ax.lean; addp T_Ax
expect "private axiom used privately (Lean audit)" "AXIOM AUDIT FAIL.*tUse" 1

printf '%s\nnamespace Quantum.Conjectures.T\n@[simp] axiom unregistered : (1:Nat) = 1\nend Quantum.Conjectures.T\nend\n' "$hdr" > Quantum/Conjectures/T_Reg.lean
echo "public import Quantum.Conjectures.T_Reg" >> Quantum/Conjectures.lean
expect "unregistered axiom" "axiom Quantum.Conjectures.T.unregistered is not registered"
sed -i 's/^| \*(none yet)\* | | | |$/| `Quantum.Conjectures.T.ghost` | test | open | test |/' CLAUDE.md
expect "registry lists a nonexistent axiom" "lists Quantum.Conjectures.T.ghost"

printf '%s\ndef tOrphan : Nat := 1\nend\n' "$hdr" > Quantum/Proven/T_Orphan.lean
expect "orphan file" "ORPHAN FAIL: Quantum.Proven.T_Orphan"

printf '%s\ntheorem tThm : True := trivial\nend\n' "$hdr" > Quantum/Statements/T_Thm.lean
echo "public import Quantum.Statements.T_Thm" >> Quantum/Statements.lean
expect "theorem in Statements (lint)" "forbidden .theorem. in Statements"

printf '\\proven{Quantum.Nope.missing} \\conj{Quantum.Smoke.zeta_two}\n' > manuscript/chapters/zz-test.tex
expect "bad manuscript markers" "MARKER FAIL.*Quantum.Nope.missing"

cat > Quantum/Proven/T_Evil.lean <<'LEAN'
module
public import Mathlib.Init
public meta import Lean.Elab.Command
open Lean Elab Command
elab "#evil" : command => liftCoreM do
  let tv : TheoremVal := { name := `Quantum.tEvil, levelParams := [], type := mkConst `False, value := mkConst `Nat.zero }
  withOptions (fun o => debug.skipKernelTC.set o true) do
    addDecl (Declaration.thmDecl tv)
#evil
LEAN
addp T_Evil
expect "kernel bypass via debug.skipKernelTC (lint)" "forbidden .elab."
cat > Quantum/Proven/T_Evil.lean <<'LEAN'
module
public import Mathlib.Init
public meta import Lean.Elab.Command
open Lean Elab Command
elab "#evil" : command => liftCoreM do
  let tv : TheoremVal := { name := `Quantum.tEvil, levelParams := [], type := mkConst `False, value := mkConst `Nat.zero }
  withOptions (fun o => debug.skipKernelTC.set o true) do
    addDecl (Declaration.thmDecl tv)
#evil
LEAN
addp T_Evil
expect "kernel bypass via debug.skipKernelTC (leanchecker)" "leanchecker rejected Quantum.Proven.T_Evil" 1

printf 'module\npublic import Quantum.Proven.Smoke\ndef tIdx : Nat := 1\n' > Quantum/Proven.lean
expect "declaration in index file (lint)" "index files may contain only"

echo "---- $pass passed, $failn failed"
[ $failn -eq 0 ]
