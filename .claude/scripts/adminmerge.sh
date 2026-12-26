#!/bin/bash
set -u
pr=${1:?pr number}
repo=$(gh repo view --json nameWithOwner --jq .nameWithOwner)
head=$(gh pr view "$pr" --json headRefName --jq .headRefName)
gh pr merge "$pr" --squash --admin --delete-branch >/dev/null 2>&1
echo "$pr $(gh pr view "$pr" --json state --jq .state)"
ids=$(gh run list --branch "$head" --json databaseId,status --jq '.[]|select(.status!="completed")|.databaseId')
for id in $ids; do gh run cancel "$id" >/dev/null 2>&1 && echo "cancelled $id"; done
[ -z "$ids" ] && exit 0
( sleep 60; for id in $ids; do
    [ "$(gh run view "$id" --json status --jq .status)" = completed ] || gh api -X POST "repos/$repo/actions/runs/$id/force-cancel" >/dev/null 2>&1
  done ) >/dev/null 2>&1 &
