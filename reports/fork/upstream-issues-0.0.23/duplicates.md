# Has it been reported?

**This is not a real search.** This session gets 403 from upstream's issues, on the API and the web. What follows is a search of commit messages on dev 20de4302, which shows only issues that led to a
commit. **Whoever posts must search open and closed issues first**, with the words in the last column.

| Draft | Closest in git history | Proposal | Search for |
|---|---|---|---|
| 01 | **#789, open**: caused by its change, 5f749a02 (#868), shown by building before and at it; a different fault, as 789 asks for more to be accepted and 01 is code no longer accepted (`repro/issue-789/`). #5039, closed: the same class, partly reverted | The short comment on 789 (`01-comment-for-789.md`). A new issue only if they would rather have one: `01-view-escapes-regression.md` | done by the posting session |
| 02 | none. `volatile_zero` appears in 6 commits, on other things | new | `volatile_zero`, dead store, wipe dropped |
| 03 | none. #6375 (5a80415f) is near: LTO refused with a driver that is not clang | new | `BLOOD_RELEASE_CC` cdylib, libllvm |
| 04 | none on this. Generator fixes: #5484, #5843, #6016, #6209, #6317, #6829 | new | blood-swift retry, twice, buffer |
| 05 | #4945 (6f000bc5): IR export without clang; #3987 | new | `--emit ir` library, cdylib |
| 06 | none | new | constant time branch, unswitch, `black_box` |
| 07 | none | new | scrub, registers, stack wipe |
| 08 | trap and `defer` come up in some 20 commits, none read as this | new | trap defer Secret wipe |
| 09 | none; `tools/ctgrind` is the nearest | new | constant time attribute, secret type |
| 10 | #2890, #1695 and others on staticlib, none seen on Windows | new | staticlib windows |
