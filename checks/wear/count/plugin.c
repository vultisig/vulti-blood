/* A plugin of qemu-user 8.2: the instructions the program has run so far, on all its threads, written to the file COUNT_FILE each time the
 * program makes the system call getpriority(4242, 0), which clock.c makes in the place of asking the time. TESTS ONLY. */
#include <fcntl.h>
#include <inttypes.h>
#include <qemu-plugin.h>
#include <stdlib.h>
#include <sys/mman.h>
#include <unistd.h>
QEMU_PLUGIN_EXPORT int qemu_plugin_version = QEMU_PLUGIN_VERSION;
static uint64_t count; static volatile uint64_t *shown;
static void ran(unsigned cpu, void *n) { (void)cpu; __atomic_fetch_add(&count, (uint64_t)(uintptr_t)n, __ATOMIC_RELAXED); }
static void block(qemu_plugin_id_t id, struct qemu_plugin_tb *tb) {
    (void)id; qemu_plugin_register_vcpu_tb_exec_cb(tb, ran, QEMU_PLUGIN_CB_NO_REGS, (void *)(uintptr_t)qemu_plugin_tb_n_insns(tb));
}
static void asked(qemu_plugin_id_t id, unsigned cpu, int64_t num, uint64_t a1, uint64_t a2, uint64_t a3, uint64_t a4, uint64_t a5, uint64_t a6, uint64_t a7, uint64_t a8) {
    (void)id; (void)cpu; (void)num; (void)a2; (void)a3; (void)a4; (void)a5; (void)a6; (void)a7; (void)a8;
    if ((uint32_t)a1 == 4242) *shown = __atomic_load_n(&count, __ATOMIC_RELAXED);
}
QEMU_PLUGIN_EXPORT int qemu_plugin_install(qemu_plugin_id_t id, const qemu_info_t *info, int argc, char **argv) {
    (void)info; (void)argc; (void)argv;
    int f = open(getenv("COUNT_FILE"), O_RDWR | O_CREAT, 0600); if (f < 0 || ftruncate(f, 4096)) return 1;
    shown = mmap(0, 4096, PROT_READ | PROT_WRITE, MAP_SHARED, f, 0); if (shown == MAP_FAILED) return 1;
    qemu_plugin_register_vcpu_tb_trans_cb(id, block); qemu_plugin_register_vcpu_syscall_cb(id, asked);
    return 0;
}
