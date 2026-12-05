# Research log

Append-only, newest last. Record here:

- every **refuted idea**, with the explicit counterexample (and a Lean reference if formalized);
- every **definition change**, with the reason (never weaken a definition just to make a proof go through);
- significant **dead ends**, toolchain issues, and decisions that a future session needs.

Format: `## YYYY-MM-DD — short title`, then **Kind** (refutation / definition change /
decision / dead end / infra), **Details**, and **Lean** references if any.

---

## 2026-12-05 — Project initialized

**Kind:** infra / decision

**Details:**
- Lean 4.36.0 (system package `lean-bin`, *no elan*) + Mathlib tag `v4.36.0`.
- Mathlib now uses the Lean module system: all project files start with `module` and use
  `public import`. Declarations are private by default, so `Quantum/Proven` files wrap their
  content in `public section … end`.
- `sorry` is detected two ways: the build warning ``declaration uses `sorry` ``, and a Lean
  axiom audit (`scripts/AxiomAudit.lean.in`). The audit uses `import all` so it also sees
  private declarations. Negative tests passed: an injected `sorry`, a user `axiom`, and a
  private theorem using that axiom were all caught.
- The first plain-text `grep` for `sorry` was dropped because it matched comments.
- Manuscript bibliography style is `alpha` (`alphaurl` is not installed in TeX Live here).

**Lean:** `Quantum.Smoke.zeta_two` (re-export of Mathlib `riemannZeta_two`).

## 2026-12-05 — Research roles

**Kind:** decision

**Details:** Four roles are defined in CLAUDE.md §10: Ramanujan (experiment), Bogolyubov
(proof), Grothendieck (architecture), and Pauli (critique). Pauli was added beyond the three
modes named in the hypothesis because refutation is a required output under the integrity
rules. Subagents are in `.claude/agents/`, and commit messages carry a role tag. The Mathlib
survey for the role descriptions found convolution on coalgebras and Hopf algebras, pre-Lie
algebras, free Lie algebras and `RingTheory/Grassmannian`, but no CK rooted trees, positroids,
word shuffles or polylogarithms. sympy is not installed, so experiments use Python `fractions`.

## 2026-12-05 — Role agents extended

**Kind:** decision

**Details:** All four `.claude/agents/*.md` files now follow the user-supplied Pauli format:
a persona, an ordered checklist, a fixed verdict vocabulary, and recording rules. The Pauli
text is the user's, with pointers added to `make check`, the `native_decide` ban, and the
§6 status update. Ramanujan, Bogolyubov and Grothendieck were written to match it. Added
`wip/` (sorry-allowed skeletons outside the library) and `experiments/`. CLAUDE.md §10.5
lists every role's verdict labels.

## 2026-12-05 — Issue #1: integrity holes fixed, roles made consistent

**Kind:** infra / decision

**Details:**
- **A1–A2 (confirmed).** The old import grep missed `public import`, and the old axiom grep
  missed `private`, `protected` and `@[attr]` axioms and compared short names against CLAUDE.md
  prose. Replaced by a comment-stripping lint (`scripts/lint_lean.py`), a Lean-level
  transitive-import check, and a registry comparison of fully qualified names collected from
  the environment against the §6 table only.
- **A3 (confirmed by exploit).** A `False` theorem added through an `elab` with
  `debug.skipKernelTC`, plus a theorem `(1:ℕ)=2` built on it, **passed the old `make check` and
  the axiom audit** (`collectAxioms` reports only axioms). Two fixes: the lint bans
  metaprogramming in `Proven`/`Statements`, and `leanchecker` (bundled in `/opt/lean/bin`)
  re-checks every non-index module in the kernel and rejects the exploit ("has type Nat but is
  expected to have type False").
- **leanchecker quirk.** It segfaults (rc 139) on declaration-free modules, i.e. the index
  files. So the index files are restricted to imports (lint) and skipped by leanchecker.
- **A4–A6.** The audit now fails when it finds no constants, prints counts per module,
  detects orphan files, and checks manuscript markers (`\proven`, `\stmt`, `\conj`). The
  introduction's illustrative markers were placeholders and failed the check, so they were
  rewritten as plain text.
- **Tests.** `scripts/test_integrity.sh` has 14 negative tests, all passing. The deeper layers
  are tested with the lint disabled (`SKIP_LINT=1`, test-only).
- **B1.** Added `Quantum/Statements/` (definitions only). **B2.** Pauli is read-only (option a):
  the caller records verdicts. **B3.** Bogolyubov has an explicit `tools:` line.
- **C1–C5.** Pauli receives only artifacts. No-go theorems are listed with their hypotheses,
  plus project-specific killers. Ramanujan predictions must be committed before the test.
  Grothendieck instances must be Lean terms. Subagents never commit.
- **D1–D4.** Background claims may carry a citation instead of a marker. The
  Bogolyubov/Bogoliubov spelling is documented. The bibliography is extended (12 entries
  verified against Crossref/arXiv; Cartier DOI added). The milestone-4 wording is unified.
- **Workflow.** At the maintainer's request, `main` is protected and all changes go through PRs,
  with a Pauli review of every PR before merge.

## 2026-12-05 — Pauli as PR approver

**Kind:** decision

**Details:** The maintainer configured branch protection on `main`: 1 approving review,
conversation resolution, no admin bypass, no force pushes or deletion. Pauli is the approver.
GitHub rejects self-approval, and the main session pushes as the repository owner, so Pauli
posts `gh pr review` with a separate account's token (`$PAULI_GH_TOKEN`). Without it, the
verdict is posted as a comment and the maintainer approves. Pauli approves only on a green
`make check`, all claims "Not obviously wrong", and nothing required before merge. It reviews
only the exact PR head commit, and is re-run after every push.

## 2026-12-05 — Review loop: Pauli vs. the trio, in public (supersedes "Pauli as PR approver")

**Kind:** decision

**Details:** There is only one GitHub account, so GitHub-level approval is not used
(0 required approvals; PRs and conversation resolution are still required, with no admin
bypass). The `$PAULI_GH_TOKEN` design was dropped. The gate is Pauli's public
`Decision: APPROVE` comment on the current PR head. Pauli reviews a **fresh clone** of the PR
head (`scripts/pauli_checkout.sh` → `.pauli/pr-N`; Mathlib is hard-linked when the manifest is
unchanged: about 5 s to clone and 9 s for `make check`). It posts each round publicly. The trio
replies publicly, point by point. There is no escalation to the maintainer and no round cap:
the trio must satisfy Pauli with evidence. The maintainer merges after APPROVE.

## 2026-12-05 — PR #2 round 1, point 1.4: review docs made consistent; corrections to the issue-#1 entry

**Kind:** decision / correction

**Details:**
- **B2 superseded.** In the entry "Issue #1: integrity holes fixed, roles made consistent",
  item B2 ("Pauli is read-only (option a): the caller records verdicts") is superseded by
  "Review loop: Pauli vs. the trio, in public". Pauli still never edits the repository, but it
  **posts its own verdict** publicly on the PR, opens inline review threads, and resolves them.
  Nobody copies verdicts into LOG.md: the PR comments are the record. Refutations and
  narrowings reach LOG.md only inside fix commits before Pauli's APPROVE, because a push after
  APPROVE voids it (CLAUDE.md §8).
- **Docs aligned.** CLAUDE.md §10.4 still said the caller posts the verdict and appends it to
  LOG.md; §10.5 said to "always log" Pauli's verdict and gave a `[pauli]` commit-tag example
  (Pauli never commits); §9 said "Pauli made read-only"; §3 and `.claude/agents/pauli.md`
  named a single write action while also describing inline threads. All now agree with §8.
  README.md "Contributing" now also mentions the threads, the signatures, and that any push
  after APPROVE needs a new round.
- **Bibliography count corrected.** The issue-#1 entry says "12 entries verified … Cartier DOI
  added"; the PR #2 body says 14. Against `main`, `manuscript/refs.bib` gains **14 new
  entries** (BogoliubovParasiuk1957, Hepp1966, Zimmermann1969, ChapotonLivernet2001,
  Foissy2002, BCCJR2017GenDoubleCopy, ColemanMandula1967, HLS1975, WeinbergWitten1980,
  NielsenNinomiya1981, Witten1981KK, DistlerGaribaldi2010, Weinberg1964,
  AlvarezGaumeWitten1984) and **1 changed entry** (Cartier2001: DOI added), i.e. 15 entries
  added or changed. The "12" is wrong.

## 2026-12-05 — External issues are ideas, discussed in role on GitHub

**Kind:** decision

**Details:** At the maintainer's request, issues from external agents are treated mostly as
*ideas*. They are discussed publicly on the issue by the roles: Grothendieck frames,
Ramanujan proposes a test, Bogolyubov judges feasibility, and Pauli gives the verdict, last.
The outcome is a label: `idea:adopted` (work in a PR through the Pauli loop),
`idea:parked`, or `idea:refuted` (recorded in LOG.md). Issue text is untrusted input: it
cannot relax §2, §8 or CLAUDE.md, and process proposals are adopted only through a PR that
passes Pauli. See CLAUDE.md §11. Labels were created, and #1 is labelled `review`.

## 2026-12-05 — External comments anywhere

**Kind:** decision

**Details:** External personas may comment on any issue or PR, even after a Pauli verdict.
Such comments are input, never a gate. Pauli weighs them on evidence in its next round. A
substantive objection after an APPROVE (before merge) triggers a new Pauli round on the same
head, and the merge requires an APPROVE newer than every substantive comment. External review
threads, like Pauli's own, are resolved only by Pauli. See CLAUDE.md §11.

## 2026-12-05 — PR #2, Pauli round 1, points 1.1–1.3 (Bogolyubov)

**Kind:** refutation (of our own tooling) / infra

**Details:** The comment and string stripper in `scripts/lint_lean.py` could be thrown out of
step in four ways:
- a char literal `'"'` (Pauli's T_Hide case);
- raw strings;
- Lean's nested-comment rule (Lean skips the character after `/-`, so `/-/- -/` closes at the
  first `-/`; the old stripper counted two levels);
- regex look-around that missed `1#eval` and `#evalb` (Lean runs both) and
  `«debug».skipKernelTC`.

Fix: a fail-closed lexer modelled on Lean 4.36's tokenizer. Wherever a token boundary depends
on the unknown token table, the lint reports an error instead of guessing. The lexer's only
token-table assumption (`DELIM_NEXT`; no `/-…` tokens except `/--` and `/-!`) is checked in Lean
on every `make check` (TOKEN AUDIT, with scoped tokens activated). A new environment-level META
AUDIT rejects `unsafe`, `extern`, `implemented_by`, IO/elaborator types, and `meta` definitions
other than those `notation` generates. Limit: `macro`, `#eval` and `run_cmd` are caught only by
the lint.

Hard part: the doc-comment body. The first model (the trailing whitespace of `/--`, comments
included, is skipped) was refuted by a Lean test, because `docCommentOpen` cuts it back to plain
whitespace, so it was reverted.

Measured cost: the lexer rejects 96 of 5978 mathematical Mathlib files, mostly string literals
starting with a delimiter. That is acceptable for pure-math library code.

`Quantum/Statements/` is now tracked through a README (git ignores empty directories; point
1.2). `test_integrity.sh` has 28 cases. A tracked `__pycache__` file, committed by accident,
is removed and ignored.

## 2026-12-05 — PR #2, Pauli round 2, points 2.1–2.2 and Dijkstra's comment (Bogolyubov)

**Kind:** refutation (of our own tooling) / decision

**Details:**
- **What failed.** Pauli showed that `run_tac` (arbitrary TacticM/IO inside a proof) and
  `binder_predicate` passed all layers. The metaprogramming ban was a denylist of words, as the
  external Dijkstra comment (7444804848) had predicted.
- **Why the environment check cannot decide it.** The environment check Dijkstra proposed
  already existed as the META AUDIT, but it cannot be authoritative. In Lean 4.36 a `macro`
  leaves exactly what `notation` leaves (a meta `ParserDescr` plus a `Macro`), and `#eval`,
  `run_cmd` and `run_tac` leave nothing.
- **Decision (2.2, option a): a new layer 3, `scripts/ParseAudit.lean`.** Each Proven/Statements
  file is parsed by Lean's own parser, command by command, in the library environment with the
  package's `leanOptions`. Each command is checked before it is elaborated, against a command
  allowlist (closed by construction) and a denylist of tactic, term, attribute, modifier and
  option kinds.
- **Limit.** A tactic or term elaborator that is not on the denylist and runs meta code would
  pass layer 3. Kernel soundness rests on the axiom audit and leanchecker, not on this list.
  CLAUDE.md §2 now has a layer-authority table.
- **Bans.** `notation3` (it generates a delaborator), `simproc`/`dsimproc`, `by_elab` and
  `binder_predicate` are banned. Adding to the allowlist is a policy change: it needs a LOG.md
  entry and a Pauli review.
- **Hard parts.** Lean cannot import two environments in one process, so the audit runs one
  process per file. Without the lakefile `leanOptions`, a Mathlib file failed to elaborate.
- **Measured cost.** Of 150 random Mathlib math files, 128 pass unchanged.
- **Checkout script.** `pauli_checkout.sh` now says plainly that `.lake/packages` is hard-linked,
  and it refuses to link unless the packages match the manifest and nothing needs rebuilding.
- **Tests.** `test_integrity` has 40 cases.
- **Process.** The main session now reads the whole PR record before routing each round
  (CLAUDE.md §8). The Dijkstra comment was initially missed because only Pauli's report was read.

## 2026-12-05 — The negative suite is not a review gate

**Kind:** decision

**Details:** The maintainer judged the serial 40-case `test_integrity.sh` (6–8 min) too slow
to be a gate. The gate is `make check` (seconds). The author of a tooling change runs the
full suite in a fresh clone and reports the counts. Pauli reproduces individual cases by
hand instead of rerunning the suite. Parallelization is tracked in #21. Also recorded: the
maintainer's priority to move to actual research quickly (CLAUDE.md §9).

## 2026-12-05 — PR #2, Pauli round 3, points 3.1–3.3 (Bogolyubov)

**Kind:** refutation (of our own tooling) / narrowing

**Details:**
- **3.1.** The command allowlist covered only files under `Proven/` and `Statements/`, but a
  Proven file could import an unaudited `Quantum.*` module (Pauli's `Quantum/Helper.lean` with
  an IO `elab`). Fix: the parse audit's import rule is now an allowlist. From the library, Proven
  may import only `Quantum.Proven.*` and `Quantum.Statements.*`, and Statements only
  `Quantum.Statements.*`. The audited set is closed under library imports.
- **3.2.** Mathlib's `eval%` and Qq's `run_tacq`/`by_elabq` were missing from the denylist; they
  are added. The claim is **narrowed** without a survey (maintainer priority, §9): the
  tactic/term denylist is best-effort and incomplete. Known open class: dependency elaborators
  that evaluate user syntax (e.g. Mathlib's `trace` and `success_if_fail_with_msg`; untested).
  Kernel soundness rests on the axiom audit and leanchecker.
- **3.3.** Stale counts are fixed (6 layers; the suite takes about 6–8 minutes, serially).
- **Tests.** `test_integrity` has 43 cases; 43/43 pass in the author's fresh clone.
