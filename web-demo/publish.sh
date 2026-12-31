#!/bin/sh
# Puts web-demo/page of a commit on the branch that GitHub Pages serves: gh-pages, which holds these files, .nojekyll and nothing else.
# The page is public: only a commit that is on main is published, and only if paste.cjs finds nothing left of a password in its memory and looks.cjs finds every text at its size.
#   publish.sh [--push] [commit]      the commit is origin/main unless one is named; without --push it only shows what would change
# The branch grows by a commit each time and is never replaced. PAGES_REMOTE: another repository, for a try.
set -eu
here=$(cd "$(dirname "$0")" && pwd); root=$(git -C "$here" rev-parse --show-toplevel)
push=; [ "${1:-}" != --push ] || { push=1; shift; }
remote=${PAGES_REMOTE:-$(git -C "$root" remote get-url origin)}
git -C "$root" fetch -q origin main
rev=$(git -C "$root" rev-parse "${1:-origin/main}")
git -C "$root" merge-base --is-ancestor "$rev" origin/main || { echo "$rev is not on main: not published" >&2; exit 1; }
t=$(mktemp -d); trap 'rm -rf "$t"' EXIT
git init -q -b gh-pages "$t/site"
if git -C "$t/site" fetch -q --depth 1 "$remote" gh-pages 2>/dev/null; then git -C "$t/site" reset -q --soft FETCH_HEAD
elif [ -n "$(git ls-remote "$remote" refs/heads/gh-pages)" ]; then echo "gh-pages is there and could not be fetched" >&2; exit 1; fi
git -C "$root" archive "$rev" web-demo/page web-demo/stamp.py checks/notices THIRD-PARTY-NOTICES.md NOTICE LICENSE | tar -xf - -C "$t"
line=$(python3 "$t/web-demo/stamp.py" --check) || { echo "$line" >&2; exit 1; }
node "$here/paste.cjs" "$t/web-demo/page" || { echo "the paste check fails: not published" >&2; exit 1; }
# Right after a paste as well: a copy that is let go of unwiped is there in one of three then, after a Lock only now and then.
NOW=1 RUNS=6 node "$here/paste.cjs" "$t/web-demo/page" || { echo "a paste leaves a copy: not published" >&2; exit 1; }
node "$here/looks.cjs" "$t/web-demo/page" || { echo "what the page draws does not fit: not published" >&2; exit 1; }
cp -R "$t/web-demo/page/." "$t/site/"
# Whose work is on the page, from the same commit (checks/notices/parts.txt).
python3 -B "$t/checks/notices/parts.py" put wasm "$t/site"; mv "$t/site/NOTICE" "$t/site/NOTICE.txt"; mv "$t/site/LICENSE" "$t/site/LICENSE.txt"
 : > "$t/site/.nojekyll"; chmod 644 "$t/site"/*.*
git -C "$t/site" add -A
if git -C "$t/site" rev-parse -q --verify HEAD >/dev/null && git -C "$t/site" diff --cached --quiet; then echo "it is there already: $line"; exit 0; fi
git -C "$t/site" -c user.name=vulti-admin -c user.email=32980929+vulti-admin@users.noreply.github.com commit -q -m "The web demo: $line

From $(git -C "$root" rev-parse --short "$rev")."
git -C "$t/site" show --stat --format=%s HEAD
if [ -n "$push" ]; then git -C "$t/site" push -q "$remote" gh-pages:gh-pages; echo "pushed: $line"; else echo "not pushed: $line"; fi
