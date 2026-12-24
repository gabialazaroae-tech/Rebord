import AppKit
import RebordCore

/// Verrouillage via le framework privé « login » : indépendant de la disposition du clavier.
enum ScreenLock {
    private typealias Lock = @convention(c) () -> Int32

    static func lock() {
        guard let handle = dlopen("/System/Library/PrivateFrameworks/login.framework/login", RTLD_NOW),
              let symbol = dlsym(handle, "SACLockScreenImmediate")
        else { return }
        _ = unsafeBitCast(symbol, to: Lock.self)()
    }
}

/// Ce que déclenche un tap dans un coin du trackpad.
enum CornerAction: String, CaseIterable, Identifiable {
    case mute, muteMicrophone, playPause, missionControl, screenshot, lock, displaySleep, none

    var id: String { rawValue }

    var title: String {
        switch self {
        case .mute: return "Couper le son"
        case .muteMicrophone: return "Couper le micro"
        case .playPause: return "Lecture / pause"
        case .missionControl: return "Mission Control"
        case .screenshot: return "Capture d'écran"
        case .lock: return "Verrouiller"
        case .displaySleep: return "Éteindre l'écran"
        case .none: return "Rien"
        }
    }

    static func defaultAction(for corner: TrackpadCorner) -> CornerAction {
        switch corner {
        case .topLeft: return .missionControl
        case .topRight: return .mute
        case .bottomLeft: return .lock
        case .bottomRight: return .screenshot
        }
    }

    /// Exécute l'action. Renvoie un symbole à afficher quand rien d'autre ne le signale.
    func perform() -> String? {
        switch self {
        case .mute:
            return Volume.toggleMute().map { $0 ? "speaker.slash.fill" : "speaker.wave.2.fill" }
        case .muteMicrophone:
            return Volume.toggleMicrophoneMute().map { $0 ? "mic.slash.fill" : "mic.fill" }
        case .playPause:
            Keys.playPause()
            return "playpause.fill"
        case .missionControl:
            open("/System/Applications/Mission Control.app")
        case .screenshot:
            open("/System/Applications/Utilities/Screenshot.app")
        case .lock:
            ScreenLock.lock()
        case .displaySleep:
            _ = try? Process.run(URL(fileURLWithPath: "/usr/bin/pmset"), arguments: ["displaysleepnow"])
        case .none:
            break
        }
        return nil
    }

    private func open(_ path: String) {
        NSWorkspace.shared.openApplication(
            at: URL(fileURLWithPath: path), configuration: NSWorkspace.OpenConfiguration())
    }
}
