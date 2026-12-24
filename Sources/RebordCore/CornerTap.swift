public enum TrackpadCorner: String, CaseIterable {
    case topLeft, topRight, bottomLeft, bottomRight
}

/// Reconnaît un tap bref et immobile d'un seul doigt dans un coin.
public struct CornerTapDetector {
    public var cornerWidth = 0.12
    public var cornerHeight = 0.18
    /// Durée maximale du contact (secondes).
    public var maxDuration = 0.3
    /// Déplacement maximal pendant le contact.
    public var maxMove = 0.03
    public var typingGrace = 0.5

    private enum State {
        case idle
        case candidate(corner: TrackpadCorner, start: Touch, time: Double)
        /// On attend que tous les doigts soient levés.
        case rejected
    }

    private var state = State.idle

    public init() {}

    /// Renvoie le coin tapé au moment où le doigt se lève.
    public mutating func process(
        _ touches: [Touch], time: Double, secondsSinceTyping: Double, clicking: Bool
    ) -> TrackpadCorner? {
        if touches.isEmpty {
            defer { state = .idle }
            if case let .candidate(corner, _, began) = state, time - began <= maxDuration, !clicking {
                return corner
            }
            return nil
        }
        guard touches.count == 1, !clicking else {
            state = .rejected
            return nil
        }
        let touch = touches[0]

        switch state {
        case .idle:
            if let corner = corner(at: touch), secondsSinceTyping >= typingGrace {
                state = .candidate(corner: corner, start: touch, time: time)
            } else {
                state = .rejected
            }
        case let .candidate(_, start, began):
            if touch.id != start.id || time - began > maxDuration
                || abs(touch.x - start.x) > maxMove || abs(touch.y - start.y) > maxMove {
                state = .rejected
            }
        case .rejected:
            break
        }
        return nil
    }

    private func corner(at touch: Touch) -> TrackpadCorner? {
        let left = touch.x <= cornerWidth
        let right = touch.x >= 1 - cornerWidth
        let bottom = touch.y <= cornerHeight
        let top = touch.y >= 1 - cornerHeight
        if top && left { return .topLeft }
        if top && right { return .topRight }
        if bottom && left { return .bottomLeft }
        if bottom && right { return .bottomRight }
        return nil
    }
}
