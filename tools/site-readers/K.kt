class VultiException : Exception()
fun normalizeHost(s: String) = s
fun siteToHost(input: String): String? {
    var s = input.trim()
    val scheme = s.indexOf("://")
    if (scheme >= 0) s = s.substring(scheme + 3)
    s = s.takeWhile { it != '/' && it != '?' && it != '#' }
    s = s.substringAfterLast('@')
    s = if (s.startsWith("[")) {
        s.substringBefore(']') + "]"
    } else if (s.count { it == ':' } == 1) {
        s.substringBefore(':')
    } else s
    s = s.lowercase().trimEnd('.')
    if (s.isEmpty()) return null
    return try { normalizeHost(s); s } catch (e: VultiException) { null }
}
fun main() { val o = java.io.PrintStream(java.io.FileOutputStream(java.io.FileDescriptor.out), false, "UTF-8"); for (l in generateSequence(::readLine)) o.println(siteToHost(l) ?: "nil"); o.flush() }
