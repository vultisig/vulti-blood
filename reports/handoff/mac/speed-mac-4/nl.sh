cd SCRATCH/mac3/e60; export BLOOD_UI_TEST_PASTEBOARD=vulti-e60
./gate.sh > logs/speed-main-nolarge.txt; MallocLargeCache=0 keep/speed-main "10000 logins" >> logs/speed-main-nolarge.txt 2>&1; uptime >> logs/speed-main-nolarge.txt
./gate.sh > logs/cmp-nolarge.out; MallocLargeCache=0 sh vb/blood/ui_app/compare.sh vulti-ui cmp-nolarge 3 10000 >> logs/cmp-nolarge.out 2>&1; echo DONE >> logs/cmp-nolarge.out
