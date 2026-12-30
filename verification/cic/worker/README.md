# Timed-out disk calls: six state updates cut from `patient.blood`, and a counter model

<!-- scope:begin -->
**What this is a proof of.**

- **Of:** `claim`, `abandon`, `complete`, `begin_job`, `account`, `dispatch`, cut whole from `blood/ui_app/core/patient.blood`; nine call-site fragments must each occur once. `tally`, `admit`, `twice`, `race` are models written for the proof. There is no original: the mechanism is the port's own.
- **Shows:** The six functions meet their postconditions; a second `claim` gives nothing; timeout and completion in either order end with the call no longer out. A counter stepped by the model equals the sum of two flags.
- **Assumes:** `account`: the counter is not at its limits; no call site is shown to respect that. The counter theorem assumes each step obeys the counting rule and changes one flag: that is its conclusion for one step. That the program updates `Late.out` so is assumed.
- **Does not show:** That no disk write lands after a job is given up, or that no work starts while a call is out. The test added with the change (c66496ca) was not run on the earlier code and would pass there by reading.
<!-- scope:end -->

[Staging](stage.py) extracts State and six functions from [patient.blood](../../../blood/ui_app/core/patient.blood). It checks the surrounding lock and routing fragments in that file and [jobs.blood](../../../blood/ui_app/jobs.blood). The checker verifies the extracted functions and four models written for the proof ([model.blood](model.blood)) that call them, with five proved call edges.

A second claim without completion always fails. Zero denotes refusal. The worker now refuses an outstanding call or an exhausted u64 sequence instead of incrementing again. The timeout registers an outstanding call at most once. For a matching pending request, the two possible serialized orders of timeout and completion add and remove a registration exactly when timeout wins.

The [induction](worker.proof) shows that a counter updated by the tally model stays equal to the sum of two flags when each step changes at most one flag; that Late.out in the program is updated this way is assumed. An ordinary dispatch requires a quiet snapshot. Cleanup may proceed while a call is away. This assumes mutual exclusion, matching request numbers and correct routing of flag changes to the shared counter. The check cannot stop already queued work or prevent a timeout after the snapshot. Scheduling, channels, OS writes, crashes and multiple processes remain outside the proof.

Run ./run.sh PRODUCER VULTI_BLOOD to rebuild or append --replay for strict replay. [Four mutations](mutate.sh) leave four contracts open under the same specification lock. The [threaded test](../../../blood/ui_app/tests/full_disk_tests.blood) holds two calls open and releases them separately, checking the count falls from two to one to zero. See the [UI run](../concurrent/ui25.log).
