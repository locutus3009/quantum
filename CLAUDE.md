# CLAUDE.md

This file is the **single source of truth** for working on this repository. It is shared
across several workstations and sessions: anything a future session needs to know goes here
(or in `LOG.md`), **not** in machine-local memory. Update it as you learn things.

## 1. Project goal

Prove or reject a vague hypothesis: a single "new algebra" unifies four algebraic shadows of
cancellations between Feynman diagrams.

1. **Colour–kinematics duality / double copy** (Bern–Carrasco–Johansson). Kinematic
   numerators obey the colour Jacobi identities, so a kinematic Lie algebra should exist. It is
   explicit only in special cases, e.g. self-dual YM, where it is area-preserving
   diffeomorphisms (Monteiro–O'Connell).
2. **Amplituhedron / positive geometry** (Arkani-Hamed–Trnka). 𝒩=4 SYM amplitudes are canonical
   forms ("volumes") of a positive geometry. Locality and unitarity are emergent, and Feynman
   diagrams are one inefficient triangulation of it.
3. **Connes–Kreimer Hopf algebra.** Renormalization is a Riemann–Hilbert problem. BPHZ is the
   Birkhoff decomposition of a character, and the counterterm is a twisted antipode.
4. **Cosmic Galois group** (Cartier, Brown). Feynman periods are conjecturally closed under a
   motivic Galois coaction, which would explain which numbers appear in amplitudes.

Hoped-for payoff: a structure in which 𝒩=8 supergravity is finite for an "obvious" reason.
The needed modes of thought: Ramanujan (guess identities from data), Bogolyubov (finish the
renormalization technically), Grothendieck (see the object of which all four are special cases).

### North Star

A consistent quantum theory of gravity that reproduces the Standard Model at low energies:
chiral fermions, three generations, SU(3)×SU(2)×U(1), spontaneous symmetry breaking, and GR
as the classical limit. Almost certainly out of reach. It exists to **rank intermediate
results** by how much they constrain or advance it. A clean obstruction is valuable, e.g.
"the structure provably requires maximal SUSY and cannot accommodate chirality".

### Milestones (each must end in compiled Lean, no `sorry`)

| # | Milestone | Status | Lean location | Manuscript |
|---|-----------|--------|---------------|------------|
| 1 | Connes–Kreimer: Hopf algebra of rooted trees / Feynman graphs, coproduct, antipode, Birkhoff decomposition of characters | not started | — | ch. 01 |
| 2 | Colour–kinematics: tree-level BCJ relations for small n; the kinematic algebra of self-dual YM (area-preserving diffeos, Monteiro–O'Connell) | not started | — | ch. 02 |
| 3 | Positive geometry: canonical forms of simplices and polytopes; amplituhedron in simplest cases (m=1, or n=4) | not started | — | ch. 03 |
| 4 | Motivic: MZVs, Goncharov–Brown coaction, known identities checked formally | smoke test only | `Quantum/Proven/Smoke.lean` | ch. 04 |
| 5 | Bridges: precise `Prop`s connecting any two of 1–4; prove what can be proved, refute by explicit counterexample | not started | — | ch. 05 |
| 6 | Toward North Star: for each bridge, implications for (a) UV of 𝒩=8 SUGRA, (b) less SUSY, (c) chiral matter; where each breaks | not started | — | ch. 06 |

Keep this table, the one in `README.md`, and the manuscript chapter "Status" sections in sync.

## 2. Integrity rules (non-negotiable)

- `Quantum/Proven/` contains no `sorry`, `admit`, or user-declared `axiom`, directly or
  transitively. It must **not import** `Quantum.Conjectures`.
- Open hypotheses live in `Quantum/Conjectures/` as **named axioms**. Each is listed in §6
  below with its status and literature source.
- **Never weaken a definition to make a proof go through.** If a definition changes, record
  why in `LOG.md`.
- Every **refuted idea** goes into `LOG.md` with the counterexample. Negative results are
  results; formalize the counterexample under `Quantum/Proven/` when feasible.
- **Prefer existing Mathlib structures**; do not reinvent algebra. Examples: `HopfAlgebra`,
  `Bialgebra`, `Coalgebra`, `LieAlgebra`, `TensorProduct`, `MvPolynomial`, `FreeAlgebra`,
  convolution product, `riemannZeta`. Search Mathlib before defining anything.

Enforcement: `make check` (= `scripts/check_integrity.sh`) does the following:
1. greps that `Quantum/Proven` does not import `Quantum.Conjectures`;
2. checks that every `axiom` under `Quantum/Conjectures` is named in this file (in backticks);
3. runs `lake build`, and fails on any ``declaration uses `sorry` `` warning;
4. runs the **axiom audit**. It generates `.lake/AxiomAudit.lean` = `module` + `import all` of
   every `Quantum/Proven` module + `scripts/AxiomAudit.lean.in`, and checks that every
   constant (private ones included) uses only `propext`, `Classical.choice`, `Quot.sound`.

**Run `make check` before every commit. Never commit a failing check.**

## 3. Environment and setup (read before running anything)

- ⚠️ **Never run `elan`.** On the primary workstation `/usr/bin/elan` is the *ELAN
  linguistic-annotation GUI*, not the Lean toolchain manager; running it opens a GUI window.
  Lean comes from the Arch package `lean-bin` (`/usr/bin/lean`, `/usr/bin/lake`). Check
  versions with `lean --version` and `lake --version` only.
- Lean **4.36.0**; `lean-toolchain` = `leanprover/lean4:v4.36.0`; Mathlib pinned to tag
  **`v4.36.0`** in `lakefile.toml`. On a Mathlib bump: choose the tag that matches the
  installed Lean (`git ls-remote --tags https://github.com/leanprover-community/mathlib4`),
  update both files, run `lake update` and `make cache`, then log the bump in `LOG.md`.
- After cloning on a new machine: `make cache` (`lake exe cache get`, ≈9k files / several GB
  in `.lake/`). Never build Mathlib from source.
- TeX: `pdflatex` + `bibtex` (TeX Live 2026). **Not available:** `latexmk`, `biber`, and the
  `alphaurl` style. Use BibTeX with `alpha`, not biblatex.
- Other tools present: `git`, `gh`, `python3`, `curl`.
- Remote: `git@github.com:locutus3009/quantum.git`, branch `main`. The repository is public
  (GPLv3). Committing and pushing directly to `main` is authorized. End commit messages with
  the attribution line required by the harness.

### Commands

```sh
make cache   # fetch Mathlib oleans
make lean    # lake build
make check   # build + integrity rules + axiom audit  (required before commit)
make pdf     # manuscript/main.pdf (pdflatex, bibtex, pdflatex ×2)
lake env lean path/to/File.lean   # check a single file
```

## 4. Repository layout

```
lakefile.toml, lean-toolchain, lake-manifest.json
Quantum.lean                  root; imports Quantum.Proven and Quantum.Conjectures
Quantum/Proven.lean           index: import every Proven file here
Quantum/Proven/…              machine-checked results (suggested subdirs below)
Quantum/Conjectures.lean      index: import every Conjectures file here
Quantum/Conjectures/…         named axioms (open hypotheses)
manuscript/main.tex           LaTeX book; chapters/NN-*.tex; macros.tex; refs.bib
scripts/check_integrity.sh    integrity checker
scripts/AxiomAudit.lean.in    body of the generated axiom audit
LOG.md                        refutations, definition changes, decisions (append-only)
wip/                          proof skeletons with `sorry` (not in the library; `lake env lean wip/X.lean`)
experiments/<area>/           Ramanujan-role scripts and data (exact arithmetic), with reproduction notes
.claude/agents/               role subagents (ramanujan, bogolyubov, grothendieck, pauli); see §10
```

Planned subdirectories (create them as you go):
`Quantum/Proven/{ConnesKreimer,ColorKinematics,PositiveGeometry,Motivic,Bridges,NorthStar}/`,
and the same names under `Quantum/Conjectures/`. A new file must be added to the matching
index file (`Quantum/Proven.lean` or `Quantum/Conjectures.lean`), or it will not be built or audited.

## 5. Lean conventions and known gotchas

- **Module system.** Mathlib uses Lean modules. Every project file starts with `module` and
  uses `public import …`. Declarations are **private by default**: in `Proven` files, wrap
  content in `public section` … `end` so other files can use it. Add `@[expose]` (or
  `@[expose] public section`) when downstream proofs must unfold a definition.
- Helpers used inside an `elab` in a module must be `meta def`.
- `native_decide` is **forbidden** in `Proven/`: it adds the axiom `Lean.ofReduceBool`, and the
  audit fails. Use `decide` (with `set_option maxRecDepth` if needed) or a real proof. It is
  fine in `wip/` and `experiments/`.
- `autoImplicit` is off (set in `lakefile.toml`).
- Namespaces: `Quantum.<Area>.…`. One topic per file. Each file opens with a module docstring
  that names the literature source and the manuscript section.
- Mathlib paths that moved or are worth knowing (v4.36.0):
  `Mathlib.Logic.Basic` no longer exists; use `Mathlib.Init` for a minimal import.
  `riemannZeta_two` is in `Mathlib.NumberTheory.LSeries.HurwitzZetaValues`.
  `HopfAlgebra` is in `Mathlib.RingTheory.HopfAlgebra.Basic`.
- Lean prints the sorry warning as ``declaration uses `sorry` `` (backticks).
- Conjecture files: `axiom Quantum.Conjectures.<Area>.<name> : <Prop>`, with a docstring
  giving the source. Prefer to state the conjecture as a `def …Statement : Prop` in
  `Proven` (so it is type-checked and reusable), then add `axiom name : …Statement` in
  `Conjectures`.
- Remove `Quantum/Proven/Smoke.lean` once real content exists. Update the manuscript
  reference in ch. 04 when you do.

## 6. Conjecture registry

Every `axiom` under `Quantum/Conjectures/` must appear here, in backticks, with its status and
source. Status values: `open`, `believed true`, `evidence against`, `refuted (see LOG.md)`.

| Axiom | Statement (informal) | Status | Source |
|-------|----------------------|--------|--------|
| *(none yet)* | | | |

## 7. Manuscript

`manuscript/` holds a human-readable book that accompanies the Lean code. It may become
large. Conventions:
- One chapter per milestone (`chapters/0N-*.tex`); add sections and chapters freely.
- Every mathematical claim carries one marker from `macros.tex`:
  `\proven{Lean.name}`, `\conj{Lean.name}`, `\refuted{LOG entry}`, or `\informal`.
  The Lean names must exist; update the markers when status changes.
- Citations go in `refs.bib`, using BibTeX keys `AuthorYEAR…`. Verify bibliographic data
  (arXiv id, journal, year) before adding an entry. Mark unverified entries with
  `note = {UNVERIFIED}`.
- `make pdf` must succeed with no undefined references before committing manuscript changes.
- The PDF is not committed (`.gitignore`); build it locally.

## 8. Workflow per session

1. `git pull`. Read this file and the tail of `LOG.md`.
2. Pick the next item from §9 ("Current state / next steps") and choose a role from §10.
3. Search Mathlib first, then formalize. Write the matching manuscript section as you go.
4. Run `make check` and `make pdf`.
5. Update the milestone tables (here and in `README.md`), the conjecture registry, `LOG.md`,
   and §9.
6. Commit with a descriptive message, then push.

## 9. Current state / next steps

_Last updated: 2026-12-05._

- Research roles defined (§10) with subagents in `.claude/agents/`.

- Done: toolchain verified (Lean 4.36.0, Mathlib v4.36.0 cache, pdflatex, bibtex, gh);
  scaffold, integrity checker, axiom audit (with negative tests), manuscript skeleton.
- Next, Milestone 1: survey Mathlib for rooted trees / planar forests and Hopf algebra
  infrastructure (`Coalgebra`, `Bialgebra`, `HopfAlgebra`, convolution). Then define the
  Connes–Kreimer Hopf algebra of rooted trees (Butcher–Connes–Kreimer), its coproduct via
  admissible cuts, and the recursive antipode, and prove the Hopf axioms.
- In parallel, Milestone 4 is low-hanging: MZV definitions via Mathlib series, double
  shuffle at small weight, and ζ(2,1)=ζ(3) (Euler).

## 10. Research roles

The hypothesis names three modes of thought. We add a fourth, the critic, because the
integrity rules make refutation a first-class output. Work is done **in one role at a time**:
say which role you are in, produce that role's artifacts, and hand off. Commit messages start
with the role tag, e.g. `[ramanujan] tabulate antipode on trees up to 6 vertices`.
Infrastructure and documentation commits use `[infra]` / `[docs]`.

The historical notes below describe *style*, not authority. No result is accepted because "a
role said so"; only Lean, explicit counterexamples, and cited literature count.

Each role's **operational checklist** (persona, ordered steps, verdict labels) is its subagent
file `.claude/agents/<role>.md`. This section gives the background and the duties. Keep the
two consistent: a change in one requires a change in the other. When working in a role
without spawning a subagent, follow that file's checklist anyway.

### 10.1 Ramanujan — the experimenter (finds identities in data)

*Historical style.* Ramanujan filled his notebooks with thousands of formulas, usually without
proofs: partition congruences such as p(5n+4) ≡ 0 (mod 5), the Rogers–Ramanujan identities,
mock theta functions. Hardy and later generations supplied proofs. Most claims were right;
some were not, e.g. his early prime-counting claims. Lesson: intuition from data is
powerful, **and every guess must be marked as a guess and tested.**

*In this project.*
- Generates **exact** data on small cases. Examples: Connes–Kreimer coproducts and antipodes
  of rooted trees with ≤ 6–8 vertices; BCJ numerators and kinematic Jacobi checks for n = 4, 5;
  canonical forms of small polytopes; MZV relations at weight ≤ 8 via double shuffle;
  Bogoliubov R-operation counterterms on small graphs.
- Looks for patterns: integer sequences, factorizations, generating functions, coincidences
  *between two milestones* (the raw material for bridges).
- Tools: Lean `#eval` / `decide` / `norm_num` over `ℕ`, `ℤ`, `ℚ`; Python `fractions` (stdlib
  only; there is no sympy). **No floating-point equalities**: a numerical match is
  evidence, never a result. Put scripts in `experiments/<area>/` and record the commands
  needed to reproduce each table.
- Outputs: (1) data tables plus reproduction scripts; (2) candidate statements written as
  Lean `def …Statement : Prop` with the evidence in the docstring; (3) at most a
  `Conjectures/` axiom, registered in §6 as `open` with source "experiment, <script>".
- Never: put anything in `Proven/` without a proof, or present a guess as a theorem.
- Hands off to Grothendieck (find the right framework) or directly to Bogolyubov (prove it).

### 10.2 Bogolyubov — the technician (carries it to completion)

*Historical style.* N. N. Bogolyubov turned heuristic physics into working mathematics.
Examples: the Bogoliubov–Parasiuk theorem on the R-operation (1957), completed by Hepp and
Zimmermann's forest formula into BPHZ; the Bogoliubov transformation and microscopic
superfluidity; Krylov–Bogoliubov averaging; the renormalization group with Shirkov; causal
axiomatic S-matrix theory. Lesson: the hard estimate, the combinatorics of overlapping
divergences, the bookkeeping must actually be **finished**.

*In this project.*
- Takes a precisely stated `Prop` (from Ramanujan or Grothendieck) and proves it in
  `Quantum/Proven/`. Drives the number of `sorry`s to zero and keeps `make check` green.
- Owns the heavy formalizations: the Hopf axioms for the Connes–Kreimer algebra (coproduct
  coassociativity, recursive antipode), Birkhoff decomposition of characters with values in
  Laurent series (minimal subtraction), BCJ relations as explicit algebraic identities, and
  canonical-form recursions.
- Method: split into small lemmas; prove the special case first, then generalize; reuse
  Mathlib (`Coalgebra`, `Bialgebra`, `HopfAlgebra`, `RingTheory/*/Convolution.lean`,
  `TensorProduct`, `LaurentSeries`, `PowerSeries`). Write down what was hard in `LOG.md`.
- Never: weaken a definition, change a statement to make it provable without logging it, or
  leave a `sorry` in `Proven/`. If a statement is false, hand it to Pauli with the failed case.
- Writes the manuscript proof sketch next to each completed formalization.

### 10.3 Grothendieck — the architect (sees the object behind the examples)

*Historical style.* Grothendieck rebuilt algebraic geometry (schemes, topoi, étale
cohomology) by finding the general setting in which hard problems become natural. He
described this as a "rising sea" that dissolves a problem, rather than a hammer that
cracks it. His theory of **motives** and the motivic Galois group is the direct ancestor of
the cosmic Galois group (Cartier's "A mad day's work"). Lesson: generalize until the
statement becomes forced; prefer universal properties to formulas.

*In this project.*
- Designs definitions and the module structure. Before any new definition, searches Mathlib
  for an existing structure (pre-Lie algebras in `Algebra/NonAssoc/PreLie`, free Lie algebras
  in `Algebra/Lie/Free.lean`, `RingTheory/Grassmannian.lean`, convolution monoids, categories,
  monoidal functors).
- Asks the unifying questions and states **bridges** (Milestone 5) as precise Lean `Prop`s.
  Examples: is the CK Hopf algebra the universal enveloping algebra (dual) of the free pre-Lie
  algebra on one generator (a known theorem, Chapoton–Livernet)? Does the BCJ kinematic
  algebra act on the same combinatorial objects? Is the motivic coaction on Feynman periods
  compatible with the CK coproduct on graphs?
- Outputs: definitions, `Statement` props, the dependency map among the four areas, and the
  overview sections of manuscript chapters 05–06.
- Never: introduce an abstraction that has no example computed by Ramanujan, or that cannot
  be instantiated in Lean. Every abstract statement ships with at least one concrete instance.

### 10.4 Pauli — the critic (refutes, demands precision)

*Historical style.* Pauli was famously severe: "not even wrong" was his verdict on claims
too vague to be tested. In 1958 he co-announced and then publicly withdrew a unified field
theory with Heisenberg, once he saw that the "missing technical details" were the whole
problem. He also proved the spin–statistics theorem, the kind of structural constraint
our North Star must respect. Lesson: **a vague unifying claim is the most likely failure
mode of this project.**

*In this project.*
- Attacks every candidate conjecture and bridge. Looks for explicit counterexamples at small
  size and checks the claim against known literature. Typical killers: requiring maximal
  SUSY, planarity, or masslessness; parity/chirality (4D 𝒩=8 supergravity is non-chiral);
  dimension-dependence of UV statements (e.g. the critical dimension found for 𝒩=8 at five
  loops); and statements that hold only up to unspecified "technical details".
- Refutations: a formal counterexample in `Proven/` where feasible, an entry in `LOG.md`
  (mandatory), and §6 status updated to `refuted (see LOG.md)`.
- Reviews Milestone 6: for each bridge, writes where implications (a)/(b)/(c) break.
- Audits rigor: is a `Statement` too weak to mean anything, or does it hold trivially (e.g.
  over the zero ring or the empty case)? Has a definition been quietly weakened? Is a
  citation verified?
- Never: refute by authority or vibes. A refutation is a counterexample, a proof of the
  negation, or a precisely cited theorem.

### 10.5 Verdict vocabulary

Each role ends its work with exactly one label. Record the labels in LOG.md entries and in
commit messages, e.g. `[pauli] Falsch: CK–BCJ bridge fails at n=5`.

| Role | Labels |
|------|--------|
| Ramanujan | "Theorem-shaped" · "Pattern" · "Coincidence?" · "Dead" (log the counterexample) |
| Bogolyubov | "Done" · "Reduced" · "Stuck" · "False" (hand to Pauli, log it) |
| Grothendieck | "Framework" · "Dictionary" · "Sketch" |
| Pauli | "Ganz falsch" · "Falsch" · "Nicht einmal falsch" · "Not obviously wrong" (always log) |

Pauli's checks, in order: formal honesty, then no-go theorems (Coleman–Mandula,
Haag–Łopuszański–Sohnius, Weinberg–Witten, anomaly cancellation, Nielsen–Ninomiya,
Distler–Garibaldi, unitarity/locality), then content, falsifiability, and the North Star.
**Pauli reviews every new bridge, conjecture, or "unifying" claim before further work builds on it.**

### 10.6 The cycle

```
Ramanujan (data, guess) → Grothendieck (framework, Statement) → Bogolyubov (proof)
        ↑                                                            │
        └──────────── Pauli (counterexample / precision demand) ←────┘
```

Any role may start the cycle. Roughly one milestone step per session: end in a green
`make check`, an updated §9, and a log entry for anything Pauli killed.
