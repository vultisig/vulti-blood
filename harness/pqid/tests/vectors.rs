//! The known answers of blood/pqid/pqid_tests.blood, asserted here against
//! the Rust pq_identity (and the Blood library): the digests in the Blood
//! test are the Rust module's, not typed from memory.

use vq_pqid::{blood, digest, rust, OK, PUBLIC_LEN, RETIRE_CONTEXT, SIG_LEN};

/// tag, retire context?, message length, randomness byte, row, SHA3-256 of
/// the public key, of the signature.
const ROWS: [(u8, bool, usize, u8, usize, &str, &str); 3] = [
    (0, false, 0, 0, 0,
        "1800725067e388d837d911fe4f66101cc1961b1bb755030dc574272cfb00013f",
        "f8cb2324d58966cbcfb20cba7cc26a9020dd0973caa8aab8f49c24157c6529f6"),
    (0, false, 97, 0x55, 1,
        "1800725067e388d837d911fe4f66101cc1961b1bb755030dc574272cfb00013f",
        "e269d6105df15cef0b97c153a83912e2b34a8a257de4851bbc7a63503656fee4"),
    (1, true, 64, 0xa7, 2,
        "16d248ccc3ca9f97663c2e51e91c5f9419014b1345c07a074a0e27c3eba50636",
        "b4a77a41db08e57a272baaca0a20b4621c0a97ca5ff02299f5c8ff213690b2d9"),
];

#[test]
fn known_answers_are_the_rust_modules() {
    for (tag, retire, ml, rb, row, pk_d, sig_d) in ROWS {
        let seed: [u8; 32] =
            std::array::from_fn(|i| if tag == 0 { i as u8 } else { (tag as usize + 7 * i) as u8 });
        let msg: Vec<u8> = (0..ml).map(|i| (i * 3 + row) as u8).collect();
        let rnd = [rb; 32];
        let (mut rp, mut bp) = (vec![0u8; PUBLIC_LEN], vec![0u8; PUBLIC_LEN]);
        assert_eq!(rust::public(&seed, &mut rp), OK);
        assert_eq!(blood::public(&seed, &mut bp), OK);
        assert_eq!(digest(&rp), pk_d, "row {row}: Rust public key");
        assert_eq!(digest(&bp), pk_d, "row {row}: Blood public key");
        let (mut rs, mut bs) = (vec![0u8; SIG_LEN], vec![0u8; SIG_LEN]);
        let mut left = rnd;
        if retire {
            assert_eq!(rust::sign_in(&seed, RETIRE_CONTEXT, &msg, &rnd, &mut rs), OK);
            assert_eq!(blood::sign_in(&seed, RETIRE_CONTEXT, &msg, &mut left, &mut bs), OK);
            assert_eq!(rust::verify_in(&bp, RETIRE_CONTEXT, &msg, &bs), OK);
            assert_eq!(blood::verify_in(&rp, RETIRE_CONTEXT, &msg, &rs), OK);
        } else {
            assert_eq!(rust::sign(&seed, &msg, &rnd, &mut rs), OK);
            assert_eq!(blood::sign(&seed, &msg, &mut left, &mut bs), OK);
            assert_eq!(rust::verify(&bp, &msg, &bs), OK);
            assert_eq!(blood::verify(&rp, &msg, &rs), OK);
        }
        assert_eq!(digest(&rs), sig_d, "row {row}: Rust signature");
        assert_eq!(digest(&bs), sig_d, "row {row}: Blood signature");
    }
}
