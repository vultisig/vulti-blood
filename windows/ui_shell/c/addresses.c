#include <winsock2.h>
#include <ws2ipdef.h>
#include <iphlpapi.h>
#include <netioapi.h>
#include <windows.h>
#include <stdint.h>
#include <stdlib.h>
#include <stdbool.h>

// The addresses of this PC's network adapters, as Go's net has them (interface_windows.go): each of an adapter's own ones with the length of its network, whatever
// state it is in. One after the other in `to`: 16 bytes (IPv4 as ::ffff:a.b.c.d), the length in bits of the 128, 1 up | 2 loopback, the length of the
// adapter's name, the name in UTF-8. How many bytes that is; more than `room`: nothing is written behind it, ask again. -1: Windows does not say.
int64_t vw_addresses(uint8_t *to, uint64_t room) {
    HMODULE m = LoadLibraryExW(L"iphlpapi.dll", NULL, LOAD_LIBRARY_SEARCH_SYSTEM32); if (!m) return -1;
    ULONG (WINAPI *ask)(ULONG, ULONG, PVOID, PIP_ADAPTER_ADDRESSES, PULONG) = (void *)GetProcAddress(m, "GetAdaptersAddresses");
    IP_ADAPTER_ADDRESSES *all = NULL; ULONG size = 15000, e = ERROR_NOT_SUPPORTED; int64_t n = 0;
    // The list can grow between two questions.
    for (int i = 0; ask && i < 8; i++) {
        free(all); if (!(all = malloc(size))) { e = ERROR_OUTOFMEMORY; break; }
        if ((e = ask(AF_UNSPEC, GAA_FLAG_SKIP_ANYCAST | GAA_FLAG_SKIP_MULTICAST | GAA_FLAG_SKIP_DNS_SERVER, NULL, all, &size)) != ERROR_BUFFER_OVERFLOW) break;
    }
    if (e == ERROR_SUCCESS) for (IP_ADAPTER_ADDRESSES *a = all; a; a = a->Next) {
        char name[255]; int k = a->FriendlyName ? WideCharToMultiByte(CP_UTF8, 0, a->FriendlyName, (int)wcslen(a->FriendlyName), name, sizeof(name), NULL, NULL) : 0;
        for (IP_ADAPTER_UNICAST_ADDRESS *u = a->FirstUnicastAddress; u; u = u->Next) {
            const struct sockaddr *s = u->Address.lpSockaddr; uint8_t b[19] = { 0 }; int four = s->sa_family == AF_INET; if (!four && s->sa_family != AF_INET6) continue;
            if (four) { b[10] = b[11] = 0xff; memcpy(b + 12, &((const struct sockaddr_in *)s)->sin_addr, 4); } else memcpy(b, &((const struct sockaddr_in6 *)s)->sin6_addr, 16);
            int bits = u->OnLinkPrefixLength + (four ? 96 : 0); b[16] = (uint8_t)(bits > 128 ? 0 : bits);
            b[17] = (uint8_t)((a->OperStatus == IfOperStatusUp ? 1 : 0) | (a->IfType == IF_TYPE_SOFTWARE_LOOPBACK ? 2 : 0)); b[18] = (uint8_t)k;
            if ((uint64_t)n + 19 + k <= room) { memcpy(to + n, b, 19); memcpy(to + n + 19, name, k); }
            n += 19 + k;
        }
    }
    free(all); FreeLibrary(m); return e == ERROR_SUCCESS ? n : e == ERROR_NO_DATA ? 0 : -1;
}

// The network of this PC is another: an address came or went, or a way out did. Windows says so on a thread of its own (the two calls of Tailscale's netmon_windows.go), and
// a byte goes through a pair of sockets of this program's alone, for whoever waits for sockets cannot wait for an event. A full one says enough already.
static SOCKET g_say = INVALID_SOCKET, g_hear = INVALID_SOCKET; static HANDLE g_told[2]; static HMODULE g_ip;
static void another(void) { char b = 1; send(g_say, &b, 1, 0); }
static VOID WINAPI address_changed(PVOID c, PMIB_UNICASTIPADDRESS_ROW r, MIB_NOTIFICATION_TYPE t) { (void)c; (void)r; (void)t; another(); }
static VOID WINAPI route_changed(PVOID c, PMIB_IPFORWARD_ROW2 r, MIB_NOTIFICATION_TYPE t) { (void)c; (void)r; (void)t; another(); }
static SOCKET one_end(struct sockaddr_in *at) {
    SOCKET s = WSASocketW(AF_INET, SOCK_DGRAM, IPPROTO_UDP, NULL, 0, WSA_FLAG_OVERLAPPED | WSA_FLAG_NO_HANDLE_INHERIT); int n = sizeof(*at); u_long on = 1;
    *at = (struct sockaddr_in){ .sin_family = AF_INET, .sin_addr.s_addr = htonl(INADDR_LOOPBACK) };
    if (s != INVALID_SOCKET && (bind(s, (struct sockaddr *)at, n) || getsockname(s, (struct sockaddr *)at, &n) || ioctlsocket(s, FIONBIO, &on))) { closesocket(s); s = INVALID_SOCKET; }
    return s;
}
// It ends when nobody waits for it any more: CancelMibChangeNotify2 comes back when no call of Windows' is under way.
void vw_net_end(void) {
    NETIO_STATUS (WINAPI *cancel)(HANDLE) = g_ip ? (void *)GetProcAddress(g_ip, "CancelMibChangeNotify2") : NULL;
    for (int i = 0; i < 2; i++) if (g_told[i] && cancel) { cancel(g_told[i]); g_told[i] = NULL; }
    if (g_say != INVALID_SOCKET) closesocket(g_say); if (g_hear != INVALID_SOCKET) closesocket(g_hear); g_say = g_hear = INVALID_SOCKET;
    if (g_ip) { FreeLibrary(g_ip); g_ip = NULL; WSACleanup(); }
}
// The socket that is readable then, once for the program. -1: Windows does not tell, and the network is looked at every so often.
int32_t vw_net_watch(void) {
    if (g_ip) return -1;
    WSADATA d; if (WSAStartup(MAKEWORD(2, 2), &d)) return -1;
    if (!(g_ip = LoadLibraryExW(L"iphlpapi.dll", NULL, LOAD_LIBRARY_SEARCH_SYSTEM32))) { WSACleanup(); return -1; }
    NETIO_STATUS (WINAPI *addresses)(ADDRESS_FAMILY, PUNICAST_IPADDRESS_CHANGE_CALLBACK, PVOID, BOOLEAN, HANDLE *) = (void *)GetProcAddress(g_ip, "NotifyUnicastIpAddressChange");
    NETIO_STATUS (WINAPI *routes)(ADDRESS_FAMILY, PIPFORWARD_CHANGE_CALLBACK, PVOID, BOOLEAN, HANDLE *) = (void *)GetProcAddress(g_ip, "NotifyRouteChange2");
    struct sockaddr_in say, hear; g_say = one_end(&say); g_hear = one_end(&hear);
    // Each hears the other alone: no other program's byte gets in.
    bool pair = g_say != INVALID_SOCKET && g_hear != INVALID_SOCKET && !connect(g_say, (struct sockaddr *)&hear, sizeof hear) && !connect(g_hear, (struct sockaddr *)&say, sizeof say);
    if (pair && addresses && addresses(AF_UNSPEC, address_changed, NULL, FALSE, &g_told[0])) g_told[0] = NULL;
    if (pair && routes && routes(AF_UNSPEC, route_changed, NULL, FALSE, &g_told[1])) g_told[1] = NULL;
    if (!g_told[0] && !g_told[1]) { vw_net_end(); return -1; }
    return (int32_t)g_hear;
}
// Whether something came; takes it out, and never waits.
int32_t vw_net_came(int32_t from) {
    char b[64]; int any = 0;
    while (from >= 0 && recv((SOCKET)from, b, sizeof b, 0) > 0) any = 1;
    return any;
}
