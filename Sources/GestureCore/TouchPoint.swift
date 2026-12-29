/// One touching finger in normalized trackpad coordinates.
///
/// `x` and `y` both run from 0 to 1 across the trackpad surface; `y` grows toward the
/// top edge, so a downward swipe makes `y` decrease. `id` follows a single finger for the
/// whole contact (`pathIndex` in the raw MultitouchSupport frame).
public struct TouchPoint: Equatable {
    public var id: Int32
    public var x: Float
    public var y: Float

    public init(id: Int32, x: Float, y: Float) {
        self.id = id
        self.x = x
        self.y = y
    }
}
