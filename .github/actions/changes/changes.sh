#!/usr/bin/env bash
set -euo pipefail

run_all() {
  build=true cspell=true cypress=true jest=true knip=true
}

build=false cspell=false cypress=false jest=false knip=false
changed_files=$(mktemp)
trap 'rm -f "$changed_files"' EXIT

base=$CI_BASE_SHA
case "$GITHUB_EVENT_NAME" in
  pull_request)
    base=$(git merge-base "$base" "$CI_HEAD_SHA") || base=
    ;;
  push)
    if [[ "$GITHUB_REF" != refs/heads/* ]]; then
      base=
    fi
    ;;
  *)
    base=
    ;;
esac

# Missing history, new branches, tags and manual runs use the full checks.
# Disable rename detection so the old and new paths both count.
if [[ -n "$base" ]] && git diff --no-renames --name-only -z "$base" "$CI_HEAD_SHA" -- > "$changed_files"; then
  while IFS= read -r -d '' path; do
    case "$path" in
      # The current CSpell glob matches non-hidden files under subdirectories.
      README.md|CHANGELOG.md|ci-optimization-report.md|.github/pull_request_template.md|.github/CODEOWNERS)
        continue
        ;;
    esac

    cspell=true
    case "$path" in
      docs/*.md)
        ;;
      tests/*|jest.config.json)
        jest=true knip=true
        ;;
      cypress/*|cypress.config.ts)
        cypress=true knip=true
        ;;
      build/*)
        build=true cypress=true knip=true
        ;;
      *)
        # Application files, CI, toolchain files and any unfamiliar paths may affect every check.
        run_all
        break
        ;;
    esac
  done < "$changed_files"
else
  run_all
fi

printf 'build=%s\ncspell=%s\ncypress=%s\njest=%s\nknip=%s\n' \
  "$build" "$cspell" "$cypress" "$jest" "$knip" >> "$GITHUB_OUTPUT"
