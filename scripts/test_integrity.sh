#!/usr/bin/env bash
# Negative tests for scripts/check_integrity.sh: each case injects one violation into a clean
# tree and expects the check to fail with a specific message. Run on a clean worktree:
#   ./scripts/test_integrity.sh        (serial, about 6–8 min; author-run, not a gate: CLAUDE.md §2)
set -uo pipefail
cd "$(dirname "$0")/.."
git diff --quiet && git diff --cached --quiet || { echo "needs a clean worktree" >&2; exit 2; }
restore() {
  git checkout -q -- Quantum.lean Quantum/Proven.lean Quantum/Statements.lean Quantum/Conjectures.lean CLAUDE.md
  rm -f Quantum/Proven/T_*.lean Quantum/Statements/T_*.lean Quantum/Conjectures/T_*.lean manuscript/chapters/zz-test.tex
  rm -rf Quantum/T_Unaudited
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

mkdir -p Quantum/Statements   # tracked (README.md), but do not depend on it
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

# ---- Lexer desynchronisation (Pauli round 1, PR #2). Each file builds in Lean; the old
#      stripper saw no `macro` / `#eval` / option in it. Lean's reading is in the comments.
# Char literal '"' (Lean: char literal; old stripper: start of a string up to the next ").
cat > Quantum/Proven/T_Hide.lean <<'LEAN'
module
public import Mathlib.Init
public section
def q : Char := '"'
macro "tHidden" : term => `(1)
def usesMacro : Nat := tHidden
def r : String := "x"
end
LEAN
addp T_Hide
expect "macro hidden behind char literal '\"' (lint)" "T_Hide.lean:5: forbidden .macro."
# Char literal with an escaped quote.
cat > Quantum/Proven/T_Hide.lean <<'LEAN'
module
public import Mathlib.Init
public section
def q : Char := '\"'
macro "tHidden" : term => `(1)
def usesMacro : Nat := tHidden
def r : String := "x"
end
LEAN
addp T_Hide
expect "macro hidden behind char literal '\\\"' (lint)" "T_Hide.lean:5: forbidden .macro."
# Raw string r"\" (no escapes in raw strings; old stripper read \" as an escaped quote).
cat > Quantum/Proven/T_Hide.lean <<'LEAN'
module
public import Mathlib.Init
public section
def s : String := r"\"
macro "tR" : term => `(2)
def usesR : Nat := tR
def t : String := "y"
end
LEAN
addp T_Hide
expect "macro hidden behind raw string (lint)" "T_Hide.lean:5: forbidden .macro."
# Nested comments: Lean skips the character after "/-", so "/-/-" opens one level, not two.
cat > Quantum/Proven/T_Hide.lean <<'LEAN'
module
public import Mathlib.Init
public section
/-/- -/ macro "tN" : term => `(4)
/- -/
def usesN : Nat := tN
end
LEAN
addp T_Hide
expect "macro after /-/- comment (lint)" "T_Hide.lean:4: forbidden .macro."
# Multi-line string: line numbers must stay right.
cat > Quantum/Proven/T_Hide.lean <<'LEAN'
module
public import Mathlib.Init
public section
def s : String := "a
b
c"
theorem tS : (1 : Nat) = 1 := by sorry
end
LEAN
addp T_Hide
expect "line numbers after a multi-line string (lint)" "T_Hide.lean:7: forbidden .sorry."
# Escaped identifier: «debug».skipKernelTC is the option debug.skipKernelTC.
cat > Quantum/Proven/T_Hide.lean <<'LEAN'
module
public import Mathlib.Init
public section
set_option «debug».skipKernelTC true in
theorem tK : (1 : Nat) = 1 := rfl
end
LEAN
addp T_Hide
expect "escaped option name «debug».skipKernelTC (lint)" "forbidden .debug.skipKernelTC."
# `#eval` glued to a number / an identifier: Lean runs both (#eval is a symbol token).
cat > Quantum/Proven/T_Hide.lean <<'LEAN'
module
public import Mathlib.Init
public section
def a : Nat := 1#eval "ran"
def b : Nat := 2
#evalb
end
LEAN
addp T_Hide
expect "#eval glued to the previous / next token (lint)" "T_Hide.lean:6: forbidden .#eval."
# Fail closed: a quote glued to a symbol may belong to a token (e.g. Mathlib's `]'`).
printf '%s\ndef tG : Nat := (1)\x27"\x27\nend\n' "$hdr" > Quantum/Proven/T_Hide.lean; addp T_Hide
expect "quote glued to a symbol token (lint, fail closed)" "glued to the preceding token"
# Fail closed: `{` in a string may be an interpolation hole (code).
printf '%s\ndef tI : String := s! "{(1 : Nat)}"\nend\n' "$hdr" > Quantum/Proven/T_Hide.lean; addp T_Hide
expect "possible interpolated string (lint, fail closed)" "possibly an interpolated"

# ---- Token audit: a token starting with a delimiter would invalidate the lexer's DELIM_NEXT.
printf '%s\nnotation "(x" => (1 : Nat)\ndef tT : Nat := (x\nend\n' "$hdr" > Quantum/Proven/T_Tok.lean; addp T_Tok
expect "notation atom starting with a delimiter (lint)" "string literal starting with .\(."
printf '%s\nnotation "(x" => (1 : Nat)\ndef tT : Nat := (x\nend\n' "$hdr" > Quantum/Proven/T_Tok.lean; addp T_Tok
expect "token starting with a delimiter (TOKEN AUDIT)" "TOKEN AUDIT FAIL" 1

# ---- Meta audit (environment level, independent of the lexer).
printf '%s\nunsafe def tU : Nat := 4\nend\n' "$hdr" > Quantum/Proven/T_Meta.lean; addp T_Meta
expect "unsafe definition (META AUDIT)" "META AUDIT FAIL: .*tU is unsafe" 1
printf 'module\npublic import Mathlib.Init\npublic meta import Lean.Elab.Command\npublic section\nmeta def tM : Nat := 3\nend\n' > Quantum/Proven/T_Meta.lean; addp T_Meta
expect "meta definition (META AUDIT)" "META AUDIT FAIL: .*tM is a meta definition" 1
printf 'module\npublic import Mathlib.Init\npublic section\ninitialize tRef : IO.Ref Nat ← IO.mkRef 0\nend\n' > Quantum/Proven/T_Meta.lean; addp T_Meta
expect "initialize (META AUDIT)" "META AUDIT FAIL: .*effectful" 1

# ---- Parse audit (Lean's own parser; authoritative for the metaprogramming ban). Pauli round 2:
#      run_tac and binder_predicate passed all layers. Each case: once with the lint (early
#      warning), once with SKIP_LINT=1 (the parse audit alone must catch it).
rt='module
public import Mathlib.Init
public meta import Lean.Elab.Tactic
public section
theorem tRt : True := by
  run_tac do IO.println "run_tac ran"; Lean.Elab.Tactic.evalTactic (← `(tactic| trivial))
end'
echo "$rt" > Quantum/Proven/T_Rt.lean; addp T_Rt
expect "run_tac (lint)" "forbidden .run_tac."
echo "$rt" > Quantum/Proven/T_Rt.lean; addp T_Rt
expect "run_tac (PARSE AUDIT)" "PARSE AUDIT FAIL: .*T_Rt.lean:6: forbidden syntax .Lean.Parser.Tactic.runTac." 1
bp='module
public import Mathlib.Init
public section
binder_predicate x " >>> " y:term => `($x > $y)
end'
echo "$bp" > Quantum/Proven/T_Bp.lean; addp T_Bp
expect "binder_predicate (lint)" "forbidden .binder_predicate."
echo "$bp" > Quantum/Proven/T_Bp.lean; addp T_Bp
expect "binder_predicate (PARSE AUDIT)" "binderPredicate. is not in the allowlist" 1
# Commands the lint used to be the only check for:
printf 'module\npublic import Mathlib.Init\npublic section\nmacro "tM" : term => `(1)\ndef tUse : Nat := tM\nend\n' > Quantum/Proven/T_Pa.lean; addp T_Pa
expect "macro (PARSE AUDIT)" "Command.macro. is not in the allowlist" 1
printf 'module\npublic import Mathlib.Init\npublic section\n#eval IO.println "eval ran"\nend\n' > Quantum/Proven/T_Pa.lean; addp T_Pa
expect "#eval (PARSE AUDIT)" "Command.eval. is not in the allowlist" 1
printf 'module\npublic import Mathlib.Init\npublic meta import Lean.Elab.Command\npublic section\nrun_cmd Lean.logInfo "x"\nend\n' > Quantum/Proven/T_Pa.lean; addp T_Pa
expect "run_cmd (PARSE AUDIT)" "runCmd. is not in the allowlist" 1
printf 'module\npublic import Mathlib.Init\npublic section\ndef tBe : Nat := by_elab return Lean.mkNatLit 1\nend\n' > Quantum/Proven/T_Pa.lean; addp T_Pa
expect "by_elab (PARSE AUDIT)" "forbidden syntax .Lean.byElab." 1
printf 'module\npublic import Mathlib.Init\npublic section\nsimproc tSp (Nat.succ _) := fun _ => return .continue\nend\n' > Quantum/Proven/T_Pa.lean; addp T_Pa
expect "simproc declaration (PARSE AUDIT)" "Simproc.* is not in the allowlist" 1
printf 'module\npublic import Mathlib.Util.Notation3\npublic section\nnotation3 "⟪" x "⟫" => x + 1\nend\n' > Quantum/Proven/T_Pa.lean; addp T_Pa
expect "notation3 (PARSE AUDIT)" "notation3. is not in the allowlist" 1
printf '%s\ntheorem tThm : True := trivial\nend\n' "$hdr" > Quantum/Statements/T_Thm.lean
echo "public import Quantum.Statements.T_Thm" >> Quantum/Statements.lean
expect "theorem in Statements (PARSE AUDIT)" "theorem. in Statements/" 1
printf 'module\npublic import Quantum.Proven.Smoke\npublic section\ndef tS : Nat := 1\nend\n' > Quantum/Statements/T_Imp.lean
echo "public import Quantum.Statements.T_Imp" >> Quantum/Statements.lean
expect "Statements imports Proven (PARSE AUDIT)" "Statements/ must not import Quantum.Proven.Smoke" 1

# ---- Pauli round 3. 3.1: an unaudited Quantum.* module (outside Proven/Statements/Conjectures)
#      imported by Proven would smuggle in commands the allowlist never sees.
mkdir -p Quantum/T_Unaudited
printf 'module\npublic import Mathlib.Init\npublic section\ndef tHelper : Nat := 1\nend\n' > Quantum/T_Unaudited/Helper.lean
echo "public import Quantum.T_Unaudited.Helper" >> Quantum.lean
printf 'module\npublic import Quantum.T_Unaudited.Helper\npublic section\ndef tUseHelper : Nat := tHelper\nend\n' > Quantum/Proven/T_Imp.lean; addp T_Imp
expect "Proven imports an unaudited Quantum.* module (PARSE AUDIT)" "Proven/ must not import Quantum.T_Unaudited.Helper" 1
# 3.2: meta escapes from pinned dependencies.
printf 'module\npublic import Mathlib.Tactic.Eval\npublic section\ndef tEval : Nat := eval%% (2 : Nat)\nend\n' > Quantum/Proven/T_Pa.lean; addp T_Pa
expect "eval% (PARSE AUDIT)" "forbidden syntax .Mathlib.Meta.eval_expr." 1
printf 'module\npublic import Mathlib.Init\npublic import Qq\npublic section\nopen Qq\ntheorem tQq : True := by\n  run_tacq IO.println "run_tacq ran"\n  trivial\nend\n' > Quantum/Proven/T_Pa.lean; addp T_Pa
expect "run_tacq (PARSE AUDIT)" "forbidden syntax .Qq.*tacticRun_tacq" 1

echo "---- $pass passed, $failn failed"
[ $failn -eq 0 ]
