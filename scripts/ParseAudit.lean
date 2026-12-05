import Lean

/-!
# Parse audit (CLAUDE.md §2): the metaprogramming ban, checked on Lean's own syntax trees

Run by `scripts/check_integrity.sh` after `lake build`:

    lake env lean --run scripts/ParseAudit.lean -Dopt=val Proven:Quantum/Proven/A.lean

(one file per process: a process cannot import a second environment)

For each file the header is processed (with the library's built imports) and then one command at
a time is **parsed by Lean's parser**, checked, and only then elaborated, because notation and
`open` change how later commands parse. A file stops at its first violation, so a forbidden
command is never elaborated by this script. Checks, on every syntax node of every command:

1. **Commands: allowlist.** Every node whose kind belongs to the `command` category must be in
   `commandAllow`. Anything else (`#eval`, `run_cmd`, `macro`, `syntax`, `elab`, `initialize`,
   `binder_predicate`, `simproc`, `declare_syntax_cat`, `notation3`, …, and every command a future
   import adds) is rejected by construction.
2. **Tactics, terms, attributes, modifiers: denylist** (`denyKinds`, `denyAttrs`). A full
   allowlist of tactics is impractical (Mathlib has hundreds). The denylist is **best-effort and
   incomplete**: it lists the escapes into meta code we have met (`run_tac`, `by_elab`,
   quotations, `native_decide`, `unsafe`, Mathlib's `eval%`, Qq's `run_tacq`/`by_elabq`, …).
   It is not the result of a survey. Known open class: elaborators in dependencies that evaluate
   user syntax (e.g. Mathlib's `trace`, `success_if_fail_with_msg`; untested). Kernel soundness
   does not depend on this list (axiom audit, leanchecker).
3. **Options:** `set_option` of any `debug.*` option or of a name in `denyOptions` is rejected
   (e.g. `debug.skipKernelTC`).
4. **Statements/:** no `theorem`, `lemma`, `axiom` (`statementsDenyDecls`).
5. **Imports:** the only `Quantum.*` modules a file may import are `Quantum.Statements.*` and
   (Proven/ only) `Quantum.Proven.*`, i.e. modules this audit also checks. No import of the
   root `Quantum`, `Quantum.Conjectures.*`, or any unaudited `Quantum.*` module (Pauli 3.1).
6. Any parse or elaboration error fails (the file must compile).

Prints `PARSE AUDIT OK: …` or `PARSE AUDIT FAIL: file:line: …`. With `--kinds` it also prints
the command kinds it sees (to extend the allowlist deliberately).
-/

open Lean Elab Parser

/-- Command syntax kinds allowed in Proven/ and Statements/. Extending this list is a policy
change: it needs a LOG.md entry and Pauli's review. -/
def commandAllow : List Name := [
  `Lean.Parser.Command.declaration,     -- def, theorem, abbrev, instance, structure, inductive, …
  `lemma,                               -- Mathlib `lemma`
  `Lean.Parser.Command.section, `Lean.Parser.Command.namespace, `Lean.Parser.Command.end,
  `Lean.Parser.Command.noncomputableSection,
  `Lean.Parser.Command.open, `Lean.Parser.Command.export,
  `Lean.Parser.Command.variable, `Lean.Parser.Command.universe,
  `Lean.Parser.Command.omit, `Lean.Parser.Command.include,
  `Lean.Parser.Command.set_option, `Lean.Parser.Command.in,
  `Lean.Parser.Command.attribute, `Lean.Parser.Command.mutual,
  `Lean.Parser.Command.moduleDoc,
  `Lean.Parser.Command.deriving,        -- deriving instance … for …
  `Lean.Parser.Command.assertNotExists, -- Mathlib's import-hygiene assertion
  `Batteries.Tactic.Alias.alias, `Batteries.Tactic.Alias.aliasLR,  -- alias of a theorem/def
  `Lean.Parser.Command.initialize_simps_projections,  -- `@[simps]` configuration
  `Mathlib.Tactic.scopedNS,             -- scoped[NS] <command>; the inner command is checked too
  `Lean.Parser.Command.addDocString,    -- add_decl_doc
  `Lean.Parser.Command.notation, `Lean.Parser.Command.mixfix  -- notation, infix[lr], prefix, postfix
]

/-- Tactic/term/modifier/attribute kinds that escape into meta code or bypass the kernel. -/
def denyKinds : List Name := [
  `Lean.Parser.Tactic.runTac, `Lean.Parser.Term.byElab, `Lean.byElab, `Mathlib.Tactic.byElab,
  `Lean.Parser.Tactic.nativeDecide, `Lean.Parser.Tactic.decideBang,
  `Lean.Parser.Term.quot, `Lean.Parser.Tactic.quot, `Lean.Parser.Tactic.quotSeq,
  `Lean.Parser.Command.quot, `Lean.Parser.Term.dynamicQuot,
  `Lean.Parser.Command.unsafe, `Lean.Parser.Command.meta, `Lean.Parser.Term.unsafe,
  `Lean.Parser.Attr.extern, `Lean.Parser.Tactic.tacticAdmit, `Lean.Parser.Tactic.tacticSorry,
  `Lean.Parser.Term.sorry,
  `Mathlib.Meta.eval_expr,              -- eval% : compiles and runs the user's term
  `Qq.termBy_elabq_, `Qq.«tacticRun_tacq_=>_»  -- Qq's by_elab / run_tac
]

/-- Attribute names (in `@[name …]`, parsed as `Lean.Parser.Attr.simple`) that register meta
code or replace compiled code. -/
def denyAttrs : List Name := [
  `implemented_by, `macro, `term_elab, `command_elab, `tactic, `builtin_term_elab,
  `builtin_command_elab, `builtin_tactic, `builtin_macro, `init, `builtin_init, `csimp,
  `simproc, `dsimproc, `delab, `app_delab, `app_unexpander, `term_parser, `command_parser,
  `tactic_parser, `export, `extern, `env_linter, `cpass, `implemented_by
]

/-- Options that switch off checks. -/
def denyOptions : List Name := [`debug.skipKernelTC, `debug.byAsSorry, `Elab.async]

/-- Declaration kinds forbidden in Statements/ (definitions only). -/
def statementsDenyDecls : List Name := [
  `Lean.Parser.Command.theorem, `lemma, `Lean.Parser.Command.axiom
]

structure Ctx where
  cmdKinds : NameSet
  area : String
  fileMap : FileMap
  fileName : String

def lineOf (c : Ctx) (stx : Syntax) (fallback : Syntax) : Nat :=
  match stx.getPos? <|> fallback.getPos? with
  | some p => (c.fileMap.toPosition p).line
  | none => 0

partial def violations (c : Ctx) (top : Syntax) : Syntax → Array String
  | stx@(.node _ k args) => Id.run do
    let mut errs : Array String := #[]
    let here := s!"{c.fileName}:{lineOf c stx top}"
    if c.cmdKinds.contains k && !commandAllow.contains k then
      errs := errs.push s!"{here}: command `{k}` is not in the allowlist"
    if denyKinds.contains k then
      errs := errs.push s!"{here}: forbidden syntax `{k}`"
    if c.area == "Statements" && statementsDenyDecls.contains k then
      errs := errs.push s!"{here}: `{k}` in Statements/ (definitions only)"
    if k == `Lean.Parser.Attr.simple && args.size > 0 then
      let a := args[0]!.getId.eraseMacroScopes
      if denyAttrs.contains a then errs := errs.push s!"{here}: forbidden attribute `{a}`"
    if (k == `Lean.Parser.Command.set_option || k == `Lean.Parser.Tactic.set_option ||
        k == `Lean.Parser.Term.set_option) && args.size > 1 then
      let o := args[1]!.getId.eraseMacroScopes
      if denyOptions.contains o || (`debug).isPrefixOf o then
        errs := errs.push s!"{here}: forbidden option `{o}`"
    for a in args do errs := errs ++ violations c top a
    return errs
  | .missing => #[s!"{c.fileName}:{lineOf c top top}: parse error (missing syntax)"]
  | _ => #[]

def moduleNameOf (path : String) : Name :=
  ((path.dropEnd 5).toString.splitOn "/").foldl (fun n s => Name.str n s) .anonymous

/-- The first error message of a log, for the report. -/
def firstError (log : MessageLog) : IO String := do
  for m in log.toList do
    if m.severity == .error then return (← m.data.toString).replace "\n" " "
  return ""

/-- Check one file. Returns (errors, number of commands). -/
def checkFile (opts : Options) (area path : String) (showKinds : Bool) :
    IO (Array String × Nat) := do
  let input ← IO.FS.readFile path
  let inputCtx := Parser.mkInputContext input path
  let (header, parserState, messages) ← Parser.parseHeader inputCtx
  let (env, messages) ← Elab.processHeader header opts messages inputCtx (trustLevel := 1024)
    (mainModule := moduleNameOf path)
  if messages.hasErrors then
    return (#[s!"{path}: header/import errors: {← firstError messages}"], 0)
  -- direct imports: inside the library, only audited areas (so the audit is closed under imports)
  let mut impErrs : Array String := #[]
  for imp in Elab.HeaderSyntax.imports header do
    let m := Import.module imp
    let audited := (`Quantum.Statements).isPrefixOf m ||
      (area == "Proven" && (`Quantum.Proven).isPrefixOf m)
    if (`Quantum).isPrefixOf m && !audited then
      impErrs := impErrs.push s!"{path}: {area}/ must not import {m}"
  if !impErrs.isEmpty then return (impErrs, 0)
  let cmdKinds := match getParserCategory? env `command with
    | some cat => cat.kinds.foldl (fun s k _ => s.insert k) {}
    | none => {}
  let c : Ctx := { cmdKinds, area, fileMap := inputCtx.fileMap, fileName := path }
  let mut cmdState := Command.mkState env messages opts
  let mut pstate := parserState
  let mut n := 0
  repeat
    let scope := cmdState.scopes.head!
    let pmctx := { env := cmdState.env, options := scope.opts,
                   currNamespace := scope.currNamespace, openDecls := scope.openDecls }
    let cmdPos := pstate.pos
    let (cmd, ps, msgs) := Parser.parseCommand inputCtx pmctx pstate cmdState.messages
    pstate := ps
    cmdState := { cmdState with messages := msgs }
    if Parser.isTerminalCommand cmd then break
    n := n + 1
    if showKinds then IO.println s!"KIND {cmd.getKind}"
    let errs := violations c cmd cmd
    if !errs.isEmpty then return (errs, n)
    if cmdState.messages.hasErrors then
      return (#[s!"{path}:{(inputCtx.fileMap.toPosition cmdPos).line}: parse error: {← firstError cmdState.messages}"], n)
    let cctx : Command.Context := { cmdPos, fileName := path, fileMap := inputCtx.fileMap,
                                    snap? := none, cancelTk? := none }
    match ← (EIO.toIO' <| (Command.elabCommandTopLevel cmd cctx).run cmdState) with
    | .error _ => return (#[s!"{path}:{(inputCtx.fileMap.toPosition cmdPos).line}: elaboration failed"], n)
    | .ok ((), s) => cmdState := s
    if cmdState.messages.hasErrors then
      return (#[s!"{path}:{(inputCtx.fileMap.toPosition cmdPos).line}: elaboration error: {← firstError cmdState.messages}"], n)
  return (#[], n)

unsafe def main (args : List String) : IO UInt32 := do
  initSearchPath (← findSysroot)
  enableInitializersExecution
  let showKinds := args.contains "--kinds"
  let mut errs : Array String := #[]
  let mut files := 0
  let mut cmds := 0
  -- `-Dname=value`: the package's `leanOptions` (lakefile.toml), so files elaborate as in the build
  let mut opts : Options := {}
  for a in args do
    if a.startsWith "-D" then
      match (a.drop 2).toString.splitOn "=" with
      | [k, v] =>
        let name := k.toName
        opts := if v == "true" then opts.insert name (.ofBool true)
          else if v == "false" then opts.insert name (.ofBool false)
          else match v.toNat? with
            | some k => opts.insert name (.ofNat k)
            | none => opts.insert name (.ofString v)
      | _ => errs := errs.push s!"bad option {a}"
  for a in args.filter (fun a => a != "--kinds" && !a.startsWith "-D") do
    match a.splitOn ":" with
    | [area, path] =>
      let (e, n) ← checkFile opts area path showKinds
      errs := errs ++ e; files := files + 1; cmds := cmds + n
    | _ => errs := errs.push s!"bad argument {a}"
  if errs.isEmpty then
    IO.println s!"PARSE AUDIT OK: {files} files, {cmds} commands"
    return 0
  for e in errs do IO.println s!"PARSE AUDIT FAIL: {e}"
  return 1
