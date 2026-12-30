@file:Suppress("UNUSED_PARAMETER", "unused")

package uniffi.vulti_ffi

import com.vulti.engine.Core

data class SecondFactor(val method: String, val detail: String)
data class Credential(val username: String, val password: String, val notes: String = "")
data class Entry(val id: String, val host: String, val username: String, val password: String, val notes: String,
                 val deleted: Boolean, val retiredAt: ULong, val file: String?, val ownerCode: Boolean)
data class AskHealth(val why: List<String>)
data class AskFirstLogin(val id: String, val host: String, val username: String, val ownerCode: Boolean, val health: AskHealth?,
                         val kind: String, val title: String, val keyType: String)
data class SharePackage(val logins: List<Entry>, val askFirst: List<AskFirstLogin>)
data class GrantLogin(val id: String, val kind: String, val password: String, val notes: String, val passphrase: String, val public: String)
data class LoginGrant(val id: String, val purpose: String, val until: ULong, val logins: List<GrantLogin>)
data class PasswordStyle(val words: UByte, val capital: Boolean, val symbols: Boolean)

fun openLoginGrant(key: Any, publicKey: ByteArray, sealed: ByteArray): Any = error("not in this test")
fun secondFactorMethods(): List<String> = Core("methods")
fun cleanLabel(l: String): String? = Core("clean_label", l).firstOrNull()
fun loginLabels(): List<String> = Core("labels")
fun loginLabelName(l: String): String = Core("label_name", l)[0]
fun withNoteLine(notes: String, line: String): String = Core("note_line", notes, line)[0]
fun generatePassword(s: PasswordStyle): String = Core("words", s.words, s.symbols)[0]
