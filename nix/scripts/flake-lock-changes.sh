#!/usr/bin/env bash
# Lists the inputs that differ between two flake.lock files as Markdown.
set -euo pipefail

jq --raw-output --null-input --slurpfile old "$1" --slurpfile new "$2" '
  $old[0].nodes as $before | $new[0].nodes | to_entries[]
  | .value.locked as $to | $before[.key].locked as $from
  | select($to != null and $to != $from)
  | if $from == null then "- `\(.key)`: added at `\($to.rev[:7])`"
    elif $to.type == "github" and $to.owner == $from.owner and $to.repo == $from.repo then
      "- `\(.key)`: [`\($from.rev[:7])` → `\($to.rev[:7])`](https://github.com/\($to.owner)/\($to.repo)/compare/\($from.rev)...\($to.rev))"
    else "- `\(.key)`: `\($from.rev[:7])` → `\($to.rev[:7])`" end'
