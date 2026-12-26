/* The functions the app's Swift calls, so that a linker keeps what they need and no more: size.sh. */
#include <stddef.h>
#ifdef WITH
#include "tailcat.h"
void *used[] = {tc_address_parse, tc_client_dial, tc_client_disco_ping, tc_client_new, tc_close, tc_conn_read, tc_conn_write, tc_free,
                tc_info, tc_key_generate, tc_listener_accept, tc_server_listen, tc_server_new, tc_server_start, tc_token_cancel, tc_token_new};
#else
void *used[] = {NULL};
#endif
int main(int n, char **a) { (void)a; return used[n % (int)(sizeof used / sizeof *used)] != NULL; }
