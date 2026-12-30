# Timed-out disk calls

[Staging](stage.py) extracts State and six functions from [patient.blood](../../../blood/ui_app/core/patient.blood). It checks the surrounding lock and routing fragments in that file and [jobs.blood](../../../blood/ui_app/jobs.blood). The checker verifies extracted functions and four [callers](model.blood) with five proved call edges.

A second claim without completion always fails. Zero denotes refusal. The worker now refuses an outstanding call or an exhausted u64 sequence instead of incrementing again. The timeout registers an outstanding call at most once. For a matching pending request, the two possible serialized orders of timeout and completion add and remove a registration exactly when timeout wins.

The [induction](worker.proof) preserves equality of Late.out and the sum of two worker flags across arbitrary serialized single-worker updates from consistent state. An ordinary dispatch requires a quiet snapshot. Cleanup may proceed while a call is away. This assumes mutual exclusion, matching request numbers and correct routing of flag changes to the shared counter. The check cannot stop already queued work or prevent a timeout after the snapshot. Scheduling, channels, OS writes, crashes and multiple processes remain outside the proof.

Run ./run.sh PRODUCER VULTI_BLOOD to rebuild or append --replay for strict replay. [Four mutations](mutate.sh) leave four contracts open under the same specification lock. The [threaded test](../../../blood/ui_app/tests/full_disk_tests.blood) holds two calls open and releases them separately, checking the count falls from two to one to zero. See the [UI run](../concurrent/ui25.log).
