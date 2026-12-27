/* What the library leaves of emergency keys in memory (residue_look.h).
 *
 *   residue_emergency <file of residue_inputs.py emergency> */
#include "residue_look.h"

int main(int argc, char **argv) {
    static uint8_t text[1024], spare[256]; int32_t tn; const uint8_t *name = (const uint8_t *)"main"; In s, p;
    begin(argc, argv);
    s = in("four"); p = in("passphrase"); in("key"); (void)s; (void)p;
    if (!look("control: the inputs are there")) return 1;
    done();
    s = in("four"); uint64_t four = made(vb_mac_key_share_from_bytes(A(s), out, ROOM));
    s = in("one"); uint64_t one = made(vb_mac_key_share_from_bytes(A(s), out, ROOM));
    look("share 4 alive");
    s = in("key"); uint64_t pic = made(vb_mac_hidden_picture_from_bytes(A(s), out, ROOM));
    look("and a HiddenPicture");
    good(vb_mac_hidden_picture_seal(pic, four, out, ROOM)); memcpy(spare, out + 5, 145); done();
    look("hiddenPictureSeal");
    refused(vb_mac_hidden_picture_seal(pic, one, out, ROOM));
    look("the same, refused (id 1)");
    if (vb_mac_hidden_picture_bytes(pic, out, ROOM) != 20) return 1;
    done(); look("hiddenPictureBytes");

    p = in("passphrase"); good(tn = vb_mac_seal_emergency_key(four, A(p), name, 4, out, ROOM)); also("key's,text", out + tn); done(); if (look("sealEmergencyKey") > 12) return 1;
    p = in("passphrase"); good(tn = vb_mac_seal_emergency_code(four, spare, 145, A(p), name, 4, out, ROOM)); tn -= 5; memcpy(text, out + 5, tn); done(); look("sealEmergencyCode");
    p = in("passphrase"); good(vb_mac_decoy_emergency_code(3, A(p), name, 4, out, ROOM)); done(); look("decoyEmergencyCode");
    p = in("passphrase"); refused(vb_mac_seal_emergency_key(one, A(p), name, 4, out, ROOM)); look("sealEmergencyKey refused (id 1)");
    p = in("passphrase"); s = in("passphrase"); refused(vb_mac_seal_emergency_key(four, A(p), A(s), out, ROOM)); look("refused: it is the vault's name");
    p = in("passphrase"); refused(vb_mac_seal_emergency_key(four, A(p), (const uint8_t *)"\xff", 1, out, ROOM)); look("refused: the name is no text");
    p = in("passphrase"); refused(vb_mac_seal_emergency_key(0, A(p), name, 4, out, ROOM)); look("refused: no such share");

    p = in("passphrase"); uint64_t key = made(vb_mac_emergency_key_open(text, tn, A(p), out, ROOM)); look("an EmergencyKey opened");
    uint64_t again = made(vb_mac_emergency_key_share_for(key, one, out, ROOM)); look("shareFor: one share more"); end(again); done(); look("that one ended");
    text[tn - 1] ^= 1; p = in("passphrase"); refused(vb_mac_emergency_key_open(text, tn, A(p), out, ROOM)); look("open refused");
    if (vb_mac_emergency_key_is_key_of(key, pic, out, ROOM) != 1) return 1;
    end(key); look("the EmergencyKey ended");
    draws = 5; uint64_t fresh = made(vb_mac_hidden_picture_new(out, ROOM)); look("a new HiddenPicture"); end(fresh); done(); look("it ended");

    /* Hidden in a gallery picture and found again. The picture itself is not searched for: whoever has it has the key. */
    enum { SIDE = 1024, HELD = 2048 * 2048 * 4 + 13 };
    uint8_t *from = malloc(SIDE * SIDE * 4), *held = malloc(HELD);
    if (vb_mac_emergency_gallery_picture(2, SIDE, SIDE, from, SIDE * SIDE * 4) != SIDE * SIDE * 4) return 1;
    if (vb_mac_hidden_picture_hide(pic, from, SIDE * SIDE * 4, SIDE, SIDE, held, HELD) != HELD || held[0]) return 1;
    look("hiddenPictureHide");
    refused(vb_mac_hidden_picture_hide(pic, from, 200 * 16 * 4, 200, 16, out, ROOM)); look("the same, refused (its shape)");
    key = made(vb_mac_emergency_key_from_picture(held + 5, HELD - 13, 2048, 2048, out, ROOM)); look("fromPicture: one key more");
    if (vb_mac_emergency_key_is_key_of(key, pic, out, ROOM) != 1 || out[0] != 1) return 1;
    end(key); done(); look("that one ended");
    refused(vb_mac_emergency_key_from_picture(from, SIDE * SIDE * 4, SIDE, SIDE, out, ROOM)); look("fromPicture refused (no key)");
    end(pic); end(four); end(one); done();
    look("all ended");
    return 0;
}
