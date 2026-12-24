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

/// L'app Raccourcis, pilotée par son outil en ligne de commande.
enum Shortcuts {
    private static let tool = URL(fileURLWithPath: "/usr/bin/shortcuts")

    static func run(_ name: String) {
        _ = try? Process.run(tool, arguments: ["run", name])
    }

    /// Lit la liste en arrière-plan et la remet sur le fil principal.
    static func list(_ completion: @escaping ([String]) -> Void) {
        DispatchQueue.global(qos: .userInitiated).async {
            let process = Process()
            let output = Pipe()
            process.executableURL = tool
            process.arguments = ["list"]
            process.standardOutput = output
            guard (try? process.run()) != nil else { return }
            let data = output.fileHandleForReading.readDataToEndOfFile()
            process.waitUntilExit()
            let names = String(decoding: data, as: UTF8.self)
                .split(separator: "\n").map(String.init).sorted()
            DispatchQueue.main.async { completion(names) }
        }
    }
}

/// Ce que déclenche un tap dans un coin du trackpad.
enum CornerAction: Hashable, RawRepresentable {
    case mute, muteMicrophone, playPause, missionControl, screenshot, lock, displaySleep, none
    /// Un raccourci de l'app Raccourcis, désigné par son nom.
    case shortcut(String)

    /// Les actions intégrées (sans les raccourcis de l'utilisateur).
    static let builtIn: [CornerAction] = [
        .mute, .muteMicrophone, .playPause, .missionControl, .screenshot, .lock, .displaySleep, .none,
    ]

    private static let shortcutPrefix = "shortcut:"

    init?(rawValue: String) {
        if rawValue.hasPrefix(Self.shortcutPrefix) {
            self = .shortcut(String(rawValue.dropFirst(Self.shortcutPrefix.count)))
        } else if let action = Self.builtIn.first(where: { $0.rawValue == rawValue }) {
            self = action
        } else {
            return nil
        }
    }

    var rawValue: String {
        switch self {
        case .mute: return "mute"
        case .muteMicrophone: return "muteMicrophone"
        case .playPause: return "playPause"
        case .missionControl: return "missionControl"
        case .screenshot: return "screenshot"
        case .lock: return "lock"
        case .displaySleep: return "displaySleep"
        case .none: return "none"
        case let .shortcut(name): return Self.shortcutPrefix + name
        }
    }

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
        case let .shortcut(name): return "Raccourci : \(name)"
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
        case let .shortcut(name):
            Shortcuts.run(name)
        }
        return nil
    }

    private func open(_ path: String) {
        NSWorkspace.shared.openApplication(
            at: URL(fileURLWithPath: path), configuration: NSWorkspace.OpenConfiguration())
    }
}
