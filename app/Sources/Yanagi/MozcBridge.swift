import YanagiMozcIPC
import YanagiMozcProto

enum MozcBridge {
    private static let client = MozcClient()

    static func clearUserHistory() async throws {
        try await client.clearUserHistory()
    }

    static func clearUserPrediction() async throws {
        try await client.clearUserPrediction()
    }

    static func getConfig() async throws -> Mozc_Config_Config {
        try await client.getConfig()
    }

    static func updateConfig(_ mutate: @Sendable @escaping (inout Mozc_Config_Config) -> Void) async throws {
        try await client.updateConfig(mutate)
    }
}
