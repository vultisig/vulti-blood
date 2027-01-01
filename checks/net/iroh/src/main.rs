//! vn-iroh plain: does the real iroh 1.7.0 talk to a peer that has none of
//! its QUIC extensions (multipath, NAT traversal), offers X25519 alone, and
//! sends no session tickets? Both directions, over 127.0.0.1, no relay.
//! The peer is noq with those switched off and iroh's TLS rules rebuilt from
//! iroh/src/tls: raw Ed25519 keys on both sides, no server name.
use std::net::{Ipv4Addr, SocketAddr};
use std::sync::Arc;

use iroh::endpoint::presets;
use iroh::{Endpoint, EndpointAddr, RelayMode, SecretKey};
use rustls::client::danger::{HandshakeSignatureValid, ServerCertVerified, ServerCertVerifier};
use rustls::crypto::{verify_tls13_signature_with_raw_key, CryptoProvider, WebPkiSupportedAlgorithms};
use rustls::pki_types::{alg_id, CertificateDer, PrivatePkcs8KeyDer, ServerName, SubjectPublicKeyInfoDer, UnixTime};
use rustls::server::danger::{ClientCertVerified, ClientCertVerifier};
use rustls::{DigitallySignedStruct, DistinguishedName, Error, SignatureScheme};

const ALPN: &[u8] = b"vulti/qr/1";
type Any<T> = Result<T, Box<dyn std::error::Error + Send + Sync>>;

fn provider() -> Arc<CryptoProvider> {
    let mut p = rustls::crypto::ring::default_provider();
    p.kx_groups.retain(|g| g.name() == rustls::NamedGroup::X25519);
    Arc::new(p)
}

/// Takes the peer with this key (`None`: any), as raw public key.
#[derive(Debug)]
struct Only(Option<Vec<u8>>, WebPkiSupportedAlgorithms);
impl Only {
    fn new(id: Option<iroh::PublicKey>) -> Arc<Only> {
        Arc::new(Only(id.map(|k| spki(&k)), rustls::crypto::ring::default_provider().signature_verification_algorithms))
    }
    fn signed(&self, m: &[u8], c: &CertificateDer<'_>, d: &DigitallySignedStruct) -> Result<HandshakeSignatureValid, Error> {
        verify_tls13_signature_with_raw_key(m, &SubjectPublicKeyInfoDer::from(c.as_ref()), d, &self.1)
    }
}
impl ServerCertVerifier for Only {
    fn verify_server_cert(&self, c: &CertificateDer<'_>, _: &[CertificateDer<'_>], _: &ServerName<'_>, _: &[u8], _: UnixTime) -> Result<ServerCertVerified, Error> {
        if self.0.as_deref() == Some(c.as_ref()) { Ok(ServerCertVerified::assertion()) } else { Err(Error::General("another key".into())) }
    }
    fn verify_tls12_signature(&self, _: &[u8], _: &CertificateDer<'_>, _: &DigitallySignedStruct) -> Result<HandshakeSignatureValid, Error> { Err(Error::General("1.2".into())) }
    fn verify_tls13_signature(&self, m: &[u8], c: &CertificateDer<'_>, d: &DigitallySignedStruct) -> Result<HandshakeSignatureValid, Error> { self.signed(m, c, d) }
    fn supported_verify_schemes(&self) -> Vec<SignatureScheme> { vec![SignatureScheme::ED25519] }
    fn requires_raw_public_keys(&self) -> bool { true }
}
impl ClientCertVerifier for Only {
    fn root_hint_subjects(&self) -> &[DistinguishedName] { &[] }
    fn verify_client_cert(&self, _: &CertificateDer<'_>, _: &[CertificateDer<'_>], _: UnixTime) -> Result<ClientCertVerified, Error> { Ok(ClientCertVerified::assertion()) }
    fn verify_tls12_signature(&self, _: &[u8], _: &CertificateDer<'_>, _: &DigitallySignedStruct) -> Result<HandshakeSignatureValid, Error> { Err(Error::General("1.2".into())) }
    fn verify_tls13_signature(&self, m: &[u8], c: &CertificateDer<'_>, d: &DigitallySignedStruct) -> Result<HandshakeSignatureValid, Error> { self.signed(m, c, d) }
    fn supported_verify_schemes(&self) -> Vec<SignatureScheme> { vec![SignatureScheme::ED25519] }
    fn requires_raw_public_keys(&self) -> bool { true }
}

fn spki(k: &iroh::PublicKey) -> Vec<u8> { rustls::sign::public_key_to_spki(&alg_id::ED25519, k.as_bytes()).to_vec() }

fn certified(k: &SecretKey) -> Arc<rustls::sign::CertifiedKey> {
    // PKCS#8 of an Ed25519 seed (RFC 8410).
    let mut der = vec![0x30, 0x2e, 2, 1, 0, 0x30, 5, 6, 3, 0x2b, 0x65, 0x70, 4, 0x22, 4, 0x20];
    der.extend_from_slice(&k.to_bytes());
    let key = rustls::crypto::ring::sign::any_eddsa_type(&PrivatePkcs8KeyDer::from(der)).unwrap();
    Arc::new(rustls::sign::CertifiedKey::new(vec![CertificateDer::from(spki(&k.public()))], key))
}

/// What a plain peer has: RFC 9000's own parameters.
fn transport() -> Arc<noq::TransportConfig> { Arc::new(noq::TransportConfig::default()) }

fn plain_client(k: &SecretKey, to: iroh::PublicKey) -> Any<noq::ClientConfig> {
    let mut c = rustls::ClientConfig::builder_with_provider(provider()).with_protocol_versions(&[&rustls::version::TLS13])?
        .dangerous().with_custom_certificate_verifier(Only::new(Some(to)))
        .with_client_cert_resolver(Arc::new(rustls::client::AlwaysResolvesClientRawPublicKeys::new(certified(k))));
    c.alpn_protocols = vec![ALPN.to_vec()];
    c.enable_sni = false;
    c.resumption = rustls::client::Resumption::disabled();
    let mut c = noq::ClientConfig::new(Arc::new(noq::crypto::rustls::QuicClientConfig::try_from(c)?));
    c.transport_config(transport());
    Ok(c)
}

fn plain_server(k: &SecretKey) -> Any<noq::ServerConfig> {
    let mut c = rustls::ServerConfig::builder_with_provider(provider()).with_protocol_versions(&[&rustls::version::TLS13])?
        .with_client_cert_verifier(Only::new(None))
        .with_cert_resolver(Arc::new(rustls::server::AlwaysResolvesServerRawPublicKeys::new(certified(k))));
    c.alpn_protocols = vec![ALPN.to_vec()];
    c.send_tls13_tickets = 0;
    let mut c = noq::ServerConfig::with_crypto(Arc::new(noq::crypto::rustls::QuicServerConfig::try_from(c)?));
    c.transport_config(transport());
    Ok(c)
}

/// An iroh endpoint that has 127.0.0.1 and nothing else: no relay, no lookup.
async fn real(k: &SecretKey) -> Any<Endpoint> {
    let ep = Endpoint::builder(presets::Minimal).relay_mode(RelayMode::Disabled).clear_ip_transports()
        .bind_addr(SocketAddr::from((Ipv4Addr::LOCALHOST, 0)))?.secret_key(k.clone()).alpns(vec![ALPN.to_vec()]).bind().await?;
    assert!(ep.bound_sockets().iter().all(|a| a.ip().is_loopback()), "{:?}", ep.bound_sockets());
    Ok(ep)
}

/// Enough for several key updates: iroh starts one after 10 to 999 packets.
const MANY: usize = 16 << 20;
fn byte(i: usize) -> u8 { (i * 31 + (i >> 11)) as u8 }

/// The dialer: vulti-net's first byte, then MANY bytes, all of which come back.
macro_rules! dial { ($conn:expr) => {{
    let (mut s, mut r) = $conn.open_bi().await?;
    s.write_all(&[0x56]).await?;
    let send = async { let b: Vec<u8> = (0..MANY).map(byte).collect(); s.write_all(&b).await.unwrap(); s.finish().unwrap(); };
    let (back, _) = tokio::join!(r.read_to_end(MANY + 1), send);
    let back = back?;
    assert!(back.len() == MANY && back.iter().enumerate().all(|(i, b)| *b == byte(i)), "what came back differs");
}}}
macro_rules! answer { ($conn:expr) => {{
    let (mut s, mut r) = $conn.accept_bi().await?;
    let mut b = [0u8; 1];
    r.read_exact(&mut b).await?;
    assert_eq!(b[0], 0x56);
    let mut buf = vec![0u8; 65536];
    while let Some(n) = r.read(&mut buf).await? { s.write_all(&buf[..n]).await?; }
    s.finish()?;
    let _ = s.stopped().await;
}}}

async fn plain() -> Any<()> {
    let (a, b) = (SecretKey::from_bytes(&[1; 32]), SecretKey::from_bytes(&[2; 32]));

    // A plain peer dials the real iroh.
    let server = real(&a).await?;
    let at = server.bound_sockets()[0];
    let want = b.public();
    let host = tokio::spawn(async move {
        let c = server.accept().await.unwrap().await?;
        assert_eq!(c.remote_id(), want, "iroh sees the peer's key");
        answer!(c);
        println!("  iroh accepted: paths {}, bytes {MANY} each way", c.paths().iter().count());
        server.close().await;
        Any::Ok(())
    });
    let ep = noq::Endpoint::client(SocketAddr::from((Ipv4Addr::LOCALHOST, 0)))?;
    let c = ep.connect_with(plain_client(&b, a.public())?, at, "x.invalid")?.await?;
    dial!(c);
    host.await??;
    println!("ok: a plain peer dials iroh 1.7.0");

    // The real iroh dials a plain peer.
    let ep = noq::Endpoint::server(plain_server(&a)?, SocketAddr::from((Ipv4Addr::LOCALHOST, 0)))?;
    let at = ep.local_addr()?;
    let host = tokio::spawn(async move {
        let c = ep.accept().await.unwrap().await?;
        answer!(c);
        Any::Ok(())
    });
    let client = real(&b).await?;
    let c = client.connect(EndpointAddr::new(a.public()).with_ip_addr(at), ALPN).await?;
    dial!(c);
    host.await??;
    println!("ok: iroh 1.7.0 dials a plain peer");
    client.close().await;

    // The test can fail: a peer that is not the one dialed is refused.
    let ep = noq::Endpoint::server(plain_server(&a)?, SocketAddr::from((Ipv4Addr::LOCALHOST, 0)))?;
    let at = ep.local_addr()?;
    let _host = tokio::spawn(async move { while let Some(i) = ep.accept().await { let _ = i.await; } });
    let client = real(&b).await?;
    match client.connect(EndpointAddr::new(SecretKey::from_bytes(&[3; 32]).public()).with_ip_addr(at), ALPN).await {
        Ok(_) => return Err("iroh took the wrong key".into()),
        Err(e) => println!("ok: the wrong key is refused: {e:?}"),
    }
    client.close().await;
    Ok(())
}

/// A private key is one byte 32 times, as for the Blood program (`tool`).
fn key(byte: &str) -> Any<SecretKey> { Ok(SecretKey::from_bytes(&[byte.parse::<u8>()?; 32])) }

/// `serve KEY PORT WHO`: the real iroh, or with `plain` in the end the plain peer, echoes for one connection of WHO's.
async fn serve(k: SecretKey, port: u16, who: iroh::PublicKey, is_plain: bool) -> Any<()> {
    let at = SocketAddr::from((Ipv4Addr::LOCALHOST, port));
    if is_plain {
        let ep = noq::Endpoint::server(plain_server(&k)?, at)?;
        println!("listening");
        let c = ep.accept().await.ok_or("closed")?.await?;
        answer!(c);
        ep.wait_idle().await;
    } else {
        let ep = match std::env::var("RELAY") {
            Ok(url) => relayed(k, &url).await?,
            Err(_) => Endpoint::builder(presets::Minimal).relay_mode(RelayMode::Disabled).clear_ip_transports().bind_addr(at)?
                .secret_key(k).alpns(vec![ALPN.to_vec()]).bind().await?,
        };
        println!("listening");
        let c = ep.accept().await.ok_or("closed")?.await?;
        assert_eq!(c.remote_id(), who, "iroh sees the peer's key");
        answer!(c);
        println!("iroh accepted {}, {} path(s)", c.remote_id(), c.paths().iter().count());
        ep.close().await;
    }
    Ok(())
}

/// `dial KEY SERVER PORT`: the same as a client, 16 MiB there and back.
async fn dial(k: SecretKey, server: iroh::PublicKey, port: u16, is_plain: bool) -> Any<()> {
    let at = SocketAddr::from((Ipv4Addr::LOCALHOST, port));
    let start = std::time::Instant::now();
    if is_plain {
        let ep = noq::Endpoint::client(SocketAddr::from((Ipv4Addr::LOCALHOST, 0)))?;
        let c = ep.connect_with(plain_client(&k, server)?, at, "x.invalid")?.await?;
        println!("connected in {} us", start.elapsed().as_micros());
        dial!(c);
        c.close(0u32.into(), b"done");
        ep.wait_idle().await;
    } else {
        let (ep, to) = match std::env::var("RELAY") {
            Ok(url) => (relayed(k, &url).await?, EndpointAddr::new(server).with_relay_url(url.parse()?)),
            Err(_) => (real(&k).await?, EndpointAddr::new(server).with_ip_addr(at)),
        };
        let start = std::time::Instant::now();
        let c = ep.connect(to, ALPN).await?;
        let up = std::time::Instant::now();
        println!("iroh connected to {} in {} us", c.remote_id(), (up - start).as_micros());
        dial!(c);
        println!("{MANY} bytes there and back in {} us", up.elapsed().as_micros());
        c.close(0u32.into(), b"done");
        ep.close().await;
    }
    Ok(())
}

/// `beat KEY SERVER N`: N bytes one by one through the relay, the next 100 ms after the last came back. Tells the longest wait.
async fn beat(k: SecretKey, server: iroh::PublicKey, n: usize) -> Any<()> {
    let url = std::env::var("RELAY")?;
    let ep = relayed(k, &url).await?;
    let c = ep.connect(EndpointAddr::new(server).with_relay_url(url.parse()?), ALPN).await?;
    println!("connected");
    let (mut s, mut r) = c.open_bi().await?;
    s.write_all(&[0x56]).await?;
    let mut longest = 0;
    for i in 0..n {
        let start = std::time::Instant::now();
        s.write_all(&[byte(i)]).await?;
        let mut b = [0u8; 1];
        r.read_exact(&mut b).await?;
        assert_eq!(b[0], byte(i));
        longest = longest.max(start.elapsed().as_millis());
        tokio::time::sleep(std::time::Duration::from_millis(100)).await;
    }
    println!("longest wait {longest} ms");
    s.finish()?;
    r.read_to_end(1).await?;
    c.close(0u32.into(), b"done");
    ep.close().await;
    Ok(())
}

/// The real iroh with a relay and no other way: `RELAY` in the environment is its URL, `CA` the only roots its certificate may
/// come from.
async fn relayed(k: SecretKey, url: &str) -> Any<Endpoint> {
    let map = iroh::RelayMap::from_iter([iroh::RelayConfig::from(url.parse::<iroh::RelayUrl>()?)]);
    let mut b = Endpoint::builder(presets::Minimal).clear_ip_transports().relay_mode(RelayMode::Custom(map))
        .secret_key(k).alpns(vec![ALPN.to_vec()]);
    if let Ok(pem) = std::env::var("CA") {
        use rustls::pki_types::pem::PemObject;
        let ca = CertificateDer::pem_file_iter(pem)?.collect::<Result<Vec<_>, _>>()?;
        b = b.ca_tls_config(iroh::tls::CaTlsConfig::custom_roots(ca));
    }
    let ep = b.bind().await?;
    tokio::time::timeout(std::time::Duration::from_secs(5), ep.online()).await.map_err(|_| "no relay lets us in")?;
    Ok(ep)
}

/// The secrets that rustls tells for debugging; here only the exporter's, of test connections.
#[derive(Debug)]
struct Tells;
impl rustls::KeyLog for Tells {
    fn log(&self, label: &str, _: &[u8], secret: &[u8]) { if label == "EXPORTER_SECRET" { println!("master {}", hex(secret)); } }
}
fn hex(b: &[u8]) -> String { b.iter().map(|b| format!("{b:02x}")).collect() }

/// `export PORT CERT KEY SUITE`: as exporter/main.go, with rustls and one suite of its three. Also prints it all.
fn export(a: &[String]) -> Any<()> {
    use rustls::pki_types::{pem::PemObject, PrivateKeyDer};
    use std::io::Write;
    let mut p = rustls::crypto::ring::default_provider();
    p.cipher_suites = vec![p.cipher_suites[a[4].parse::<usize>()?]];
    let certs = CertificateDer::pem_file_iter(&a[2])?.collect::<Result<Vec<_>, _>>()?;
    let mut c = rustls::ServerConfig::builder_with_provider(Arc::new(p)).with_protocol_versions(&[&rustls::version::TLS13])?
        .with_no_client_auth().with_single_cert(certs, PrivateKeyDer::from_pem_file(&a[3])?)?;
    c.key_log = Arc::new(Tells);
    let l = std::net::TcpListener::bind(("127.0.0.1", a[1].parse::<u16>()?))?;
    println!("listening");
    let count: Vec<u8> = (0..300).map(|i| i as u8).collect();
    for s in l.incoming() {
        let mut s = rustls::StreamOwned::new(rustls::ServerConnection::new(Arc::new(c.clone()))?, s?);
        while s.conn.is_handshaking() { s.conn.complete_io(&mut s.sock)?; }
        let mut out = format!("{:?}\n", s.conn.negotiated_cipher_suite().unwrap().suite());
        let x = "x".repeat(249);
        let cases: [(&str, Option<&[u8]>, usize); 6] = [("EXPORTER-test", None, 32), ("EXPORTER-test", Some(b""), 32),
            ("iroh-relay handshake v1", Some(&count[..32]), 32), ("a", Some(&count), 1), (&x, Some(b"ctx"), 500), ("EXPORTER-long", None, 8160)];
        for (label, context, n) in cases { out += &(hex(&s.conn.export_keying_material(vec![0u8; n], label.as_bytes(), context)?) + "\n"); }
        print!("{out}");
        s.write_all(out.as_bytes())?;
        s.conn.send_close_notify();
        s.flush()?;
    }
    Ok(())
}

/// What a peer does to its stream once the other side has its first byte: `reset` its own half, `stop` the other's, both, or nothing.
fn harm(how: &str, s: &mut iroh::endpoint::SendStream, r: &mut iroh::endpoint::RecvStream) {
    if how == "reset" || how == "both" { let _ = s.reset(7u32.into()); }
    if how == "stop" || how == "both" { let _ = r.stop(7u32.into()); }
}

/// `give-up ADDRESS N HOW`: N connections to `vnKEY,RELAY`, one after another; each opens its stream, waits for one byte on it, gives the
/// stream up and keeps the connection. `take-up HOW`: tells its own address, and does that to one that comes. Both say when the other side ended the
/// connection, and how. Then a good one is tried, unless HOW is `none`.
async fn give_up(address: &str, n: usize, how: &str) -> Any<()> {
    let (id, url) = address.strip_prefix("vn").and_then(|a| a.split_once(',')).ok_or("address")?;
    let to = EndpointAddr::new(id.parse()?).with_relay_url(url.parse()?);
    let ep = relayed(SecretKey::generate(), url).await?;
    let mut held = vec![];
    for i in 0..n {
        let c = match tokio::time::timeout(std::time::Duration::from_secs(5), ep.connect(to.clone(), ALPN)).await {
            Ok(Ok(c)) => c,
            other => { println!("refused {i} {:?}", other.map(|r| r.map(|_| ()).map_err(|e| e.to_string()))); break }
        };
        let (mut s, mut r) = c.open_bi().await?;
        s.write_all(&[0x56]).await?;
        let mut b = [0u8; 1];
        if tokio::time::timeout(std::time::Duration::from_secs(5), r.read_exact(&mut b)).await.is_err() { println!("silent {i}"); break }
        harm(how, &mut s, &mut r);
        held.push((c, s, r));
        println!("done {i}");
    }
    let all = held.len();
    let start = std::time::Instant::now();
    let mut ended = 0;
    for (c, ..) in &held {
        let left = std::time::Duration::from_secs(3).saturating_sub(start.elapsed());
        if let Ok(why) = tokio::time::timeout(left, c.closed()).await { ended += 1; if ended == 1 { println!("why {why}"); } }
    }
    println!("ended {ended} of {all}");
    if how != "none" {
        let good = async {
            let c = ep.connect(to, ALPN).await?;
            let (mut s, mut r) = c.open_bi().await?;
            s.write_all(&[0x56]).await?;
            let mut b = [0u8; 1];
            r.read_exact(&mut b).await?;
            Any::Ok(())
        };
        println!("then {}", if matches!(tokio::time::timeout(std::time::Duration::from_secs(5), good).await, Ok(Ok(()))) { "good" } else { "nobody" });
    }
    ep.close().await;
    Ok(())
}
/// `crowd ADDRESS N silent|first|sync`: N connections at once by one stranger, who then says nothing, or, for a code's session or automatic sync, no more
/// than the byte that opens a stream. It says how many it has, and holds them until its input ends.
async fn crowd(address: &str, n: usize, how: &str) -> Any<()> {
    let (id, url) = address.strip_prefix("vn").and_then(|a| a.split_once(',')).ok_or("address")?;
    let to = EndpointAddr::new(id.parse()?).with_relay_url(url.parse()?);
    let ep = relayed(SecretKey::generate(), url).await?;
    let alpn: &[u8] = if how == "sync" { b"vulti/sync/1" } else { ALPN };
    let mut held = vec![];
    // Eight at a time: no more than a few handshakes are open at once.
    while held.len() < n {
        let more = (n - held.len()).min(8);
        let all: Vec<_> = (0..more).map(|_| { let (ep, to) = (ep.clone(), to.clone()); tokio::spawn(async move { ep.connect(to, alpn).await.ok() }) }).collect();
        let mut some = false;
        for t in all { if let Some(c) = t.await? { some = true; held.push(c); } }
        if !some { break }
    }
    let mut streams = vec![];
    if how != "silent" {
        for c in &held {
            // One refused is closed at once; the others wait their turn, for no more than 16 may wait to be taken.
            let Ok((mut s, r)) = c.open_bi().await else { continue };
            let _ = s.write_all(&[0x56]).await;
            streams.push((s, r));
            tokio::time::sleep(std::time::Duration::from_millis(10)).await;
        }
    }
    tokio::time::sleep(std::time::Duration::from_millis(500)).await;
    println!("held {}", held.iter().filter(|c| c.close_reason().is_none()).count());
    tokio::task::spawn_blocking(|| { let mut l = String::new(); std::io::stdin().read_line(&mut l) }).await??;
    println!("kept {}", held.iter().filter(|c| c.close_reason().is_none()).count());
    ep.close().await;
    Ok(())
}
async fn take_up(how: &str) -> Any<()> {
    let url = std::env::var("RELAY")?;
    let ep = relayed(SecretKey::generate(), &url).await?;
    println!("vn{},{url}", ep.id());
    let c = ep.accept().await.ok_or("closed")?.await?;
    let (mut s, mut r) = c.accept_bi().await?;
    let mut b = [0u8; 1];
    r.read_exact(&mut b).await?;
    harm(how, &mut s, &mut r);
    if how == "stop" {
        // Its own half goes on, a second later: node.py's `pattern(1000, 9)`.
        tokio::time::sleep(std::time::Duration::from_secs(1)).await;
        s.write_all(&(0..1000usize).map(|i| (i * 31 + (i >> 8) * 7 + 9) as u8).collect::<Vec<_>>()).await?;
    }
    match tokio::time::timeout(std::time::Duration::from_secs(8), c.closed()).await { Ok(why) => println!("ended {why}"), Err(_) => println!("kept") }
    ep.close().await;
    Ok(())
}

/// Packets as the released iroh seals them: rustls' own call, which noq-proto 1.7.0 makes (`crypto/rustls.rs`). A line for each: suite, key,
/// IV, path, number, header, payload, sealed, all in hex. For AES-128 the key is a client's connection ID, and the keys are the client's
/// first ones from it (RFC 9001, 5.2), for rustls takes none of 16 bytes; the IV is empty then.
fn packet_key(suite: u8, k: &[u8], iv: &[u8]) -> Box<dyn rustls::quic::PacketKey> {
    use rustls::crypto::ring::cipher_suite as cs;
    let all = [cs::TLS13_AES_128_GCM_SHA256, cs::TLS13_AES_256_GCM_SHA384, cs::TLS13_CHACHA20_POLY1305_SHA256];
    let rustls::SupportedCipherSuite::Tls13(s) = all[suite as usize] else { unreachable!() };
    let quic = s.quic.unwrap();
    if suite == 0 { return rustls::quic::Suite { suite: s, quic }.keys(k, rustls::Side::Client, rustls::quic::Version::V1).local.packet }
    let (k, iv): ([u8; 32], [u8; 12]) = (k.try_into().unwrap(), iv.try_into().unwrap());
    quic.packet_key(rustls::crypto::cipher::AeadKey::from(k), rustls::crypto::cipher::Iv::from(iv))
}
fn unhex(s: &str) -> Vec<u8> { (0..s.len() / 2).map(|i| u8::from_str_radix(&s[2 * i..2 * i + 2], 16).unwrap()).collect() }
fn seal(n: u64) -> Any<()> {
    // Known numbers and not chance: the same cases each time.
    let mut x = 0x9e37_79b9_7f4a_7c15u64;
    let mut roll = || { x ^= x << 13; x ^= x >> 7; x ^= x << 17; x };
    let paths = [0u32, 1, 2, 3, 7, 255, 256, 65_535, 1 << 24, 1 << 31, u32::MAX];
    let numbers = [0u64, 1, 2, 255, 65_536, u32::MAX as u64, 1 << 32, (1 << 62) - 1];
    for i in 0..n {
        let suite = (i % 3) as u8;
        let mut bytes = |n: usize| (0..n).map(|_| (roll() >> 24) as u8).collect::<Vec<u8>>();
        let (k, iv) = if suite == 0 { (bytes(8 + (i % 13) as usize), vec![]) } else { (bytes(32), bytes(12)) };
        let header = bytes(1 + (i % 40) as usize);
        let payload = bytes(1 + (i * 7 % 1400) as usize);
        let path = if i % 2 == 0 { paths[(i / 2) as usize % paths.len()] } else { roll() as u32 };
        let number = if i % 4 < 2 { numbers[(i / 4) as usize % numbers.len()] } else { roll() >> 2 };
        let mut b = payload.clone();
        let tag = packet_key(suite, &k, &iv).encrypt_in_place_for_path(path, number, &header, &mut b)?;
        b.extend_from_slice(tag.as_ref());
        println!("{suite} {} {} {path} {number} {} {} {}", hex(&k), if iv.is_empty() { "-".into() } else { hex(&iv) }, hex(&header), hex(&payload), hex(&b));
    }
    Ok(())
}
/// Opens what the other side sealed, by the same lines on standard input.
fn open() -> Any<()> {
    let (mut good, mut bad) = (0, 0);
    for l in std::io::stdin().lines() {
        let l = l?;
        let w: Vec<&str> = l.split(' ').collect();
        if w.len() != 8 { continue }
        let mut b = unhex(w[7]);
        let k = packet_key(w[0].parse()?, &unhex(w[1]), &if w[2] == "-" { vec![] } else { unhex(w[2]) });
        let is_right = k.decrypt_in_place_for_path(w[3].parse()?, w[4].parse()?, &unhex(w[5]), &mut b).is_ok_and(|p| hex(p) == w[6]);
        if is_right { good += 1 } else { bad += 1 }
    }
    println!("opened by the released library's code: {good} of {}", good + bad);
    if bad > 0 || good == 0 { return Err("not all opened".into()) }
    Ok(())
}

async fn run() -> Any<()> {
    let a: Vec<String> = std::env::args().skip(1).collect();
    let is_plain = a.last().is_some_and(|x| x == "plain");
    match a.first().map(String::as_str) {
        None => plain().await,
        Some("serve") => serve(key(&a[1])?, a[2].parse()?, key(&a[3])?.public(), is_plain).await,
        Some("dial") => dial(key(&a[1])?, key(&a[2])?.public(), a[3].parse()?, is_plain).await,
        Some("export") => export(&a),
        Some("seal") => seal(a[1].parse()?),
        Some("open") => open(),
        Some("beat") => beat(key(&a[1])?, key(&a[2])?.public(), a[3].parse()?).await,
        Some("give-up") => give_up(&a[1], a[2].parse()?, &a[3]).await,
        Some("crowd") => crowd(&a[1], a[2].parse()?, &a[3]).await,
        Some("take-up") => take_up(&a[1]).await,
        _ => Err("give-up ADDRESS N HOW | take-up HOW | crowd ADDRESS N silent|first|sync | beat KEY SERVER N | serve KEY PORT WHO [plain] | dial KEY SERVER PORT [plain] | nothing".into()),
    }
}

#[tokio::main]
async fn main() -> Any<()> { tokio::time::timeout(std::time::Duration::from_secs(50), run()).await? }
