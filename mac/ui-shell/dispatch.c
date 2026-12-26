/* Linux stand-ins for the few functions of Apple's libdispatch that blood/ui_shell/jobs.blood rests on, so that commands.sh runs its
   threads for real. Written for this test; nothing of Apple's. */
#include <pthread.h>
#include <semaphore.h>
#include <stdint.h>
#include <stdlib.h>
#include <time.h>
struct job { void (*f)(void *); void *word; };
static void *run(void *p) { struct job j = *(struct job *)p; free(p); j.f(j.word); return 0; }
void *dispatch_semaphore_create(long n) { sem_t *s = malloc(sizeof *s); sem_init(s, 0, n); return s; }
void dispatch_release(void *s) { sem_destroy(s); free(s); }
long dispatch_semaphore_signal(void *s) { sem_post(s); return 0; }
uint64_t dispatch_time(uint64_t from, int64_t plus) { struct timespec t; clock_gettime(CLOCK_REALTIME, &t); return t.tv_sec * 1000000000ull + t.tv_nsec + plus; }
long dispatch_semaphore_wait(void *s, uint64_t until) {
    if (until == 0) return sem_trywait(s);
    if (until == ~0ull) return sem_wait(s);
    struct timespec t = { until / 1000000000ull, until % 1000000000ull };
    return sem_timedwait(s, &t);
}
void *dispatch_get_global_queue(long kind, unsigned long flags) { (void)kind; (void)flags; return (void *)1; }
void dispatch_async_f(void *q, void *word, void (*f)(void *)) {
    (void)q; struct job *j = malloc(sizeof *j); j->f = f; j->word = word;
    pthread_t t; pthread_attr_t a; pthread_attr_init(&a); pthread_attr_setstacksize(&a, 8 << 20);
    pthread_create(&t, &a, run, j); pthread_detach(t);
}
