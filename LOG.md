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
