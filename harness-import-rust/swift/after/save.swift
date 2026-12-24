/// What the apps save from a plan.
func toSave(_ plan: ImportPlan, _ existing: [Entry]) throws -> [Entry] { try plan.toSave(existing) }
