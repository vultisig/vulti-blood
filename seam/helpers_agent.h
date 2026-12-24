// vulti-agent's MCP server and tool rules in Blood (blood/helpers/agent), and
// the core that the harness gives it. A text is a pointer and a length.
#include <stdint.h>

// ---- Blood gives these. 0 is a trap (blood_last_trap_msg says which).

// Runs an agent that keeps its files in `dir`, line by line, taking each line
// and giving each reply through the core's calls "harness.next" and
// "harness.reply". Gives 1.
int32_t vb_agent_run(const uint8_t *dir, uint64_t dir_len, const uint8_t *name, uint64_t name_len,
                     const uint8_t *version, uint64_t version_len);

// The program: MCP on two descriptors, which stay open, until `input` ends.
// Gives 1, or 2 when automatic sync did not start.
int32_t vb_agent_serve(const uint8_t *dir, uint64_t dir_len, const uint8_t *name, uint64_t name_len,
                       const uint8_t *version, uint64_t version_len, int32_t input, int32_t output);

// ---- The harness gives these: every call of the engine and core. The calls
// and their answers: harness-helpers/src/core.rs.

// Runs a call; its answer's length.
int64_t vh_agent_call(const uint8_t *request, uint64_t len);
// The answer to the last call on this thread, once. `out` has room for it.
void vh_agent_take(uint8_t *out, uint64_t cap);
