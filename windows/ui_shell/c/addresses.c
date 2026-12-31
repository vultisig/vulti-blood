#include <winsock2.h>
#include <ws2ipdef.h>
#include <iphlpapi.h>
#include <windows.h>
#include <stdint.h>
#include <stdlib.h>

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
