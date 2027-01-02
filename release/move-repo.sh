#!/bin/bash
# The move of 2 January 2027 (reports/repo-move.md): vulti becomes vulti-legacy, vulti-blood becomes vulti, vulti.org follows.
#   move-repo.sh prepare    fetches 26.9's release files and pushes the old versions' tags. Nobody sees a change.
#   move-repo.sh switch     the two renames, the release, the site. The site and the downloads are away for some minutes.
#   move-repo.sh private    vulti-legacy becomes private, once the site and every download are right.
# By the owner, signed in to gh as an admin of both repositories. Each can be run again: it goes on from where it stopped.
set -euo pipefail
ORG=vultisig; OLD=$ORG/vulti-legacy; NEW=$ORG/vulti; BEFORE=$ORG/vulti-blood
W=${MOVE_DIR:-$HOME/.cache/vulti-move}; mkdir -p "$W/files"
V269=fd40ba83ed9e228facafff53b1f6b2c90b1c0f21
TAGS="v26.6=1a9a3b2fb953502fd6b26c7d001793da74e3f8d6 v26.7=a14c2ca087959e42b7ca4100cef9a80c84049122 v26.8=1bf5529fdf972070cc807410955d18f1906b84ca v26.9=$V269
legacy/align=3f6bfc16e1a3f8523e2858d2e237a0acfd4f8ab8 legacy/agent=8261e5a51338e9c59c07a1d96734c49cd291489f legacy/main=0ba8432506ac4837b2d5504e6697a8616e089ca0"
SUMS=c45d770df5a9326e9a549ec2cd70538b7e585097a627f049a9c63cca914ccf79     # of SHA256SUMS itself
say() { echo "move: $*"; }
die() { echo "move: STOPPED. $*" >&2; exit 1; }
sum() { shasum -a 256 "$1" | cut -d' ' -f1; }
name_of() { gh api "repos/$1" --jq .full_name 2> /dev/null || true; }          # an old name leads to the new one, so ask what it is called
g() { git -c credential.helper= -c credential.helper='!gh auth git-credential' "$@"; }
again() { local n=$1 i; shift; for i in $(seq "$n"); do "$@" && return 0; sleep "${MOVE_WAIT:-10}"; done; return 1; }
renamed() { [ "$(name_of "$OLD")" = "$OLD" ]; }
done_() { renamed && [ "$(name_of "$BEFORE")" = "$NEW" ]; }

files_right() {
    [ -f "$1/SHA256SUMS" ] && [ "$(sum "$1/SHA256SUMS")" = $SUMS ] || return 1
    (cd "$1" && shasum -a 256 -c SHA256SUMS > /dev/null 2>&1) && [ "$(ls "$1" | wc -l | tr -d ' ')" = 12 ]
}
tags_right() {
    local at t; at=$(g ls-remote --tags "https://github.com/$1") || return 1
    for t in $TAGS; do echo "$at" | grep -q "^${t#*=}[[:space:]]refs/tags/${t%%=*}\$" || return 1; done
}

prepare() {
    local from=$NEW to=$BEFORE t refs=""
    if done_; then to=$NEW; from=$OLD; elif renamed; then from=$OLD; fi
    if ! files_right "$W/files"; then
        say "26.9's 12 files (730 MB)"; gh release download v26.9 -R "$from" -D "$W/files" --clobber
        files_right "$W/files" || die "the files in $W/files are not 26.9's"
    fi
    gh release view v26.9 -R "$from" --json body --jq .body > "$W/notes.md.new"; [ ! -s "$W/notes.md.new" ] || mv "$W/notes.md.new" "$W/notes.md"
    [ -s "$W/notes.md" ] || die "no release notes"
    if ! tags_right "$to"; then
        say "the old versions' tags"
        [ -d "$W/old.git" ] || { rm -rf "$W/old.new"; g clone -q --mirror "https://github.com/$from" "$W/old.new"; mv "$W/old.new" "$W/old.git"; }
        for t in $TAGS; do g -C "$W/old.git" cat-file -e "${t#*=}^{commit}" || die "$t is not in $from"; refs="$refs ${t#*=}:refs/tags/${t%%=*}"; done
        # All seven in one push: the v tags hold the old app's release workflow, and GitHub starts nothing for more than three tags at once.
        g -C "$W/old.git" push -q --atomic "https://github.com/$to" $refs
        tags_right "$to" || die "the tags are not all in $to"
    fi
    say "prepared: 12 files, 7 tags"
}

downloads_right() {
    local f want got
    while read -r want f; do
        f=${f#\*}; got=$(gh api "repos/$NEW/releases/latest" --jq ".assets[] | select(.name == \"$f\") | .digest") || return 1
        [ "$got" = "sha256:$want" ] || { say "$f is not right in the release"; return 1; }
        curl -fsSIL -o /dev/null "https://github.com/$NEW/releases/latest/download/$f" || { say "$f cannot be fetched"; return 1; }
    done < "$W/files/SHA256SUMS"
}
site_right() {
    local p
    for p in / /docs.html /help.json /privacy.html /.well-known/apple-app-site-association /.well-known/assetlinks.json /app/; do
        curl -fsSL -o /dev/null "https://vulti.org$p" 2> /dev/null || { say "not there yet: vulti.org$p"; return 1; }
    done
    p=$(curl -fsSL https://vulti.org/) || return 1
    case $p in *apple-itunes-app*) ;; *) say "vulti.org is still the old site"; return 1 ;; esac
}
pages_on() {
    gh api -X PUT "repos/$NEW/pages" -f build_type=workflow > /dev/null 2>&1 || gh api -X POST "repos/$NEW/pages" -f build_type=workflow > /dev/null || return 1
    gh api -X PUT "repos/$NEW/pages" -f cname=vulti.org > /dev/null
}

switch() {
    prepare
    gh api "repos/$BEFORE/contents/.github/workflows/pages.yml?ref=main" > /dev/null || die "the site is not on main yet"
    if ! renamed; then
        say "vulti becomes vulti-legacy"
        gh api -X PUT "repos/$NEW/pages" -F cname=null > /dev/null || die "the domain could not be taken from the old repository; nothing is renamed"
        gh api -X PATCH "repos/$NEW" -f name=vulti-legacy > /dev/null
        again 6 renamed || die "vulti-legacy is not there"
    fi
    if ! done_; then
        say "vulti-blood becomes vulti"
        gh api -X PATCH "repos/$BEFORE" -f name=vulti -f homepage=https://vulti.org -f description="Private server-less password manager" > /dev/null
        again 6 done_ || die "the new vulti is not there"
    fi
    tags_right "$NEW" || die "the tags are not in $NEW"
    if ! gh release view v26.9 -R "$NEW" > /dev/null 2>&1; then
        say "the release v26.9"
        gh release create v26.9 -R "$NEW" --verify-tag --draft --title "Vulti v26.9" --notes-file "$W/notes.md"
    fi
    if [ "$(gh release view v26.9 -R "$NEW" --json isDraft --jq .isDraft)" = true ]; then
        gh release upload v26.9 "$W"/files/* -R "$NEW" --clobber; gh release edit v26.9 -R "$NEW" --draft=false --latest
    fi
    again 6 downloads_right || die "a download is not right"
    say "the downloads are right; now the site"
    again 12 pages_on || die "vulti.org could not be set. In GitHub: vulti, Settings, Pages: source GitHub Actions, domain vulti.org. Then run this again"
    # The environment was made for the branch gh-pages; the site is published from main.
    gh api -X POST "repos/$NEW/environments/github-pages/deployment-branch-policies" -f name=main > /dev/null 2>&1 || true
    gh api -X PUT "repos/$NEW/private-vulnerability-reporting" > /dev/null || say "turn on by hand: vulti, Settings, Security, private vulnerability reporting"
    gh workflow run pages.yml -R "$NEW" --ref main
    again 60 site_right || die "the site is not up yet. Look at https://github.com/$NEW/actions/workflows/pages.yml, then run this again"
    gh api -X PUT "repos/$NEW/pages" -F https_enforced=true > /dev/null 2>&1 || say "HTTPS is not enforced yet (the certificate): run this again in an hour"
    for i in 5 14 63; do [ "$(gh issue view $i -R "$OLD" --json url --jq .url 2> /dev/null)" != "https://github.com/$OLD/issues/$i" ] || gh issue transfer $i "$NEW" -R "$OLD"; done
    say "DONE. https://github.com/$NEW and https://vulti.org. Later: move-repo.sh private"
}

private() {
    done_ || die "the switch has not been done"
    tags_right "$NEW" && downloads_right && site_right || die "not everything is in the new repository"
    gh repo edit "$OLD" --visibility private --accept-visibility-change-consequences
    say "vulti-legacy is private"
}

case ${1:-} in prepare|switch|private) ;; *) sed -n '2,6p' "$0"; exit 2 ;; esac
gh auth status > /dev/null 2>&1 || die "sign in first: gh auth login"
for r in "$NEW" "$BEFORE"; do [ "$(gh api "repos/$r" --jq .permissions.admin)" = true ] || die "this account is no admin of $r"; done
"$1"
