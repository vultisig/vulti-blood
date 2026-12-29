#include "camera_fake.h"
#include "camera_linux.c"
int main(void) {
    uint64_t info[5] = {0};
    unsigned char frame[12] = {0};
    assert(!vulti_camera_open(10));
    assert(vulti_camera_open(0));
    assert(!vulti_camera_open(1));
    assert(!vulti_camera_format(9, info, 5));
    assert(!vulti_camera_format(0, info, 4));
    assert(vulti_camera_format(0, info, 5) == 709 && !info[3]);
    assert(vulti_camera_buffers(4) == 2);
    for (int i = 0; i < 2; i++) {
        assert(vulti_camera_length(i) == 12);
        assert(!vulti_camera_map(i, 11));
        assert(vulti_camera_map(i, 12));
        assert(!vulti_camera_map(i, 12));
        assert(vulti_camera_queue(i));
    }
    assert(vulti_camera_stream(1));
    assert(!vulti_camera_next(51,info,3));
    assert(!vulti_camera_next(50,info,2));
    assert(vulti_camera_next(50,info,3)==1 && info[0]==1 && info[1]==10 && !info[2]);
    assert(!vulti_camera_copy(1,frame,11));
    assert(!vulti_camera_copy(4,frame,10));
    assert(vulti_camera_copy(1,frame,10));
    assert(vulti_camera_queue(1));
    assert(!vulti_camera_copy(1,frame,10));
    assert(vulti_camera_stream(0));
    assert(vulti_camera_unmap(1));
    assert(!vulti_camera_unmap(1));
    assert(vulti_camera_unmap(0));
    assert(vulti_camera_buffers(0));
    assert(vulti_camera_close());
    assert(!vulti_camera_close());
    assert(vulti_camera_open(3));
    assert(!vulti_camera_format(0, info, 5));
    assert(vulti_camera_format(1, info, 5) == 709 && info[3] == 1 && info[4] == 1);
    assert(vulti_camera_close());
    assert(vulti_camera_open(0));
    for (unsigned order = 0; order < 7; ++order)
        assert(vulti_camera_format(order, info, 5) == (order == 4 ? 601 : 709) && info[4] == order);
    side = 2;
    assert(vulti_camera_format(0, info, 5) == 601 && info[3] == 1);
    assert(vulti_camera_close());
    vulti_camera_route();
    assert(vulti_camera_fixture(2, 2, frame, 6));
    assert(vulti_camera_open(0));
    for (unsigned order = 0; order < 5; ++order)
        assert(!vulti_camera_format(order, info, 5));
    assert(vulti_camera_format(5, info, 5) == 601 && info[2] == 2 && info[4] == 6);
    assert(vulti_camera_close());
    assert(vulti_camera_route() == 10);
    assert(vulti_camera_fixture(2, 0, frame, 6));
    assert(vulti_camera_open(0));
    assert(!vulti_camera_format(0, info, 5));
    assert(vulti_camera_format(4, info, 5) == 601 && !info[2] && info[4] == 4);
    assert(vulti_camera_close());
    assert(vulti_camera_route() == 10);
    for (unsigned bgr = 0; bgr < 2; ++bgr) {
        assert(vulti_camera_rgb(bgr));
        assert(vulti_camera_open(0));
        for (unsigned order = 0; order < 7; ++order) assert(!vulti_camera_format(order, info, 5));
        assert(vulti_camera_format(7, info, 5) == 1 && info[3] == 1 && info[4] == 7 + bgr);
        rgb_transfer = V4L2_XFER_FUNC_SRGB;
        rgb_range = V4L2_QUANTIZATION_FULL_RANGE;
        assert(vulti_camera_format(8, info, 5) == 1 && info[4] == 7 + bgr);
        rgb_range = V4L2_QUANTIZATION_LIM_RANGE;
        assert(!vulti_camera_format(7, info, 5));
        rgb_range = 0;
        rgb_transfer = V4L2_XFER_FUNC_709;
        assert(!vulti_camera_format(7, info, 5));
        rgb_transfer = 0;
        rgb_space = V4L2_COLORSPACE_BT2020;
        assert(!vulti_camera_format(7, info, 5));
        assert(vulti_camera_close());
        assert(vulti_camera_route() == 10);
    }
    return 0;
}
