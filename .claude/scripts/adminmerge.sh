#!/bin/bash
set -u
pr=${1:?pr number}
head=$(gh pr view "$pr" --json headRefName --jq .headRefName)
gh pr merge "$pr" --squash --admin --delete-branch >/dev/null 2>&1
echo "$pr $(gh pr view "$pr" --json state --jq .state)"
for id in $(gh run list --branch "$head" --json databaseId,status --jq '.[]|select(.status!="completed")|.databaseId'); do
  gh run cancel "$id" >/dev/null 2>&1 && echo "cancelled $id"
done
