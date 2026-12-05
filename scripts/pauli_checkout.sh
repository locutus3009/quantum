#!/usr/bin/env bash
# Fresh clone of PR #N at its exact head, for the Pauli review (CLAUDE.md §8).
#   usage: scripts/pauli_checkout.sh N      → prints the clone path (.pauli/pr-N)
# The clone comes from GitHub, so the review sees what will be merged, not local state.
# Mathlib packages are hard-linked from the main checkout when lake-manifest.json is
# unchanged (no 7 GB download); otherwise they are fetched fresh with `lake exe cache get`.
set -euo pipefail
cd "$(dirname "$0")/.."
N=${1:?usage: pauli_checkout.sh PR_NUMBER}
dir=.pauli/pr-$N
rm -rf "$dir"; mkdir -p .pauli
git clone -q "$(git remote get-url origin)" "$dir"
git -C "$dir" fetch -q origin "pull/$N/head:pauli-pr-$N"
git -C "$dir" checkout -q "pauli-pr-$N"
head=$(gh pr view "$N" --json headRefOid -q .headRefOid 2>/dev/null)
[ "$(git -C "$dir" rev-parse HEAD)" = "$head" ] || { echo "head mismatch: clone vs PR $head" >&2; exit 1; }
if [ -d .lake/packages ] && cmp -s "$dir/lake-manifest.json" lake-manifest.json; then
  mkdir -p "$dir/.lake" && cp -al .lake/packages "$dir/.lake/packages"
else
  echo "lake-manifest.json differs from main checkout: fetching dependencies fresh" >&2
  (cd "$dir" && lake exe cache get >&2)
fi
echo "$dir"
