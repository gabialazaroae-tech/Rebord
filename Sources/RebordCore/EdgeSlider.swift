/// Un doigt posé sur le trackpad. Coordonnées de 0 à 1, origine en bas à gauche.
public struct Touch: Equatable {
    public let id: Int32
    public let x: Double
    public let y: Double

    public init(id: Int32, x: Double, y: Double) {
        self.id = id
        self.x = x
        self.y = y
    }
}

public enum Edge: Equatable {
    case left, right
}

public struct SliderConfig: Equatable {
    /// Largeur de la zone sensible, en fraction de la largeur du trackpad.
    public var edgeWidth = 0.07
    /// Course verticale minimale avant que le curseur s'active.
    public var activationDistance = 0.04
    /// Dérive horizontale tolérée avant d'abandonner le geste.
    public var maxDrift = 0.10
    /// Course verticale correspondant à un cran.
    public var stepDistance = 0.05
    /// Délai pendant lequel un contact qui suit une frappe est ignoré (secondes).
    public var typingGrace = 0.5

    public init() {}
}

public enum SliderEvent: Equatable {
    case began(Edge)
    /// Nombre de crans : positif vers le haut, négatif vers le bas.
    case step(Edge, Int)
    case ended(Edge)
}

/// Transforme les images successives du trackpad en événements de curseur.
public struct EdgeSlider {
    private enum State {
        case idle
        case candidate(id: Int32, edge: Edge, startX: Double, startY: Double)
        case sliding(id: Int32, edge: Edge, anchorY: Double)
        /// Geste refusé : on attend que tous les doigts soient levés.
        case rejected
    }

    public var config: SliderConfig
    private var state = State.idle

    public init(config: SliderConfig = SliderConfig()) {
        self.config = config
    }

    public var isSliding: Bool {
        if case .sliding = state { return true }
        return false
    }

    public mutating func process(_ touches: [Touch], secondsSinceTyping: Double) -> [SliderEvent] {
        if touches.isEmpty { return finish(then: .idle) }
        if touches.count > 1 { return finish(then: .rejected) }
        let touch = touches[0]

        switch state {
        case .idle:
            // Seul un doigt qui se pose directement sur un bord peut devenir un curseur.
            if let edge = edge(at: touch.x), secondsSinceTyping >= config.typingGrace {
                state = .candidate(id: touch.id, edge: edge, startX: touch.x, startY: touch.y)
            } else {
                state = .rejected
            }
            return []

        case let .candidate(id, edge, startX, startY):
            if touch.id != id || abs(touch.x - startX) > config.maxDrift {
                state = .rejected
                return []
            }
            if abs(touch.y - startY) < config.activationDistance { return [] }
            state = .sliding(id: id, edge: edge, anchorY: touch.y)
            return [.began(edge)]

        case let .sliding(id, edge, anchorY):
            if touch.id != id || self.edge(at: touch.x, slack: config.maxDrift) != edge {
                return finish(then: .rejected)
            }
            let steps = Int((touch.y - anchorY) / config.stepDistance)
            if steps == 0 { return [] }
            state = .sliding(id: id, edge: edge, anchorY: anchorY + Double(steps) * config.stepDistance)
            return [.step(edge, steps)]

        case .rejected:
            return []
        }
    }

    private mutating func finish(then next: State) -> [SliderEvent] {
        defer { state = next }
        if case let .sliding(_, edge, _) = state { return [.ended(edge)] }
        return []
    }

    private func edge(at x: Double, slack: Double = 0) -> Edge? {
        if x <= config.edgeWidth + slack { return .left }
        if x >= 1 - config.edgeWidth - slack { return .right }
        return nil
    }
}
