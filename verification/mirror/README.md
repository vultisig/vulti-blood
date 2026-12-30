# Decoy selection and proposal resolution

[Runner](run.sh) uses the build43 sync, behind and actlog packages in a temporary workspace. [Staging](stage.py) takes the macOS mirror algorithm, copy and plan functions, their helpers and constants from the checkout. It redirects the vault and entropy namespaces to sync's own vault copy. It omits the native handle and buffer wrappers. The site layer uses the input host unchanged. All keys and entries are fixtures.

## Selection

The [selection graph](mirror_tests.blood) has four states and 16 edges. Each edge creates the parent and decoy, opens the decoy, and materializes one of four subsets of two logins. It applies each possible next selection. A deleted login and a file accompany every selection. The check requires exactly the selected credentials, with no password history, owner-only TOTP markers or files. It writes and parses the log, empties the session cache, reconciles again and requires an identical request to leave the log alone. It switches back at the previous update time to exercise deletion ties, then reapplies the new selection.

The [five pCIC contracts](../cic/evidence/mirror.log) prove that the projected display count, serialized count and emission predicates agree, and that emission is equivalent to selection plus the bridge's copy predicate. [Source extraction](../cic/mirror/stage.py) treats membership and absence of a file as Boolean inputs. All four callees are proved together. Dropping the file exclusion from the staged emission predicate left a goal open and [blocked certification](../cic/evidence/mirror.mutation) under the same statement lock.

The contract trusts the mapping to those fields. It excludes vector operations, serialization, the construction of the selection list, and ordering under concurrent changes. The graph exercises the bridge's copy logic with a supplied selection. It does not invoke the UI. The real vault is intentionally allowed to open its decoy and to copy selected content. These checks cannot establish that an observer cannot detect a decoy.

## Pending changes

The [resolution graph](proposal_tests.blood) has one initial state and 16 complete runs. It combines both arrival orders, two clock values and four decisions on an existing login. An unauthenticated update stays pending. Rejection retains the old password, acceptance changes it, a separate save preserves both entries, and a nonexistent target fails without changing the serialized log. The model parses the log before and after the decision and clears the cache. After a completed decision, replay cannot restore the pending proposal or resolve it again.

For a version at time 10 and a clock at 5, the authenticated update writes version 11 with history time 5. Reconciliation keeps the later prior password date 10 and writes the merged version at 13. At clock time 50 both final dates are 50. The test checks both the intermediate authenticated ciphertext and the final view. It does not assert a global clock invariant.
