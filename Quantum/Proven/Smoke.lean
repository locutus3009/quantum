module

public import Mathlib.RingTheory.HopfAlgebra.Basic
public import Mathlib.NumberTheory.LSeries.HurwitzZetaValues

/-!
# Toolchain smoke test

Checks that Mathlib's Hopf-algebra and zeta-value API are available. Delete this file
once real milestone files exist (and update `Quantum/Proven.lean`).
-/

public section

namespace Quantum.Smoke

open Real

/-- The antipode of a Hopf algebra is available in Mathlib as an `R`-linear map. -/
noncomputable def antipodeOf (R A : Type*) [CommSemiring R] [Semiring A] [HopfAlgebra R A] :
    A →ₗ[R] A :=
  HopfAlgebra.antipode R

/-- `ζ(2) = π² / 6` (Euler), via Mathlib. This is the first multiple zeta value. -/
theorem zeta_two : riemannZeta 2 = (π : ℂ) ^ 2 / 6 := riemannZeta_two

end Quantum.Smoke

end
