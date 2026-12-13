#!/usr/bin/env bash
# Fails unless the style.css Version is newer than the latest GitHub release
# and its tag is still free.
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

# Plain numbers only: sort -V would put 1.1.0-beta after 1.1.0.
if ! [[ "$version" =~ ^[0-9]+(\.[0-9]+)+$ ]]; then
    echo "::error file=style.css::Version $version isn't a plain version number like 1.2.0."
    exit 1
fi

if [ "$version" = "$latest" ] || [ "$(printf '%s\n%s\n' "$latest" "$version" | sort -V | tail -1)" != "$version" ]; then
    echo "::error file=style.css::This PR has the \"Release\" label, but Version $version isn't newer than the latest release ($latest). Bump Version in style.css, or remove the label."
    exit 1
fi

# Deleting a release on GitHub leaves its tag behind.  A new release would
# silently reuse that tag, and point at the old commit.
tags="$(gh api "repos/{owner}/{repo}/git/matching-refs/tags/$version" --jq '.[].ref')"
if grep -qxF "refs/tags/$version" <<< "$tags"; then
    echo "::error file=style.css::There's already a $version tag without a current release. Delete the tag, or bump Version in style.css."
    exit 1
fi
echo "Version $version is newer than the latest release ($latest)."
