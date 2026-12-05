#!/usr/bin/env bash
# Inline review threads on a PR (CLAUDE.md §8). All comments must be signed (first line
# `**Role:**`). With a single GitHub account only COMMENT reviews are possible, which is enough.
#
#   gh_threads.sh inline N FILE.json    post a COMMENT review with inline comments (Pauli)
#       FILE.json: {"body": "**Pauli:** …", "comments": [
#                    {"path": "scripts/x.sh", "line": 12, "body": "**Pauli:** K.1 …"}, …]}
#       Lines must lie inside the PR diff (new side); otherwise GitHub returns 422.
#       commit_id is set to the current PR head automatically.
#   gh_threads.sh list N                unresolved threads: THREAD_ID COMMENT_ID path:line first-line
#   gh_threads.sh list-all N            all threads, with resolved state
#   gh_threads.sh reply N COMMENT_ID FILE   reply inside a thread (trio), body from FILE
#   gh_threads.sh resolve THREAD_ID     mark a thread resolved (Pauli only, when satisfied)
set -euo pipefail
repo=$(gh repo view --json nameWithOwner -q .nameWithOwner 2>/dev/null)
owner=${repo%/*}; name=${repo#*/}
threads() {
  gh api graphql -F owner="$owner" -F name="$name" -F n="$1" -f query='
    query($owner:String!,$name:String!,$n:Int!){repository(owner:$owner,name:$name){
      pullRequest(number:$n){reviewThreads(first:100){nodes{id isResolved path line
        comments(first:1){nodes{databaseId body}}}}}}}' 2>/dev/null \
  | python3 -I -c '
import sys, json
only_open = sys.argv[1] == "1"
for t in json.load(sys.stdin)["data"]["repository"]["pullRequest"]["reviewThreads"]["nodes"]:
    if only_open and t["isResolved"]: continue
    c = t["comments"]["nodes"][0]
    first = " ".join(c["body"].split())[:90]
    state = "" if only_open else ("RESOLVED " if t["isResolved"] else "OPEN ")
    print(state + " ".join([t["id"], str(c["databaseId"]), "%s:%s" % (t["path"], t["line"]), first]))
' "$2"
}
case ${1:-} in
  inline)
    head=$(gh pr view "$2" --json headRefOid -q .headRefOid 2>/dev/null)
    python3 -I -c '
import sys, json
d = json.load(open(sys.argv[1])); d["commit_id"] = sys.argv[2]; d["event"] = "COMMENT"
for c in d.get("comments", []): c.setdefault("side", "RIGHT")
assert d["body"].startswith("**") and all(c["body"].startswith("**") for c in d.get("comments", [])), "unsigned comment"
json.dump(d, sys.stdout)' "$3" "$head" \
    | gh api -X POST "repos/$repo/pulls/$2/reviews" --input - -q .html_url ;;
  list)     threads "$2" 1 ;;
  list-all) threads "$2" 0 ;;
  reply)
    head -c 2 "$4" | grep -q '^\*\*' || { echo "unsigned reply" >&2; exit 1; }
    gh api -X POST "repos/$repo/pulls/$2/comments/$3/replies" -F body=@"$4" -q .html_url ;;
  resolve)
    gh api graphql -f id="$2" -f query='mutation($id:ID!){resolveReviewThread(input:{threadId:$id}){thread{isResolved}}}' -q .data.resolveReviewThread.thread.isResolved ;;
  *) sed -n '2,15p' "$0"; exit 2 ;;
esac
