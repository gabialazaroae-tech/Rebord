import RebordCore

/// Ce qu'un bord du trackpad contrôle.
enum EdgeAction: String, CaseIterable, Identifiable {
    case volume, brightness, keyboardLight, microphone, seek, switchApp, none

    var id: String { rawValue }

    var title: String {
        switch self {
        case .volume: return "Volume"
        case .brightness: return "Luminosité"
        case .keyboardLight: return "Éclairage du clavier"
        case .microphone: return "Niveau du micro"
        case .seek: return "Avance / retour vidéo"
        case .switchApp: return "Changer d'app"
        case .none: return "Rien"
        }
    }

    var symbol: String {
        switch self {
        case .volume: return "speaker.wave.2.fill"
        case .brightness: return "sun.max.fill"
        case .keyboardLight: return "keyboard"
        case .microphone: return "mic.fill"
        case .seek: return "forward.fill"
        case .switchApp: return "square.on.square"
        case .none: return "nosign"
        }
    }

    static func defaultAction(for edge: TrackpadEdge) -> EdgeAction {
        switch edge {
        case .right: return .volume
        case .left: return .brightness
        case .top: return .seek
        case .bottom: return .keyboardLight
        }
    }
}
