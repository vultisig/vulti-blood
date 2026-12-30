import com.vulti.engine.ImportPlan
import com.vulti.engine.PasswordImport
import uniffi.vulti_ffi.Entry

/** What the apps saved from a plan, before `ImportPlan.toSave`. */
fun toSave(plan: ImportPlan, existing: List<Entry>): List<Entry> = PasswordImport.notIn(existing, plan.entries)
