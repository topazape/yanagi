import Foundation
import YanagiMozcIPC

@main
struct YanagiPoC {
    static func main() async {
        let args = CommandLine.arguments
        guard (2...3).contains(args.count) else {
            FileHandle.standardError.write(Data("usage: yanagi-poc <romaji> [expected-candidate]\n".utf8))
            exit(64)
        }

        do {
            let client = MozcClient()
            let sessionID = try await client.createSession()
            let result: MozcClient.ConversionResult
            do {
                result = try await client.sendRomaji(args[1], session: sessionID)
            } catch {
                try? await client.deleteSession(sessionID)
                throw error
            }
            try await client.deleteSession(sessionID)

            print("preedit: \(result.preedit)")
            print("candidates:")
            for (index, candidate) in result.candidates.enumerated() {
                print("  \(index). \(candidate)")
            }
            if args.count == 3, !result.candidates.contains(args[2]) {
                FileHandle.standardError.write(Data("expected candidate missing: \(args[2])\n".utf8))
                exit(1)
            }
        } catch {
            FileHandle.standardError.write(Data("error: \(error)\n".utf8))
            exit(1)
        }
    }
}
