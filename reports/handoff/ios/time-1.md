# The iPhone's speed table, in the simulator (entry 69)

4463 (main 6714d332f), 2027-01-01. Simulator, iOS 27.2, on an Apple M5 Max with macOS 26.6. Five rounds, load 5 to 14: **not a quiet
Mac**, and a Mac is faster than a phone. The numbers compare builds; they don't say what a person feels on an iPhone.

| | median, ms | worst | stood still at most | rounds |
|---|---|---|---|---|
| picture key read | 386 | 393 | 113 | 5 |
| opened, 1 login | 52 | 68 | 68 | 5 |
| CSV of 1,000 read and shown | 26 | 32 | 32 | 5 |
| 1,000 logins imported | 295 | 295 | 25 | 5 |
| locked | 16 | 16 | 18 | 5 |
| picture key read, again | 314 | 334 | 63 | 5 |
| opened, 1,001 logins | 61 | 79 | 61 | 5 |
| Settings | 18 | 19 | 24 | 5 |
| six letters in Search | 47 | 59 | 59 | 3 |
| login opened | 69 | 84 | 84 | 3 |

- **Not as the script stands.** On 4463 `time.sh` stops at "Choose your key" and at the CSV: both open the real Files window there, which
  fails (83). In a scratch copy one line makes a scripted opening take the test folder, and the script lacks its two
  presses of "Choose your key".
- **Two rounds lack the last two rows.** In rounds 1 and 4 the script didn't find the row it searched for. Likely the script: it asks
  for "site770.example, ada770", and the row can read "site770.example, Recent, ada770", as it did in six runs after.
  Not proven for those two rounds.
