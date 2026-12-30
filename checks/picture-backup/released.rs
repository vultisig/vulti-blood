//! What a released core makes of a backup that the Blood library wrote with the picture's boxes in it (run.py,
//! its second argument): it opens the old way, with the code and the picture. `released.sh` runs it.
use std::fs;
use vulti_ffi::*;
fn main() {
    let dir = std::env::args().nth(1).unwrap();
    let pic = HiddenPicture::from_bytes(fs::read(format!("{dir}/picture")).unwrap()).unwrap();
    let (w, h) = (512u32, 384u32);
    let m = pic.hide(vulti_core::emergency::gallery_picture(2, w as usize, h as usize), w, h).unwrap();
    let key = EmergencyKey::from_picture(m.rgba, m.width, m.height).unwrap();
    let code = EmergencyKey::open(fs::read_to_string(format!("{dir}/code")).unwrap(), "correct horse battery".into()).unwrap();
    let mut bad = false;
    for name in ["plain", "public-field", "decoy"] {
        let f = fs::read(format!("{dir}/{name}.vultibackup")).unwrap();
        let n = backup_header_length(f[..16].to_vec()).unwrap() as usize;
        let said = restore_unlock(f[..16 + n].to_vec(), &code, &key).and_then(|r| r.unlocked.open_backup(&r.vault, f[..16 + n].to_vec()));
        println!("  {name}: {}", match &said { Ok(_) => "opens with the code and the picture".into(), Err(e) => { bad = true; format!("REFUSED: {e:?}") } });
    }
    std::process::exit(bad as i32);
}
