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

public enum TrackpadEdge: String, CaseIterable {
    case left, right, top, bottom

    /// Les bords gauche et droit se parcourent verticalement.
    public var isVertical: Bool { self == .left || self == .right }
}

public struct SliderConfig: Equatable {
    /// Largeur de la zone sensible, en fraction de la largeur du trackpad.
    public var edgeWidth = 0.07
    /// Hauteur de la zone sensible en haut et en bas.
    public var edgeHeight = 0.10
    /// Course minimale le long du bord avant que le curseur s'active.
    public var activationDistance = 0.04
    /// Écart au bord toléré avant d'abandonner le geste.
    public var maxDrift = 0.10
    /// Course correspondant à un cran.
    public var stepDistance = 0.05
    /// Délai pendant lequel un contact qui suit une frappe est ignoré (secondes).
    public var typingGrace = 0.5

    public init() {}
}

public enum SliderEvent: Equatable {
    case began(TrackpadEdge)
    /// Nombre de crans : positif vers le haut ou la droite.
    case step(TrackpadEdge, Int)
    case ended(TrackpadEdge)
}

/// Transforme les images successives du trackpad en événements de curseur.
public struct EdgeSlider {
    private enum State {
        case idle
        case candidate(id: Int32, edge: TrackpadEdge, startX: Double, startY: Double)
        case sliding(id: Int32, edge: TrackpadEdge, anchor: Double)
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
            if let edge = edge(at: touch), secondsSinceTyping >= config.typingGrace {
                state = .candidate(id: touch.id, edge: edge, startX: touch.x, startY: touch.y)
            } else {
                state = .rejected
            }
            return []

        case let .candidate(id, edge, startX, startY):
            let drift = edge.isVertical ? abs(touch.x - startX) : abs(touch.y - startY)
            if touch.id != id || drift > config.maxDrift {
                state = .rejected
                return []
            }
            let travel = edge.isVertical ? abs(touch.y - startY) : abs(touch.x - startX)
            if travel < config.activationDistance { return [] }
            state = .sliding(id: id, edge: edge, anchor: position(of: touch, along: edge))
            return [.began(edge)]

        case let .sliding(id, edge, anchor):
            if touch.id != id || distance(of: touch, from: edge) > width(of: edge) + config.maxDrift {
                return finish(then: .rejected)
            }
            let steps = Int((position(of: touch, along: edge) - anchor) / config.stepDistance)
            if steps == 0 { return [] }
            state = .sliding(id: id, edge: edge, anchor: anchor + Double(steps) * config.stepDistance)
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

    /// Dans un coin, les bords gauche et droit sont prioritaires.
    private func edge(at touch: Touch) -> TrackpadEdge? {
        TrackpadEdge.allCases.first { distance(of: touch, from: $0) <= width(of: $0) }
    }

    private func width(of edge: TrackpadEdge) -> Double {
        edge.isVertical ? config.edgeWidth : config.edgeHeight
    }

    private func distance(of touch: Touch, from edge: TrackpadEdge) -> Double {
        switch edge {
        case .left: return touch.x
        case .right: return 1 - touch.x
        case .top: return 1 - touch.y
        case .bottom: return touch.y
        }
    }

    private func position(of touch: Touch, along edge: TrackpadEdge) -> Double {
        edge.isVertical ? touch.y : touch.x
    }
}
