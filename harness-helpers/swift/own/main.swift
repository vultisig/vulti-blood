// Runs apple/Harness/HelpersTest.swift, unmodified, on the two helpers named:
//   helpers-test MCP HOST FOLDER
import Foundation

let a = CommandLine.arguments
let dir = URL(fileURLWithPath: a[3])
try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
try await HelpersTest.run(mcp: a[1], host: a[2], dir: dir)
print("all checks passed")
