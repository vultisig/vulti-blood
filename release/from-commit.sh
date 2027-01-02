#!/bin/sh
# release/from-commit.sh CHECKOUT HASH     Run before each platform's build, and again after it: the build is of the commit that the RELEASE line names.
# It refuses: another commit checked out, one that no branch of origin holds, and any changed or unknown file. Ignored files are listed, not refused.
set -eu
die() { echo "from-commit: $*" >&2; exit 1; }
at=${1:?the checkout} hash=${2:?the full hash of the RELEASE line}
case $hash in *[!0-9a-f]*) die "$hash is no full hash" ;; esac
[ "${#hash}" = 40 ] || die "$hash is no full hash"
[ "$(git -C "$at" rev-parse HEAD)" = "$hash" ] || die "the checkout is at $(git -C "$at" rev-parse HEAD), not $hash"
git -C "$at" fetch -q origin || die "origin can't be asked"
[ -n "$(git -C "$at" for-each-ref --contains "$hash" --format='%(refname)' refs/remotes/origin)" ] || die "no branch of origin holds $hash: push it first"
# Files that git was told not to look at would pass as clean.
hidden=$(git -C "$at" ls-files -v | grep '^[a-zS]' || true); [ -z "$hidden" ] || die "git is told not to look at: $hidden"
changed=$(git -C "$at" status --porcelain --untracked-files=all); [ -z "$changed" ] || die "not clean:
$changed"
git -C "$at" status --porcelain --ignored | sed -n 's/^!! /ignored: /p'
echo "from-commit: $at is $hash, clean and pushed"
