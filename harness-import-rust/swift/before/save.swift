/// What the apps saved from a plan, before `ImportPlan.toSave`.
func toSave(_ plan: ImportPlan, _ existing: [Entry]) throws -> [Entry] { PasswordImport.notIn(existing, plan.entries) }
