import SwiftUI

/// A rounded rectangle's outline without its bottom edge: the left side, the
/// top and the right side, ending where the bottom corners start to curve.
/// It marks the focused workspace group and leaves the bottom free for the
/// tiling line. The path is inset by half the line width, like
/// `strokeBorder`, so the stroke stays inside the group's frame.
struct OpenBottomOutlineShape: Shape {
    var cornerRadius: CGFloat
    var lineWidth: CGFloat

    func path(in rect: CGRect) -> Path {
        let box = rect.insetBy(dx: lineWidth / 2, dy: lineWidth / 2)
        let radius = min(cornerRadius, box.width / 2, box.height / 2)
        var path = Path()
        path.move(to: CGPoint(x: box.minX, y: box.maxY - radius))
        path.addLine(to: CGPoint(x: box.minX, y: box.minY + radius))
        path.addArc(
            tangent1End: CGPoint(x: box.minX, y: box.minY),
            tangent2End: CGPoint(x: box.minX + radius, y: box.minY),
            radius: radius
        )
        path.addLine(to: CGPoint(x: box.maxX - radius, y: box.minY))
        path.addArc(
            tangent1End: CGPoint(x: box.maxX, y: box.minY),
            tangent2End: CGPoint(x: box.maxX, y: box.minY + radius),
            radius: radius
        )
        path.addLine(to: CGPoint(x: box.maxX, y: box.maxY - radius))
        return path
    }
}
