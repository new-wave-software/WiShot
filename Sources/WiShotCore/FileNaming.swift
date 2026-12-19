import Foundation

public enum FileNaming {
    /// "Screenshot 2026-10-16 at 09.07.33.png" — the same pattern macOS uses for its own screenshots.
    public static func screenshotName(for date: Date = Date()) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd 'at' HH.mm.ss"
        return "Screenshot \(f.string(from: date)).png"
    }
}
