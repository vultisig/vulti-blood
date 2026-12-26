// iroh is not linked in the Blood build: nothing here is run by the timing.
enum IrohTest { static func run() async throws { fatalError("no iroh") }; static func bench(rounds: Int) async { fatalError("no iroh") } }
