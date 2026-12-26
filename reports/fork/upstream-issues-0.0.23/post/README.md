# Posting the upstream issues

Decisions 23 and 24. The cloud sessions' GitHub token may not create issues
in `anomalyco/blood`, so they are posted from the owner's machine.

    git pull
    cd reports/fork/upstream-issues-0.0.23/post
    gh auth status          # note which account will post
    ./post-ready.sh

`READY` lists what is cleared; `posted.tsv` records each issue's URL, so a
second run posts only what is new. Commit and push `posted.tsv` (by name)
after each run. Issues, and the one comment on 950 the owner allowed (it posts only once its file says CLEARED). No other comments, no pull requests, no replies to
maintainers without the owner. Do not edit a draft's text.
