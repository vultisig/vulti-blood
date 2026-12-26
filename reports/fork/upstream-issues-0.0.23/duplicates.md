# Has it been reported?

**This is not a real search.** This session gets 403 from upstream's issues, on the API and the web. What follows is a search of commit messages on dev 20de4302, which shows only issues that led to a
commit. **Whoever posts must search open and closed issues first**, with the words in the last column.

| Draft | Closest in git history | Proposal | Search for |
|---|---|---|---|
| 01 | **#5039**, closed by 6807d242; #789 (one case put off to 0.0.24); #868 | Read #5039 and #789 first. If one is open and covers an indexed place, comment there with the reproducer. Else a new issue that names #5039 | `view_escapes` match index loop regression |
| 02 | none. `volatile_zero` appears in 6 commits, on other things | new | `volatile_zero`, dead store, wipe dropped |
| 03 | none. #6375 (5a80415f) is near: LTO refused with a driver that is not clang | new | `BLOOD_RELEASE_CC` cdylib, libllvm |
| 04 | none on this. Generator fixes: #5484, #5843, #6016, #6209, #6317, #6829 | new | blood-swift retry, twice, buffer |
| 05 | #4945 (6f000bc5): IR export without clang; #3987 | new | `--emit ir` library, cdylib |
| 06 | none | new | constant time branch, unswitch, `black_box` |
| 07 | none | new | scrub, registers, stack wipe |
| 08 | trap and `defer` come up in some 20 commits, none read as this | new | trap defer Secret wipe |
| 09 | none; `tools/ctgrind` is the nearest | new | constant time attribute, secret type |
| 10 | #2890, #1695 and others on staticlib, none seen on Windows | new | staticlib windows |
