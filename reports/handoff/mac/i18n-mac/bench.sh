. SCRATCH/e94/env.sh; fk; old; unset UI_REV
cd $E/cwd; sh $V/checks/i18n/run.sh $E/v3f $E/ib; echo "run rc $?"
sh $V/checks/i18n/bench.sh $E/ib $E/v3f; echo "bench rc $?"; uptime
