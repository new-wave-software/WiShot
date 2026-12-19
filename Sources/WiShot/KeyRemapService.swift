import WiShotCore
import Foundation

enum KeyRemapError: LocalizedError {
    case commandFailed(String, String)
    var errorDescription: String? {
        switch self {
        case .commandFailed(let cmd, let output): return "\(cmd) failed: \(output.isEmpty ? "unknown error" : output)"
        }
    }
}

/// Applies and removes the right-Option→F13 remap and its login LaunchAgent.
enum KeyRemapService {
    static var agentURL: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/LaunchAgents/\(KeyRemap.launchAgentLabel).plist")
    }

    static func isActive() -> Bool {
        guard let out = try? run(KeyRemap.hidutilPath, KeyRemap.getArguments) else { return false }
        return KeyRemap.isActive(in: out)
    }

    static func enable() throws {
        _ = try run(KeyRemap.hidutilPath, KeyRemap.hidutilArguments(enable: true))
        let dir = agentURL.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        try KeyRemap.launchAgentPlist().write(to: agentURL, options: .atomic)
        // Loading now is optional (the mapping is already applied); failures like "already loaded" are fine.
        _ = try? run("/bin/launchctl", ["bootstrap", "gui/\(getuid())", agentURL.path])
    }

    static func disable() throws {
        _ = try? run("/bin/launchctl", ["bootout", "gui/\(getuid())/\(KeyRemap.launchAgentLabel)"])
        try? FileManager.default.removeItem(at: agentURL)
        _ = try run(KeyRemap.hidutilPath, KeyRemap.hidutilArguments(enable: false))
    }

    @discardableResult
    static func run(_ path: String, _ arguments: [String]) throws -> String {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: path)
        p.arguments = arguments
        let pipe = Pipe()
        p.standardOutput = pipe
        p.standardError = pipe
        try p.run()
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        p.waitUntilExit()
        let output = String(data: data, encoding: .utf8) ?? ""
        guard p.terminationStatus == 0 else {
            throw KeyRemapError.commandFailed(([path] + arguments).joined(separator: " "), output.trimmingCharacters(in: .whitespacesAndNewlines))
        }
        return output
    }
}
