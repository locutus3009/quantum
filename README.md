# quantum — algebraic shadows of diagrammatic cancellation

A Lean 4 + Mathlib formalization project, with an accompanying LaTeX manuscript. It tests a
deliberately vague hypothesis: **one algebraic structure underlies**

1. **colour–kinematics duality / the double copy** (Bern–Carrasco–Johansson), and the
   still-unknown kinematic Lie algebra behind it;
2. **positive geometry / the amplituhedron** (Arkani-Hamed–Trnka);
3. **the Connes–Kreimer Hopf algebra** of renormalization (BPHZ as Birkhoff decomposition);
4. **the cosmic Galois group** (Cartier, Brown): the motivic coaction on Feynman periods.

Each of these is read as an algebraic shadow of the cancellations between Feynman diagrams.
If a unifying structure exists, the UV finiteness of 𝒩=8 supergravity might follow from it
for an "obvious" reason.

**North Star (almost certainly out of reach, used to rank results):** a consistent quantum
theory of gravity that reproduces the Standard Model at low energies. A clean *obstruction*,
e.g. "this structure requires maximal supersymmetry and excludes chirality", counts as a
result.

## Milestones

Every milestone must end in compiled Lean with no `sorry`.

| # | Milestone | Status |
|---|-----------|--------|
| 1 | Connes–Kreimer: Hopf algebra of rooted trees / graphs, antipode, Birkhoff decomposition | not started |
| 2 | Colour–kinematics: tree-level BCJ for small *n*; self-dual YM kinematic algebra | not started |
| 3 | Positive geometry: canonical forms of simplices/polytopes; amplituhedron for m=1 or n=4 | not started |
| 4 | Motivic: MZVs, Goncharov–Brown coaction, known identities | toolchain check only (ζ(2)=π²/6) |
| 5 | Bridges between any two of 1–4, as Lean `Prop`s: proven or refuted | not started |
| 6 | Implications of each bridge for 𝒩=8 SUGRA, less SUSY, and chiral matter | not started |

## Working roles

Research proceeds in four roles, described in `CLAUDE.md` §10 and available as Claude Code
subagents in `.claude/agents/`:
**Ramanujan** (exact experiments, guessing identities), **Bogolyubov** (finishing proofs in
Lean), **Grothendieck** (finding the right abstraction, stating bridges), and **Pauli**
(refutation and precision).

## Layout

```
Quantum/Proven/        fully proven results: no sorry/admit/user axioms (machine-audited)
Quantum/Conjectures/   open hypotheses as named axioms (each listed in CLAUDE.md)
manuscript/            human-readable LaTeX manuscript (pdflatex + bibtex)
scripts/               integrity checker and Lean axiom audit
experiments/           exact-arithmetic data and scripts (Ramanujan role)
.claude/agents/        role subagents
LOG.md                 refutations, definition changes, decisions
CLAUDE.md              detailed working conventions (for humans and AI agents)
```

## Building

Requirements: Lean **4.36.0** (`lean`, `lake` on `PATH`), `pdflatex`, `bibtex`, `git`, `curl`.

```sh
make cache   # download prebuilt Mathlib (≈ 5 GB in .lake/), once after cloning
make check   # build + integrity rules + axiom audit
make pdf     # manuscript/main.pdf
```

## License

GPLv3. See `LICENSE`.
