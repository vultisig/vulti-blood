/* The functions the app's Swift calls, so that a linker keeps what they need and no more: size.sh. */
#include <stddef.h>
#ifdef WITH
#include "vulti_net.h"
void *used[] = {vn_key_generate, vn_node_start, vn_node_address, vn_node_dial, vn_node_accept, vn_node_network_changed, vn_node_close,
                vn_node_is_closed, vn_node_free, vn_conn_read, vn_conn_write, vn_conn_close_write, vn_conn_close, vn_conn_is_direct,
                vn_conn_free, vn_cancel_new, vn_cancel, vn_cancel_free, vn_last_error, vn_string_free};
#else
void *used[] = {NULL};
#endif
int main(int n, char **a) { (void)a; return used[n % (int)(sizeof used / sizeof *used)] != NULL; }
