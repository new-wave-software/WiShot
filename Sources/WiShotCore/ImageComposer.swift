import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

public enum ImageComposerError: Error { case contextFailed, cropFailed, encodeFailed }

/// Crops the frozen screenshot to the selection and burns in the annotations.
public enum ImageComposer {
    /// - Parameters:
    ///   - screenshot: full-screen image in pixels (top-left origin as CGImage).
    ///   - selection: selection in view points, y-up, origin at the screen's bottom-left.
    ///   - viewSize: size of the overlay view in points.
    ///   - scale: backing scale factor (pixels per point).
    public static func compose(screenshot: CGImage, selection: CGRect, document: AnnotationDocument, viewSize: CGSize, scale: CGFloat) throws -> CGImage {
        let sel = selection.integral
        let cropPixels = CGRect(
            x: (sel.minX * scale).rounded(),
            y: ((viewSize.height - sel.maxY) * scale).rounded(),
            width: max(1, (sel.width * scale).rounded()),
            height: max(1, (sel.height * scale).rounded())
        )
        guard let cropped = screenshot.cropping(to: cropPixels) else { throw ImageComposerError.cropFailed }
        if document.shapes.isEmpty { return cropped }

        let w = Int(cropPixels.width), h = Int(cropPixels.height)
        guard let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0,
                                  space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else {
            throw ImageComposerError.contextFailed
        }
        ctx.interpolationQuality = .high
        ctx.draw(cropped, in: CGRect(x: 0, y: 0, width: w, height: h))
        ctx.scaleBy(x: scale, y: scale)
        ctx.translateBy(x: -sel.minX, y: -sel.minY)
        AnnotationRenderer.draw(document, in: ctx)
        guard let out = ctx.makeImage() else { throw ImageComposerError.contextFailed }
        return out
    }

    public static func pngData(_ image: CGImage) throws -> Data {
        let data = NSMutableData()
        guard let dest = CGImageDestinationCreateWithData(data, UTType.png.identifier as CFString, 1, nil) else {
            throw ImageComposerError.encodeFailed
        }
        CGImageDestinationAddImage(dest, image, nil)
        guard CGImageDestinationFinalize(dest) else { throw ImageComposerError.encodeFailed }
        return data as Data
    }
}
