p='SCRATCH/mac3/e85/vb/blood/ui_app/walk.blood'
t=open(p).read()
new='''        "newfolder" => { w.send(.Items { msg: .Ask { sheet: .NewFolder { inside: part(a, 1) } } }); w.settle(); (true, "") }
        "files" => { w.send(.Items { msg: .Dropped { paths: [part(a, 1)] } }); w.settle(); (true, "") }
        // The made-up logins of the Swift reference pictures (reports/handoff/mac/ui/reference/tools/Probe-e12.swift, seedReference).
        "seed" => {
            let all: Vec<vault.entry.Entry> = []
            let day: u64 = 86400
            for r in SEED {
                let at = w.s.now - r.5 * day
                let b = try { app.call.answer(2048, |mut out| mac.imports.vb_mac_new_login(r.0, r.1, r.2, r.4, 1, [0], "", at, mut out))? } catch { e => return (false, e.why) }
                let i = mac.wire.In.new(b)
                let .Some(e) = i.entry() else { return (false, "no entry") }
                e.label = r.3.clone()
                if r.0 == "larktravel.example" { e.totp = .Some(vault.entry.Totp { secret: "JBSWY3DPEHPK3PXP", issuer: "larktravel.example", account: "ada@example.com", digits: 6, period: 30, algorithm: .Sha1, piece: 0, alone: false, fixed: false }) }
                if r.0 == "work.harbour.example" { e.second_factor = .Some(vault.entry.SecondFactor { method: "sms", detail: "+1 555 0100" }) }
                if r.0 == "fernmail.example" { e.alt_hosts = ["webfernmail.example"] }
                if r.0 == "hazelclosed.example" { e.retired_at = w.s.now - 40 * day }
                if r.0 == "ivykeys.example" {
                    let sevens: Vec<u8> = []
                    for _ in 0..32u64 { sevens.push(7) }
                    e.passkey = .Some(vault.entry.Passkey { rp_id: "ivykeys.example", credential_id: sevens[0..16].to_vec(), user_handle: sevens[0..16].to_vec(), user_name: "ada@example.com", user_display_name: "Ada Example", private_key: sevens, created_at: at })
                }
                all.push(e)
            }
            let done = try { w.s.open.save_all(all, w.s.now)?; "" } catch { e => "refused: ${e.why}" }
            w.s.fill()
            w.settle()
            (done.is_empty(), if done.is_empty() { "${all.len()} logins" } else { done })
        }
'''
mark='        "rows" => (true, w.rows())\n'
assert t.count(mark)==1
t=t.replace(mark,new+mark)
rows=[("fernmail.example","ada@example.com","Test-violet!harbour88 lamp","Personal","Made-up login for pictures.\\nSecond line of the note.",20),
("oakshop.example","ada@example.com","Test-reused!river 21 stone","Shopping","",20),("pineforum.example","ada","Test-reused!river 21 stone","","",20),
("willownews.example","ada.reader","Test-reused!river 21 stone","","",500),("cedarclub.example","ada","letmein1","","",20),("briargames.example","ada_plays","password","Personal","",20),
("aldergrove-bank.example","ada.example","Test-copper!meadow 47 kite","Banking","",420),("larktravel.example","ada@example.com","Test-amber!willow 63 gate","","",20),
("work.harbour.example","ada.l","Test-granite!sparrow 9 oar","Work","",20),("cloud.harbour.example","ada.l","Test-marble!thunder 5 fern","Work","",20),
("mossvideo.example","ada","Test-linen!orchard 77 bell","","",20),("reedmusic.example","ada","Test-cedar!lantern 31 moss","","",20),
("hazelclosed.example","ada","Test-hollow!pebble 12 tarn","","",20),("ivykeys.example","ada@example.com","","","",0)]
s='const SEED: [(str, str, str, str, str, u64); 14] = [\n'+''.join('    (%s, %d)\n'%(', '.join('"%s"'%x for x in r[:5]),r[5]) for r in rows)+']\n\n'
t=t.replace('const BENCH: [str; 26]',s+'const BENCH: [str; 26]',1)
open(p,'w').write(t)
