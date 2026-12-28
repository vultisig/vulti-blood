// The released app's own profile (WindowsWifi.kt, `WlanProfile`) of N made-up networks: name, password, kind, and the profile, all in hex but the kind. For wifi.sh.
package com.vulti.desktop.platform.windows
fun main(a: Array<String>) {
    val r = java.util.Random(a[0].toLong()); val odd = "&<>\"' -_äß漢🔑\u0001;:,\\/="
    fun hex(s: String) = s.toByteArray(Charsets.UTF_8).joinToString("") { "%02x".format(it) }
    fun word(n: Int) = buildString { repeat(n) { if (r.nextInt(3) == 0) { val at = odd.codePoints().toArray(); appendCodePoint(at[r.nextInt(at.size)]) } else append((33 + r.nextInt(94)).toChar()) } }
    repeat(a[1].toInt()) {
        val kind = listOf("None", "WEP", "WPA", "WPA2", "", "none")[r.nextInt(6)]; val n = WifiNetwork(word(1 + r.nextInt(32)), word(r.nextInt(64)), kind)
        println("${hex(n.ssid)}\t${hex(n.password)}\t$kind\t${hex(WlanProfile.xml(n))}")
    }
}
