// The JNA half every generated Vb<Module>Jna.kt shares.
// Written by hand; `vbgen kotlin` copies it.
package com.vulti.blood

import com.sun.jna.Native
import com.sun.jna.NativeLibrary

internal object VbJna {
    /**
     * The library's name for JNA: `vb_<module>` found by jna.library.path
     * and the system, or what the property `vb.library.<module>` says (a
     * path: another build, or the Rust reference). A library of several
     * modules (`--library`) has its own name in both places.
     */
    fun name(module: String, file: String = "vb_$module"): String = System.getProperty("vb.library.$module") ?: file

    /**
     * Binds [trap]'s `blood_*` functions to this very library (each Blood
     * library has a trap record of its own); false when it has none.
     */
    fun registerTrap(trap: Class<*>, lib: NativeLibrary): Boolean {
        try {
            lib.getFunction("blood_last_trap_code")
        } catch (e: UnsatisfiedLinkError) {
            return false
        }
        Native.register(trap, lib)
        return true
    }
}
