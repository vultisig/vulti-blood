// A core that knows nothing, so that the SSH library and the agent link into
// programs of their own: for their size, and to see that they link elsewhere.
//   cc -DSSH stubs.c libvb_ssh.a      cc -DAGENT stubs.c libvb_agent.a
#include <stdint.h>
#include <string.h>
#ifdef SSH
int64_t vh_ssh_keys(uint8_t *out, uint64_t n) { return 0; }
int64_t vh_ssh_on_curve(const uint8_t *p, uint64_t n) { return 0; }
int64_t vh_ssh_sha256(const uint8_t *p, uint64_t n, uint8_t *out, uint64_t m) { memset(out, 0, m); return 0; }
int64_t vh_ssh_sign(const uint8_t *k, uint64_t kn, const uint8_t *s, uint64_t sn, const uint8_t *d, uint64_t dn, uint8_t *out, uint64_t n) { return 0; }
int32_t vb_ssh_serve(int32_t fd);
int main(void) { return !vb_ssh_serve(0); }
#else
// "ok", no events, no results.
static const uint8_t answer[] = {0, 0, 0, 2, 'o', 'k', 0, 0, 0, 1, '0'};
int64_t vh_agent_call(const uint8_t *p, uint64_t n) { return sizeof answer; }
void vh_agent_take(uint8_t *out, uint64_t n) { memcpy(out, answer, sizeof answer); }
int32_t vb_agent_serve(const uint8_t *, uint64_t, const uint8_t *, uint64_t, const uint8_t *, uint64_t, int32_t, int32_t);
int main(int argc, char **argv) {
  const uint8_t *dir = (const uint8_t *)(argc > 1 ? argv[1] : "/nowhere");
  return !vb_agent_serve(dir, strlen((const char *)dir), (const uint8_t *)"stub", 4, (const uint8_t *)"0", 1, 0, 1);
}
#endif
