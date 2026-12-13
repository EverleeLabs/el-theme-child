#!/usr/bin/env bash
# Fails unless the style.css Version is newer than the latest GitHub release.
# Used by the Release workflow, before and after merging a PR labeled "Release".
#
# Needs gh, with GH_TOKEN set in Actions.

set -euo pipefail

# The header is a docblock, so the line reads " * Version: 1.0.1".
version="$(sed -nE 's/^[[:space:]*]*Version:[[:space:]]*([^[:space:]]+).*/\1/p' style.css | head -1)"
latest="$(gh api 'repos/{owner}/{repo}/releases/latest' --jq .tag_name)"
latest="${latest#v}"

if [ -z "$version" ]; then
    echo "::error file=style.css::No Version line in the style.css header."
    exit 1
fi

if [ "$version" = "$latest" ] || [ "$(printf '%s\n%s\n' "$latest" "$version" | sort -V | tail -1)" != "$version" ]; then
    echo "::error file=style.css::This PR has the \"Release\" label, but Version $version isn't newer than the latest release ($latest). Bump Version in style.css, or remove the label."
    exit 1
fi
echo "Version $version is newer than the latest release ($latest)."
