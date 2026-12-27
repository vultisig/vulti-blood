// The released app's own Reminder.decide on made-up times: "oldest now last fire" for the zone given, in Unix seconds. Its two neighbours are stand-ins,
// which `decide` does not call.
package com.vulti.desktop.core
import java.time.ZoneId
import kotlin.random.Random
class Prefs(val p: java.nio.file.Path) { fun bool(a: String, b: Boolean) = b; fun long(a: String, b: Long) = b; fun set(a: String, b: Long) {} }
object DesktopStore { fun unsyncedSaves(p: java.nio.file.Path): List<Long> = emptyList() }
fun main(a: Array<String>) {
    val z = ZoneId.of(a[0]); val r = Random(a[1].toLong()); val from = 1767225600L   // 2026, for two years
    repeat(a[2].toInt()) {
        var now = from + r.nextLong(2 * 365 * 86400L)
        val ten = Reminder.slot(now * 1000, z, 0) / 1000
        if (r.nextInt(3) == 0) now = ten + r.nextLong(-2, 3)                                  // about 10:00
        val old = when (r.nextInt(8)) { 0 -> -1L; 1, 2 -> ten - 12 * 3600 + r.nextLong(-2, 3); 3 -> now + r.nextLong(100000); else -> now - r.nextLong(4 * 86400L) }
        val last = when (r.nextInt(5)) { 0 -> 0L; 1 -> now + r.nextLong(1, 100000); 2 -> ten + r.nextLong(-2, 3); else -> now - r.nextLong(2 * 86400L) }
        println("$old $now $last ${if (Reminder.decide(if (old < 0) emptyList() else listOf(old * 1000), now * 1000, last * 1000, z).fire) 1 else 0}")
    }
}
