#!/usr/bin/env bash
# Fresh clone of PR #N at its exact head, for the Pauli review (CLAUDE.md §8).
#   usage: scripts/pauli_checkout.sh N      → prints the clone path (.pauli/pr-N)
# The *source tree* comes from GitHub at the exact PR head, so the review sees what will be
# merged. The *dependencies* are not fresh: when lake-manifest.json is unchanged,
# `.lake/packages` (Mathlib and friends, sources and prebuilt oleans) is hard-linked from the
# caller's worktree (no 7 GB download). The clone therefore shares the caller's package files,
# inode for inode; a write lake made into them would change the caller's copy too. Guards:
# every package must sit at the manifest's revision with a clean worktree, and every external
# module the PR imports must already be up to date (`lake build --no-build`), so the clone's
# build has nothing to rebuild inside the shared packages. If a guard fails, the script stops;
# delete the clone's .lake and fetch fresh with `lake exe cache get` instead.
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
  # guard 1: shared packages are exactly the manifest's revisions, sources unmodified
  python3 -I - "$dir/lake-manifest.json" <<'PY' || exit 1
import json, subprocess, sys
bad = []
for p in json.load(open(sys.argv[1]))["packages"]:
    d = ".lake/packages/" + p["name"]
    head = subprocess.run(["git", "-C", d, "rev-parse", "HEAD"], capture_output=True, text=True).stdout.strip()
    dirty = subprocess.run(["git", "-C", d, "status", "--porcelain", "--untracked-files=no"],
                           capture_output=True, text=True).stdout.strip()
    if head != p["rev"] or dirty:
        bad.append(f"{p['name']}: HEAD {head[:12]} vs manifest {p['rev'][:12]}{', modified' if dirty else ''}")
if bad:
    sys.exit("shared .lake/packages differ from lake-manifest.json:\n  " + "\n  ".join(bad))
PY
  mkdir -p "$dir/.lake" && cp -al .lake/packages "$dir/.lake/packages"
  # guard 2: nothing the PR imports from the packages needs rebuilding (no writes into them)
  ext=$(cd "$dir" && grep -rhoE "^(public |private |meta )*import (all )?[A-Za-z][A-Za-z0-9_.']*" \
          Quantum Quantum.lean | awk '{print $NF}' | grep -v '^Quantum' | sort -u)
  if [ -n "$ext" ] && ! (cd "$dir" && lake build --no-build $ext >/dev/null 2>&1); then
    echo "PR imports dependency modules that are not built in the shared packages; refusing to" \
         "build into hard-linked files. Remove $dir/.lake and run 'lake exe cache get' there." >&2
    exit 1
  fi
else
  echo "lake-manifest.json differs from main checkout: fetching dependencies fresh" >&2
  (cd "$dir" && lake exe cache get >&2)
fi
echo "$dir"
