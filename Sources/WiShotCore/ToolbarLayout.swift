import CoreGraphics

/// Where the tool rail goes relative to the selection.
public enum ToolbarLayout {
    /// Left of the selection, aligned with its top edge; else right of it; else inside its left edge.
    /// Always kept on screen. Coordinates are y-up, so the top edge is `maxY`.
    public static func rail(selection: CGRect, screen: CGRect, size: CGSize, gap: CGFloat) -> CGRect {
        let x: CGFloat
        if selection.minX - gap - size.width >= screen.minX {
            x = selection.minX - gap - size.width
        } else if selection.maxX + gap + size.width <= screen.maxX {
            x = selection.maxX + gap
        } else {
            x = selection.minX + gap
        }
        let rail = CGRect(x: x, y: selection.maxY - size.height, width: size.width, height: size.height)
        return clamp(rail, to: screen)
    }

    static func clamp(_ r: CGRect, to bounds: CGRect) -> CGRect {
        var r = r
        if r.maxX > bounds.maxX { r.origin.x = bounds.maxX - r.width }
        if r.minX < bounds.minX { r.origin.x = bounds.minX }
        if r.maxY > bounds.maxY { r.origin.y = bounds.maxY - r.height }
        if r.minY < bounds.minY { r.origin.y = bounds.minY }
        return r
    }
}
