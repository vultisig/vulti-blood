// Answers the questions of `vn-tcaddr SEED ROUNDS kotlin` with the app's own functions, put above this by run.sh.
/** On one line. */
fun one(s: String) = s.replace("\n", "\u0001").replace("\r", "\u0002").replace("\t", "\u0003")

fun main() {
    val out = java.io.PrintStream(java.io.BufferedOutputStream(System.out, 1 shl 16), false, "UTF-8")
    generateSequence { readLine() }.forEach { line ->
        val c = line.split("\t")
        if (c[0] == "S") {
            val (tc, vn) = Iroh.split(c[1])
            out.println("$line\t${one(tc ?: "-")}\t${one(vn ?: "-")}")
        } else {
            out.println("$line\t${one(Iroh.join(c[1], c[2])!!)}")
        }
    }
    out.flush()
}
