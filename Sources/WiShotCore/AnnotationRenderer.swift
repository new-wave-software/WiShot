import CoreGraphics
import CoreText
import Foundation

/// Draws annotation shapes into a CoreGraphics context (y-up coordinates).
public enum AnnotationRenderer {
    public static func draw(_ document: AnnotationDocument, in ctx: CGContext) {
        for shape in document.shapes { draw(shape, in: ctx) }
    }

    public static func draw(_ shape: Shape, in ctx: CGContext) {
        ctx.saveGState()
        defer { ctx.restoreGState() }
        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)
        ctx.setLineWidth(shape.lineWidth)
        ctx.setStrokeColor(shape.color.cgColor)
        ctx.setFillColor(shape.color.cgColor)

        switch shape.tool {
        case .pen:
            strokePolyline(shape.points, width: shape.lineWidth, in: ctx)
        case .marker:
            ctx.setBlendMode(.multiply)
            ctx.setAlpha(0.45)
            ctx.setLineCap(.square)
            strokePolyline(shape.points, width: shape.lineWidth, in: ctx)
        case .line:
            guard let a = shape.points.first, let b = shape.points.last else { return }
            ctx.move(to: a); ctx.addLine(to: b); ctx.strokePath()
        case .arrow:
            guard let a = shape.points.first, let b = shape.points.last else { return }
            drawArrow(from: a, to: b, lineWidth: shape.lineWidth, in: ctx)
        case .rectangle:
            ctx.stroke(shape.rect.insetBy(dx: shape.lineWidth / 2, dy: shape.lineWidth / 2))
        case .text:
            guard let origin = shape.points.first, !shape.text.isEmpty else { return }
            drawText(shape.text, at: origin, fontSize: shape.fontSize, color: shape.color, in: ctx)
        }
    }

    static func strokePolyline(_ points: [CGPoint], width: CGFloat, in ctx: CGContext) {
        guard let first = points.first else { return }
        if points.count == 1 {
            // A dot.
            let w = width
            ctx.fillEllipse(in: CGRect(x: first.x - w / 2, y: first.y - w / 2, width: w, height: w))
            return
        }
        ctx.move(to: first)
        if points.count == 2 {
            ctx.addLine(to: points[1])
        } else {
            // Quadratic smoothing through midpoints.
            for i in 1..<(points.count - 1) {
                let mid = CGPoint(x: (points[i].x + points[i + 1].x) / 2, y: (points[i].y + points[i + 1].y) / 2)
                ctx.addQuadCurve(to: mid, control: points[i])
            }
            ctx.addLine(to: points[points.count - 1])
        }
        ctx.strokePath()
    }

    static func drawArrow(from a: CGPoint, to b: CGPoint, lineWidth: CGFloat, in ctx: CGContext) {
        let angle = atan2(b.y - a.y, b.x - a.x)
        let headLength = max(16, lineWidth * 6)
        let headWidth = headLength * 0.8
        let length = hypot(b.x - a.x, b.y - a.y)
        let shaftEnd = length > headLength
            ? CGPoint(x: b.x - cos(angle) * headLength * 0.8, y: b.y - sin(angle) * headLength * 0.8)
            : a
        ctx.move(to: a); ctx.addLine(to: shaftEnd); ctx.strokePath()
        let base = CGPoint(x: b.x - cos(angle) * headLength, y: b.y - sin(angle) * headLength)
        let left = CGPoint(x: base.x + sin(angle) * headWidth / 2, y: base.y - cos(angle) * headWidth / 2)
        let right = CGPoint(x: base.x - sin(angle) * headWidth / 2, y: base.y + cos(angle) * headWidth / 2)
        ctx.move(to: b); ctx.addLine(to: left); ctx.addLine(to: right); ctx.closePath(); ctx.fillPath()
    }

    public static func textSize(_ text: String, fontSize: CGFloat) -> CGSize {
        let line = CTLineCreateWithAttributedString(attributedString(text, fontSize: fontSize, color: .black))
        var ascent: CGFloat = 0, descent: CGFloat = 0, leading: CGFloat = 0
        let width = CTLineGetTypographicBounds(line, &ascent, &descent, &leading)
        return CGSize(width: CGFloat(width), height: ascent + descent)
    }

    static func attributedString(_ text: String, fontSize: CGFloat, color: AnnotationColor) -> CFAttributedString {
        let font = CTFontCreateWithName("HelveticaNeue-Bold" as CFString, fontSize, nil)
        let attrs: [CFString: Any] = [kCTFontAttributeName: font, kCTForegroundColorAttributeName: color.cgColor]
        return CFAttributedStringCreate(nil, text as CFString, attrs as CFDictionary)
    }

    /// Draws `text` with its top-left corner at `origin` (y-up coordinates), one line per `\n`.
    static func drawText(_ text: String, at origin: CGPoint, fontSize: CGFloat, color: AnnotationColor, in ctx: CGContext) {
        ctx.saveGState()
        ctx.textMatrix = .identity
        var y = origin.y
        for lineText in text.split(separator: "\n", omittingEmptySubsequences: false) {
            let line = CTLineCreateWithAttributedString(attributedString(String(lineText), fontSize: fontSize, color: color))
            var ascent: CGFloat = 0, descent: CGFloat = 0, leading: CGFloat = 0
            _ = CTLineGetTypographicBounds(line, &ascent, &descent, &leading)
            // Subtle dark outline so text reads on any background.
            ctx.textPosition = CGPoint(x: origin.x, y: y - ascent)
            ctx.setTextDrawingMode(.stroke)
            ctx.setLineWidth(max(1, fontSize / 12))
            ctx.setStrokeColor(CGColor(gray: 0, alpha: 0.6))
            CTLineDraw(line, ctx)
            ctx.textPosition = CGPoint(x: origin.x, y: y - ascent)
            ctx.setTextDrawingMode(.fill)
            CTLineDraw(line, ctx)
            y -= ascent + descent + leading
        }
        ctx.restoreGState()
    }
}
