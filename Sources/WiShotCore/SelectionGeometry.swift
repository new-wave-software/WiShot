import CoreGraphics

/// Pure geometry for the capture selection rectangle. Coordinates are y-up (AppKit/CoreGraphics).
public enum SelectionGeometry {
    public enum Handle: CaseIterable, Equatable {
        case topLeft, top, topRight, right, bottomRight, bottom, bottomLeft, left

        public func point(in rect: CGRect) -> CGPoint {
            switch self {
            case .topLeft: return CGPoint(x: rect.minX, y: rect.maxY)
            case .top: return CGPoint(x: rect.midX, y: rect.maxY)
            case .topRight: return CGPoint(x: rect.maxX, y: rect.maxY)
            case .right: return CGPoint(x: rect.maxX, y: rect.midY)
            case .bottomRight: return CGPoint(x: rect.maxX, y: rect.minY)
            case .bottom: return CGPoint(x: rect.midX, y: rect.minY)
            case .bottomLeft: return CGPoint(x: rect.minX, y: rect.minY)
            case .left: return CGPoint(x: rect.minX, y: rect.midY)
            }
        }

        var movesLeft: Bool { self == .topLeft || self == .left || self == .bottomLeft }
        var movesRight: Bool { self == .topRight || self == .right || self == .bottomRight }
        var movesTop: Bool { self == .topLeft || self == .top || self == .topRight }
        var movesBottom: Bool { self == .bottomLeft || self == .bottom || self == .bottomRight }
    }

    public enum Hit: Equatable {
        case outside
        case inside
        case handle(Handle)
    }

    public enum Direction: Equatable { case left, right, up, down }

    public static let minimumSize: CGFloat = 1

    /// Normalized rectangle between two drag points, clamped to `bounds`.
    public static func rect(from a: CGPoint, to b: CGPoint, in bounds: CGRect) -> CGRect {
        let a = clamp(a, to: bounds), b = clamp(b, to: bounds)
        let r = CGRect(x: min(a.x, b.x), y: min(a.y, b.y), width: abs(a.x - b.x), height: abs(a.y - b.y))
        return r.standardized
    }

    public static func hitTest(_ p: CGPoint, in rect: CGRect, tolerance: CGFloat) -> Hit {
        // Corners first so they win over edges.
        for h in [Handle.topLeft, .topRight, .bottomRight, .bottomLeft] where distance(p, h.point(in: rect)) <= tolerance {
            return .handle(h)
        }
        let nearLeft = abs(p.x - rect.minX) <= tolerance
        let nearRight = abs(p.x - rect.maxX) <= tolerance
        let nearTop = abs(p.y - rect.maxY) <= tolerance
        let nearBottom = abs(p.y - rect.minY) <= tolerance
        let withinX = p.x >= rect.minX - tolerance && p.x <= rect.maxX + tolerance
        let withinY = p.y >= rect.minY - tolerance && p.y <= rect.maxY + tolerance
        if nearTop && withinX { return .handle(.top) }
        if nearBottom && withinX { return .handle(.bottom) }
        if nearLeft && withinY { return .handle(.left) }
        if nearRight && withinY { return .handle(.right) }
        return rect.contains(p) ? .inside : .outside
    }

    public static func resize(_ rect: CGRect, handle: Handle, by d: CGVector, in bounds: CGRect) -> CGRect {
        var minX = rect.minX, maxX = rect.maxX, minY = rect.minY, maxY = rect.maxY
        if handle.movesLeft { minX += d.dx }
        if handle.movesRight { maxX += d.dx }
        if handle.movesBottom { minY += d.dy }
        if handle.movesTop { maxY += d.dy }
        let r = CGRect(x: min(minX, maxX), y: min(minY, maxY), width: abs(maxX - minX), height: abs(maxY - minY))
        return ensureMinimum(r.intersection(bounds).isNull ? r : r.intersection(bounds), in: bounds)
    }

    public static func move(_ rect: CGRect, by d: CGVector, in bounds: CGRect) -> CGRect {
        var r = rect.offsetBy(dx: d.dx, dy: d.dy)
        if r.minX < bounds.minX { r.origin.x = bounds.minX }
        if r.minY < bounds.minY { r.origin.y = bounds.minY }
        if r.maxX > bounds.maxX { r.origin.x = bounds.maxX - r.width }
        if r.maxY > bounds.maxY { r.origin.y = bounds.maxY - r.height }
        return r
    }

    /// Arrow keys: move the selection; with `resize` the right/left keys change the width
    /// and the up/down keys change the height.
    public static func nudge(_ rect: CGRect, direction: Direction, resize: Bool, step: CGFloat, in bounds: CGRect) -> CGRect {
        if !resize {
            let d: CGVector
            switch direction {
            case .left: d = CGVector(dx: -step, dy: 0)
            case .right: d = CGVector(dx: step, dy: 0)
            case .up: d = CGVector(dx: 0, dy: step)
            case .down: d = CGVector(dx: 0, dy: -step)
            }
            return move(rect, by: d, in: bounds)
        }
        var r = rect
        switch direction {
        case .right: r.size.width += step
        case .left: r.size.width = max(minimumSize, r.width - step)
        case .up: r.size.height += step
        case .down: r.size.height = max(minimumSize, r.height - step)
        }
        return ensureMinimum(r.intersection(bounds).isNull ? r : r.intersection(bounds), in: bounds)
    }

    public static func maximize(in bounds: CGRect) -> CGRect { bounds }

    // MARK: helpers

    static func clamp(_ p: CGPoint, to r: CGRect) -> CGPoint {
        CGPoint(x: min(max(p.x, r.minX), r.maxX), y: min(max(p.y, r.minY), r.maxY))
    }

    static func distance(_ a: CGPoint, _ b: CGPoint) -> CGFloat { hypot(a.x - b.x, a.y - b.y) }

    static func ensureMinimum(_ r: CGRect, in bounds: CGRect) -> CGRect {
        var r = r
        if r.width < minimumSize { r.size.width = minimumSize }
        if r.height < minimumSize { r.size.height = minimumSize }
        return move(r, by: .zero, in: bounds)
    }
}
