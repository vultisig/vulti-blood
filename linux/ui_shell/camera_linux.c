// V4L2 ABI boundary. A session stays on one dedicated thread from open to close.
// File descriptors and kernel mappings never cross the Blood boundary.
#define _GNU_SOURCE
#include <errno.h>
#include <fcntl.h>
#include <poll.h>
#include <stdint.h>
#include <string.h>
#include <sys/ioctl.h>
#include <sys/mman.h>
#include <time.h>
#include <unistd.h>
#include <linux/videodev2.h>

enum { SLOTS = 4, CAPTURE = V4L2_BUF_TYPE_VIDEO_CAPTURE };
struct slot { void *addr; uint32_t length, offset, readable; };
static _Thread_local int device = -1;
static _Thread_local struct slot slots[SLOTS];

// Only numbered video nodes. 0 means unavailable and 2 means permission denied.
uint64_t vulti_camera_open(uint64_t index) {
    if (device != -1 || index > 9) return 0;
    char path[] = "/dev/video0";
    path[sizeof(path) - 2] = '0' + index;
    int fd = open(path, O_RDWR | O_NONBLOCK | O_CLOEXEC | O_NOFOLLOW);
    if (fd < 0) return errno == EACCES || errno == EPERM ? 2 : 0;
    struct v4l2_capability cap = {0};
    if (ioctl(fd, VIDIOC_QUERYCAP, &cap) == 0) {
        uint32_t flags = cap.capabilities & V4L2_CAP_DEVICE_CAPS ? cap.device_caps : cap.capabilities;
        if ((flags & V4L2_CAP_VIDEO_CAPTURE) && (flags & V4L2_CAP_STREAMING)) {
            device = fd;
            return 1;
        }
    }
    close(fd);
    return 0;
}

uint64_t vulti_camera_format(uint64_t requested, uint64_t *out, uint64_t n) {
    static const uint32_t formats[] = {
        V4L2_PIX_FMT_YUYV, V4L2_PIX_FMT_UYVY, V4L2_PIX_FMT_YVYU, V4L2_PIX_FMT_VYUY,
        V4L2_PIX_FMT_MJPEG, V4L2_PIX_FMT_NV12, V4L2_PIX_FMT_NV21,
        V4L2_PIX_FMT_RGB24, V4L2_PIX_FMT_BGR24
    };
    const unsigned count = sizeof(formats) / sizeof(formats[0]);
    if (device < 0 || !out || n != 5 || requested >= count) return 0;
    struct v4l2_format f = {.type = CAPTURE};
    struct v4l2_pix_format *p = &f.fmt.pix;
    p->width = 1280;
    p->height = 720;
    p->pixelformat = formats[requested];
    p->field = V4L2_FIELD_NONE;
    if (ioctl(device, VIDIOC_S_FMT, &f) || p->field != V4L2_FIELD_NONE) return 0;
    // Prefer a packed format. A driver can return MJPEG even when asked
    // for YUYV, but still offer another uncompressed byte order.
    if (requested == 4 && p->pixelformat == V4L2_PIX_FMT_MJPEG) {
        out[0] = p->width;
        out[1] = p->height;
        out[2] = 0;
        out[3] = 1;
        out[4] = 4;
        return 601;  // JPEG carries its own colour information.
    }
    // The driver may choose a different byte order from the requested one.
    unsigned order = 0;
    while (order < count && p->pixelformat != formats[order]) ++order;
    // Try contiguous 4:2:0 after JPEG, then packed sRGB last.
    if (order == count || order == 4 || (order >= 5 && requested < 5) || (order >= 7 && requested < 7)) return 0;
    out[4] = order;
    if (order >= 7) {
        // RGB defaults to full range, and sRGB defaults to its own transfer curve.
        if (p->colorspace != V4L2_COLORSPACE_SRGB ||
            (p->xfer_func && p->xfer_func != V4L2_XFER_FUNC_SRGB) ||
            (p->quantization && p->quantization != V4L2_QUANTIZATION_FULL_RANGE)) return 0;
        out[0] = p->width;
        out[1] = p->height;
        out[2] = p->bytesperline;
        out[3] = 1;
        return 1;  // Full-range sRGB. There is no YCbCr matrix.
    }
    uint32_t space = p->colorspace;
    if (space == V4L2_COLORSPACE_DEFAULT)
        space = V4L2_MAP_COLORSPACE_DEFAULT(p->width <= 720 && p->height <= 576, p->height <= 1080);
    uint32_t matrix = p->ycbcr_enc ? p->ycbcr_enc : V4L2_MAP_YCBCR_ENC_DEFAULT(space);
    uint32_t range = p->quantization ? p->quantization : V4L2_MAP_QUANTIZATION_DEFAULT(0, space, matrix);
    if (range != V4L2_QUANTIZATION_LIM_RANGE && range != V4L2_QUANTIZATION_FULL_RANGE) return 0;
    out[0] = p->width;
    out[1] = p->height;
    out[2] = p->bytesperline;
    out[3] = range == V4L2_QUANTIZATION_FULL_RANGE;
    return matrix == V4L2_YCBCR_ENC_601 ? 601 : matrix == V4L2_YCBCR_ENC_709 ? 709 : 0;
}

uint64_t vulti_camera_buffers(uint64_t count) {
    struct v4l2_requestbuffers r = {.count = count, .type = CAPTURE, .memory = V4L2_MEMORY_MMAP};
    if (device < 0 || count > SLOTS || ioctl(device, VIDIOC_REQBUFS, &r)) return 0;
    return count ? r.count : 1;
}

uint64_t vulti_camera_length(uint64_t i) {
    struct v4l2_buffer b = {.index = i, .type = CAPTURE, .memory = V4L2_MEMORY_MMAP};
    if (i >= SLOTS || device < 0 || slots[i].addr || ioctl(device, VIDIOC_QUERYBUF, &b)) return 0;
    slots[i] = (struct slot){.length = b.length, .offset = b.m.offset};
    return b.length;
}

uint64_t vulti_camera_map(uint64_t i, uint64_t len) {
    if (i >= SLOTS || device < 0 || slots[i].addr || !len || len != slots[i].length) return 0;
    void *p = mmap(NULL, len, PROT_READ | PROT_WRITE, MAP_SHARED, device, slots[i].offset);
    if (p == MAP_FAILED) return 0;
    if (!p) { munmap(p, len); return 0; }
    slots[i].addr = p;
    return 1;
}

uint64_t vulti_camera_queue(uint64_t i) {
    if (i >= SLOTS || device < 0 || !slots[i].addr) return 0;
    slots[i].readable = 0;
    struct v4l2_buffer b = {.index = i, .type = CAPTURE, .memory = V4L2_MEMORY_MMAP};
    return ioctl(device, VIDIOC_QBUF, &b) == 0;
}

uint64_t vulti_camera_stream(uint64_t start) {
    enum v4l2_buf_type type = V4L2_BUF_TYPE_VIDEO_CAPTURE;
    return device >= 0 && ioctl(device, start ? VIDIOC_STREAMON : VIDIOC_STREAMOFF, &type) == 0;
}

// Interruptions count as misses. Never restart the wait or block on dequeue.
uint64_t vulti_camera_next(uint64_t ms, uint64_t *out, uint64_t n) {
    if (device < 0 || ms > 50 || !out || n != 3) return 0;
    struct pollfd fd = {.fd = device, .events = POLLIN};
    int ready = poll(&fd, 1, (int)ms);
    if (!ready || (ready < 0 && errno == EINTR)) return 2;
    if (ready < 0 || !(fd.revents & POLLIN) || (fd.revents & (POLLHUP | POLLERR | POLLNVAL))) return 0;
    struct v4l2_buffer b = {.type = CAPTURE, .memory = V4L2_MEMORY_MMAP};
    if (ioctl(device, VIDIOC_DQBUF, &b)) return errno == EAGAIN || errno == EINTR ? 2 : 0;
    if (b.index >= SLOTS || !slots[b.index].addr || b.bytesused > slots[b.index].length) return 0;
    out[0] = b.index;
    out[1] = b.bytesused;
    out[2] = (b.flags & V4L2_BUF_FLAG_ERROR) != 0;
    slots[b.index].readable = out[2] ? 0 : b.bytesused;
    return 1;
}

uint64_t vulti_camera_copy(uint64_t i, uint8_t *out, uint64_t n) {
    if (i >= SLOTS || !out || !n || n > slots[i].readable) return 0;
    memcpy(out, slots[i].addr, n);
    return 1;
}

uint64_t vulti_camera_unmap(uint64_t i) {
    if (i >= SLOTS || !slots[i].addr) return 0;
    int status = munmap(slots[i].addr, slots[i].length);
    slots[i] = (struct slot){0};
    return status == 0;
}

uint64_t vulti_camera_close(void) {
    if (device < 0) return 0;
    int status = close(device);
    device = -1;
    memset(slots, 0, sizeof(slots));
    return status == 0;
}
