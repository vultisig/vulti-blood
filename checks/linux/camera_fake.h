// Included ahead of camera_linux.c in the isolated test package only.
#define _GNU_SOURCE
#include <assert.h>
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

static unsigned char picture[2][12] = {{1}, {2,3,4,5,6,7,8,9,10,11}};
static _Thread_local int opened, mapped, queued, running, allocated, node;
static _Thread_local unsigned polls;
static _Thread_local uint64_t route = 1;
static _Thread_local uint32_t side, stride, compressed, raw_size;
static _Thread_local uint32_t rgb_format, rgb_space, rgb_transfer, rgb_range;
static _Thread_local unsigned char frames[2][128 * 1024];

// Only camera.sh links these test controls. A blank frame precedes the QR.
// Release all fixture bytes on inspection and reset the ordered node trace.
uint64_t vulti_camera_fixture(uint64_t width, uint64_t row, const uint8_t *bytes, uint64_t n) {
    assert(!opened && !side && bytes && width && width <= 256);
    // A zero stride supplies one JPEG in a padded mapping.
    if (!row) {
        assert(n && n <= sizeof(frames[0]) - 16);
        side = width;
        compressed = n;
        memcpy(frames[0], bytes, n);
        return 1;
    }
    // The contiguous NV21 fixture has a shorter stride than packed YUYV.
    assert(row >= width && !(width % 2) && n <= sizeof(frames[0]) && row <= n);
    assert(n == (row < width * 2 ? width + width / 2 : width) * row);
    raw_size = n;
    side = width;
    stride = row;
    memset(frames[0], 128, n);
    memcpy(frames[1], bytes, n);
    return 1;
}
uint64_t vulti_camera_rgb(uint64_t bgr) {
    assert(!opened && bgr < 2);
    rgb_format = bgr ? V4L2_PIX_FMT_BGR24 : V4L2_PIX_FMT_RGB24;
    rgb_space = V4L2_COLORSPACE_SRGB;
    return 1;
}
uint64_t vulti_camera_route(void) {
    assert(!opened && !running && !mapped && !allocated && !queued);
    memset(frames, 0, sizeof(frames));
    side = stride = compressed = raw_size = 0;
    rgb_format = rgb_space = rgb_transfer = rgb_range = 0;
    uint64_t result = route;
    route = 1;
    return result;
}
static size_t frame_length(void) { return compressed ? compressed + 16 : raw_size ? raw_size : 12; }
static void *image_at(int index) { return side ? frames[index] : picture[index]; }

static int fake_open(const char *name, int flags) {
    assert(!opened && !mapped && !queued && !running && !allocated);
    assert(flags == (O_RDWR | O_NONBLOCK | O_CLOEXEC | O_NOFOLLOW));
    assert(!strncmp(name, "/dev/video", 10) && strlen(name) == 11);
    node = name[10] - '0';
    polls = 0;
    route = route * 10 + node;
    if (node == 1) { errno = EACCES; return -1; }
    opened = 1;
    return 0; // zero is a valid descriptor
}
static int fake_close(int fd) {
    assert(opened && !fd && !mapped && !running && !allocated && !queued);
    opened = 0;
    return 0;
}
static int fake_ioctl(int fd, unsigned long op, void *arg) {
    assert(!fd && opened);
    switch (op) {
    case VIDIOC_QUERYCAP: {
        struct v4l2_capability *c = arg;
        c->capabilities = V4L2_CAP_DEVICE_CAPS | V4L2_CAP_VIDEO_CAPTURE | V4L2_CAP_STREAMING;
        if (node != 2) c->device_caps = V4L2_CAP_VIDEO_CAPTURE | V4L2_CAP_STREAMING;
        return 0;
    }
    case VIDIOC_S_FMT: {
        struct v4l2_format *f = arg;
        struct v4l2_pix_format *p = &f->fmt.pix;
        assert(f->type == V4L2_BUF_TYPE_VIDEO_CAPTURE);
        p->width = p->height = side ? side : 2;
        p->bytesperline = side ? stride : 6;
        p->colorspace = side ? V4L2_COLORSPACE_JPEG : V4L2_COLORSPACE_REC709;
        if (node == 3 && raw_size) {
            // An invalid packed YUYV row followed by UYVY at the fixture stride.
            if (p->pixelformat == V4L2_PIX_FMT_YUYV) p->bytesperline = 1;
            else if (p->pixelformat != V4L2_PIX_FMT_UYVY) p->pixelformat = V4L2_PIX_FMT_NV12M;
        } else if (node == 3) {
            if (p->pixelformat != V4L2_PIX_FMT_UYVY) p->pixelformat = V4L2_PIX_FMT_MJPEG;
            p->quantization = V4L2_QUANTIZATION_FULL_RANGE;
        }
        if (node == 4) p->pixelformat = V4L2_PIX_FMT_NV12M;
        if (node == 0 && raw_size && stride < side * 2) p->pixelformat = V4L2_PIX_FMT_NV21;
        if (compressed) p->pixelformat = V4L2_PIX_FMT_MJPEG;
        if (node == 0 && rgb_format) {
            p->pixelformat = rgb_format;
            p->colorspace = rgb_space;
            p->xfer_func = rgb_transfer;
            p->quantization = rgb_range;
        }
        return 0;
    }
    case VIDIOC_REQBUFS: {
        struct v4l2_requestbuffers *r = arg;
        assert(!mapped && !running && r->memory == V4L2_MEMORY_MMAP);
        if (r->count) {
            assert(!allocated && r->count == 4);
            allocated = r->count = 2;
        } else { assert(allocated); allocated = queued = 0; }
        return 0;
    }
    case VIDIOC_QUERYBUF: {
        struct v4l2_buffer *b = arg;
        assert(allocated && b->index < 2);
        b->length = frame_length();
        b->m.offset = 4096 * b->index;
        return 0;
    }
    case VIDIOC_QBUF: {
        struct v4l2_buffer *b = arg;
        assert(b->index < 2 && (mapped & (1 << b->index)) && !(queued & (1 << b->index)));
        queued |= 1 << b->index;
        return 0;
    }
    case VIDIOC_STREAMON: assert(!running && queued == 3); running = 1; return 0;
    case VIDIOC_DQBUF: {
        struct v4l2_buffer *b = arg;
        assert(running && queued == 3);
        if (node == 7) { errno = EAGAIN; return -1; }
        b->index = node == 8 ? 999 : 1;
        b->bytesused = node == 9 ? 13 : 10;
        if (side && node == 0) {
            b->index = polls - 1;
            b->bytesused = compressed ? compressed : frame_length();
        }
        queued &= ~(1 << (b->index & 1));
        return 0;
    }
    case VIDIOC_STREAMOFF: assert(running && (node != 0 || queued == 3)); running = queued = 0; return 0;
    default: assert(0); return -1;
    }
}
static int fake_poll(struct pollfd *fd, nfds_t n, int ms) {
    assert(running && !fd->fd && n == 1 && ms == 50 && fd->events == POLLIN);
    // Do not let a regression turn a failed scan or endless retry into a hung test.
    if (++polls > (node == 0 ? 2u : 40u)) { fd->revents = POLLHUP; return 1; }
    if (node == 6) { errno = EINTR; return -1; }
    fd->revents = POLLIN;
    return 1;
}
static void *fake_mmap(void *addr, size_t n, int prot, int flags, int fd, off_t off) {
    assert(!addr && n == frame_length() && prot == (PROT_READ | PROT_WRITE) && flags == MAP_SHARED && !fd);
    assert(off == 0 || off == 4096);
    if (node == 5 && off) return MAP_FAILED;
    mapped |= 1 << (off / 4096);
    return image_at(off / 4096);
}
static int fake_munmap(void *addr, size_t n) {
    assert(!running && n == frame_length() && mapped && addr == image_at(mapped == 3));
    mapped = mapped == 3 ? 1 : 0;
    return 0;
}
#define open fake_open
#define close fake_close
#define ioctl fake_ioctl
#define poll fake_poll
#define mmap fake_mmap
#define munmap fake_munmap
