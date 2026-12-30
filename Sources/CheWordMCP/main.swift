import Foundation
import CheMCPKit

// Entry point
let server = await WordMCPServer()
try await server.run()
