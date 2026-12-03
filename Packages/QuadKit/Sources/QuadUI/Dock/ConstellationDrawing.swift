import SwiftUI

/// Draws `ConstellationIcon` into a square of side `side`. The art follows `QuadNode/AppIcon.icon`: positions and
/// sizes are fractions of the tile body, which sits on the macOS icon grid (824 of 1024, centred).
struct ConstellationDrawing {
	let isWorking: Bool
	let time: TimeInterval?
	let side: CGFloat
	var seed: UInt64 = ConstellationNodeColors.launchSeed

	/// Node centres, clockwise from top left (slightly irregular, as in the icon).
	static let positions: [CGPoint] = [CGPoint(x: 26.0 / 92, y: 28.0 / 92), CGPoint(x: 66.0 / 92, y: 24.0 / 92), CGPoint(x: 64.0 / 92, y: 66.0 / 92), CGPoint(x: 28.0 / 92, y: 64.0 / 92)]
	static let radius: CGFloat = 7 / 92
	static let workingRadius: CGFloat = 8 / 92
	static let lineWidth: CGFloat = 3 / 92
	static let dash: CGFloat = 6 / 92
	static let pulsePeriod: TimeInterval = 1.4
	/// Dash travel per second, in body widths.
	static let dashSpeed: CGFloat = 24 / 92

	private var body: CGFloat { side * 824 / 1024 }
	private var origin: CGFloat { side * 100 / 1024 }

	private func point(_ index: Int) -> CGPoint {
		let unit = Self.positions[index]
		return CGPoint(x: origin + unit.x * body, y: origin + unit.y * body)
	}

	func draw(in context: GraphicsContext) {
		drawTile(in: context)
		for index in Self.positions.indices { drawEdge(from: index, to: (index + 1) % Self.positions.count, in: context) }
		let colors = (isWorking ? time : nil).map { ConstellationNodeColors.colors(at: $0, seed: seed) }
		for index in Self.positions.indices { drawNode(index, color: colors?[index], in: context) }
	}

	private func drawTile(in context: GraphicsContext) {
		let tile = Path(roundedRect: CGRect(x: origin, y: origin, width: body, height: body), cornerRadius: body * 0.225, style: .continuous)
		context.drawLayer { layer in
			layer.addFilter(.shadow(color: .black.opacity(0.3), radius: side * 0.012, y: side * 0.008))
			layer.fill(tile, with: .color(isWorking ? ConstellationPalette.workingBackground : ConstellationPalette.background))
		}
	}

	/// A plain edge, or flowing dashes while working.
	private func drawEdge(from first: Int, to second: Int, in context: GraphicsContext) {
		guard isWorking else {
			context.stroke(line(point(first), point(second)), with: .color(ConstellationPalette.edge), lineWidth: Self.lineWidth * body)
			return
		}
		let dash = Self.dash * body
		let phase = -CGFloat(time ?? 0) * Self.dashSpeed * body
		context.stroke(line(point(first), point(second)), with: .color(ConstellationPalette.working), style: StrokeStyle(lineWidth: Self.lineWidth * body, dash: [dash, dash], dashPhase: phase))
	}

	/// While working, each node pulses a quarter period after the one before it.
	private func drawNode(_ index: Int, color: Color?, in context: GraphicsContext) {
		var radius = (isWorking ? Self.workingRadius : Self.radius) * body
		if isWorking, let time {
			let cycle = (time / Self.pulsePeriod + Double(index) / Double(Self.positions.count)).truncatingRemainder(dividingBy: 1)
			let halo = radius * (1 + 0.9 * cycle)
			context.fill(circle(point(index), halo), with: .color((color ?? ConstellationPalette.working).opacity(0.5 * (1 - cycle))))
			radius *= 1 + 0.08 * sin(2 * .pi * cycle)
		}
		context.fill(circle(point(index), radius), with: .color(isWorking ? (color ?? ConstellationPalette.working) : ConstellationPalette.idle))
	}

	private func line(_ start: CGPoint, _ end: CGPoint) -> Path {
		Path { path in
			path.move(to: start)
			path.addLine(to: end)
		}
	}

	private func circle(_ center: CGPoint, _ radius: CGFloat) -> Path {
		Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2))
	}
}
