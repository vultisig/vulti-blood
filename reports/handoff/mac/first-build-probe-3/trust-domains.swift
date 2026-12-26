import Security
for (n, d) in [("user", SecTrustSettingsDomain.user), ("admin", .admin), ("system", .system)] {
    var a: CFArray?; let s = SecTrustSettingsCopyCertificates(d, &a); print(n, "status", s, "certificates", a.map { CFArrayGetCount($0) } ?? 0)
}
