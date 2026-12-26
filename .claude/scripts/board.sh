#!/bin/bash
set -u
status=${1:?Todo|In Progress|Done}; shift
fields=$(gh project field-list 1 --owner NotFabianML --format json)
field=$(jq -r '.fields[]|select(.name=="Status").id' <<<"$fields")
option=$(jq -r --arg s "$status" '.fields[]|select(.name=="Status").options[]|select(.name==$s).id' <<<"$fields")
project=$(gh project list --owner NotFabianML --format json | jq -r '.projects[]|select(.number==1).id')
items=$(gh project item-list 1 --owner NotFabianML --format json --limit 100)
for n in "$@"; do
  id=$(jq -r --argjson n "$n" '.items[]|select(.content.number==$n).id' <<<"$items")
  [ -n "$id" ] && gh project item-edit --id "$id" --project-id "$project" --field-id "$field" --single-select-option-id "$option" >/dev/null && echo "#$n -> $status"
done
