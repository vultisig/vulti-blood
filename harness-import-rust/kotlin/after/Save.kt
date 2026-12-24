import com.vulti.engine.ImportPlan
import uniffi.vulti_ffi.Entry

/** What the apps save from a plan. */
fun toSave(plan: ImportPlan, existing: List<Entry>): List<Entry> = plan.toSave(existing)
