import AppKit
import ImageIO
import UniformTypeIdentifiers
import WiShotCore

enum Pasteboard {
    static func copy(string: String) {
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.setString(string, forType: .string)
    }

    /// Puts the image on the pasteboard as a promise: PNG and TIFF are encoded only when an app pastes, so copying
    /// (and closing the overlay) no longer waits for a full-screen PNG encode.
    @MainActor static func copy(image: CGImage, to pb: NSPasteboard = .general) {
        pb.clearContents()
        let provider = LazyImageProvider(image: image)
        let item = NSPasteboardItem()
        item.setDataProvider(provider, forTypes: [.png, .tiff])
        LazyImageProvider.live.insert(provider)
        pb.writeObjects([item])
    }
}

/// Encodes the copied image on demand. AppKit resolves outstanding promises before the app quits.
private final class LazyImageProvider: NSObject, NSPasteboardItemDataProvider {
    /// The pasteboard does not retain its data providers; keep them until the pasteboard lets go.
    @MainActor static var live = Set<LazyImageProvider>()

    private let image: CGImage
    private var cache: [NSPasteboard.PasteboardType: Data] = [:]

    init(image: CGImage) { self.image = image }

    func pasteboard(_ pasteboard: NSPasteboard?, item: NSPasteboardItem, provideDataForType type: NSPasteboard.PasteboardType) {
        if let data = cache[type] ?? encode(type) {
            cache[type] = data
            item.setData(data, forType: type)
        }
    }

    func pasteboardFinishedWithDataProvider(_ pasteboard: NSPasteboard) {
        Task { @MainActor in _ = LazyImageProvider.live.remove(self) }
    }

    private func encode(_ type: NSPasteboard.PasteboardType) -> Data? {
        switch type {
        case .png: return try? ImageComposer.pngData(image)
        case .tiff:
            let data = NSMutableData()
            guard let dest = CGImageDestinationCreateWithData(data, UTType.tiff.identifier as CFString, 1, nil) else { return nil }
            CGImageDestinationAddImage(dest, image, nil)
            return CGImageDestinationFinalize(dest) ? data as Data : nil
        default: return nil
        }
    }
}
