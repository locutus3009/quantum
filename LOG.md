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
