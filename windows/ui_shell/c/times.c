#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <stdint.h>

// One time for a file or a folder: made, read and changed, `ns` since 1970. A save is a new file here, so that the time it was made would say when that
// was. Also while another program has it open. The change time of NTFS's own record is left to NTFS. 1: done.
int32_t vw_one_time(const uint8_t *path, uint64_t n, int64_t ns) {
    wchar_t w[1024]; int k = n && n < 3000 ? MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, (const char *)path, (int)n, w, 1023) : 0; if (k <= 0) return 0; w[k] = 0;
    HANDLE h = CreateFileW(w, FILE_WRITE_ATTRIBUTES, FILE_SHARE_READ | FILE_SHARE_WRITE | FILE_SHARE_DELETE, NULL, OPEN_EXISTING, FILE_FLAG_BACKUP_SEMANTICS, NULL);
    if (h == INVALID_HANDLE_VALUE) return 0;
    LARGE_INTEGER at = { .QuadPart = ns / 100 + 116444736000000000 }; FILE_BASIC_INFO i = { .CreationTime = at, .LastAccessTime = at, .LastWriteTime = at };
    BOOL ok = SetFileInformationByHandle(h, FileBasicInfo, &i, sizeof(i)); CloseHandle(h); return ok ? 1 : 0;
}
