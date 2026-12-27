// reminder.exe < lines "oldest now last" in Unix seconds, oldest -1 for nothing: for each 1 or 0, whether the reminder is shown then.
#include "system.c"
#include <stdio.h>
int main(void) { long long o, n, l; while (scanf("%lld %lld %lld", &o, &n, &l) == 3) printf("%d\n", vw_reminder_due(o, n, l)); return 0; }
