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
