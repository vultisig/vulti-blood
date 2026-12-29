#include "camera_fake.h"
#include "camera_linux.c"
int main(void) {
    uint64_t info[4] = {0};
    unsigned char frame[12] = {0};
    assert(!vulti_camera_open(10));
    assert(vulti_camera_open(0));
    assert(!vulti_camera_open(1));
    assert(!vulti_camera_format(info, 2));
    assert(!vulti_camera_format(info, 3));
    assert(vulti_camera_format(info, 4) == 709 && !info[3]);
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
    assert(vulti_camera_format(info, 4) == 709 && info[3] == 1);
    assert(vulti_camera_close());
    assert(vulti_camera_open(0));
    side = 2;
    assert(vulti_camera_format(info, 4) == 601 && info[3] == 1);
    assert(vulti_camera_close());
    return 0;
}
