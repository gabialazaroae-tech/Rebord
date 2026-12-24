import AppKit
import RebordCore
import ServiceManagement
import SwiftUI

@main
struct RebordApp: App {
    @StateObject private var model = AppModel()

    var body: some Scene {
        MenuBarExtra("Rebord", systemImage: "slider.vertical.3") {
            Toggle("Activé", isOn: $model.enabled)
            appMenu
            Divider()
            Text(model.editingTitle)
            picker("Bord droit", .right)
            picker("Bord gauche", .left)
            picker("Bord haut", .top)
            picker("Bord bas", .bottom)
            Divider()
            cornerPicker("Coin haut gauche", .topLeft)
            cornerPicker("Coin haut droit", .topRight)
            cornerPicker("Coin bas gauche", .bottomLeft)
            cornerPicker("Coin bas droit", .bottomRight)
            if !model.trackpadFound {
                Text("Aucun trackpad détecté")
            }
            Divider()
            Picker("Plafond de volume au casque", selection: $model.headphoneCeiling) {
                Text("Aucun").tag(0)
                ForEach([50, 70, 85], id: \.self) { Text("\($0) %").tag($0) }
            }
            Toggle("Ouvrir au démarrage", isOn: Binding(
                get: { model.launchAtLogin },
                set: { model.setLaunchAtLogin($0) }
            ))
            Button("Actualiser les raccourcis") { model.reloadShortcuts() }
            Button("Autoriser l'Accessibilité…") { model.requestAccessibility() }
            Button("Quitter") { NSApp.terminate(nil) }
        }
    }

    @ViewBuilder private var appMenu: some View {
        if let app = model.frontApp {
            Picker("Dans \(app.name)", selection: Binding(
                get: { model.mode(for: app.id) },
                set: { model.set($0, for: app) }
            )) {
                ForEach(AppMode.allCases) { Text($0.title).tag($0) }
            }
        }
        if !model.profiles.apps.isEmpty {
            Menu("Applications personnalisées") {
                ForEach(model.profiles.apps.sorted { $0.value.name < $1.value.name }, id: \.key) { entry in
                    Button("Oublier \(entry.value.name)") { model.forget(entry.key) }
                }
            }
        }
    }

    private func picker(_ title: String, _ edge: TrackpadEdge) -> some View {
        Picker(title, selection: Binding(
            get: { model.action(for: edge) },
            set: { model.set($0, for: edge) }
        )) {
            ForEach(EdgeAction.allCases) { Text($0.title).tag($0) }
        }
    }

    private func cornerPicker(_ title: String, _ corner: TrackpadCorner) -> some View {
        Picker(title, selection: Binding(
            get: { model.action(for: corner) },
            set: { model.set($0, for: corner) }
        )) {
            ForEach(CornerAction.builtIn, id: \.self) { Text($0.title).tag($0) }
            ForEach(model.shortcutChoices(including: model.action(for: corner)), id: \.self) {
                Text(CornerAction.shortcut($0).title).tag(CornerAction.shortcut($0))
            }
        }
    }
}

struct FrontApp: Equatable {
    let id: String
    let name: String
}

/// Comment Rebord se comporte dans une application donnée.
enum AppMode: String, CaseIterable, Identifiable {
    case general, custom, disabled

    var id: String { rawValue }

    var title: String {
        switch self {
        case .general: return "Réglages généraux"
        case .custom: return "Réglages propres à cette app"
        case .disabled: return "Désactivé"
        }
    }
}

final class AppModel: ObservableObject {
    @Published var enabled = true
    @Published var trackpadFound = false
    @Published private(set) var frontApp: FrontApp?
    @Published private(set) var profiles = AppModel.loadProfiles() {
        didSet { UserDefaults.standard.set(try? JSONEncoder().encode(profiles), forKey: "profiles") }
    }

    /// Plafond en pourcentage ; 0 = aucun.
    @Published var headphoneCeiling = UserDefaults.standard.integer(forKey: "headphoneCeiling") {
        didSet { UserDefaults.standard.set(headphoneCeiling, forKey: "headphoneCeiling") }
    }
    @Published private(set) var launchAtLogin = SMAppService.mainApp.status == .enabled
    @Published private var shortcuts: [String] = []

    private var slider = EdgeSlider()
    private var corners = CornerTapDetector()
    private let trackpads = Trackpads()
    private let freezer = CursorFreezer()
    private let indicator = Indicator()
    /// Action du geste en cours, figée au début du geste.
    private var current = EdgeAction.none
    /// Un cran = 1/16, comme les touches du clavier.
    private let increment: Float = 1.0 / 16

    init() {
        start()
        freezer.install()
        reloadShortcuts()
        note(NSWorkspace.shared.frontmostApplication)
        let center = NSWorkspace.shared.notificationCenter
        center.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main
        ) { [weak self] notification in
            self?.note(notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication)
        }
        center.addObserver(
            forName: NSWorkspace.didWakeNotification, object: nil, queue: .main
        ) { [weak self] _ in self?.start() }
    }

    // MARK: Réglages

    var editingTitle: String {
        if let app = frontApp, mode(for: app.id) == .custom { return "Réglages de \(app.name)" }
        return "Réglages généraux"
    }

    func mode(for app: String) -> AppMode {
        guard let profile = profiles.apps[app] else { return .general }
        return profile.layout == nil ? .disabled : .custom
    }

    func set(_ mode: AppMode, for app: FrontApp) {
        guard mode != self.mode(for: app.id) else { return }
        switch mode {
        case .general: forget(app.id)
        case .custom: profiles.apps[app.id] = AppProfile(name: app.name, layout: profiles.general)
        case .disabled: profiles.apps[app.id] = AppProfile(name: app.name, layout: nil)
        }
    }

    func forget(_ app: String) {
        profiles.apps[app] = nil
    }

    func action(for edge: TrackpadEdge) -> EdgeAction {
        profiles.layout(for: frontApp?.id).edges[edge.rawValue]
            .flatMap(EdgeAction.init(rawValue:)) ?? .defaultAction(for: edge)
    }

    func action(for corner: TrackpadCorner) -> CornerAction {
        profiles.layout(for: frontApp?.id).corners[corner.rawValue]
            .flatMap(CornerAction.init(rawValue:)) ?? .defaultAction(for: corner)
    }

    func set(_ action: EdgeAction, for edge: TrackpadEdge) {
        profiles.edit(for: frontApp?.id) { $0.edges[edge.rawValue] = action.rawValue }
    }

    func set(_ action: CornerAction, for corner: TrackpadCorner) {
        profiles.edit(for: frontApp?.id) { $0.corners[corner.rawValue] = action.rawValue }
    }

    private static func loadProfiles() -> Profiles {
        let defaults = UserDefaults.standard
        if let data = defaults.data(forKey: "profiles"),
           let saved = try? JSONDecoder().decode(Profiles.self, from: data) {
            return saved
        }
        // Reprend les réglages des versions précédentes.
        var general = Layout()
        for edge in TrackpadEdge.allCases {
            general.edges[edge.rawValue] = defaults.string(forKey: "edge.\(edge.rawValue)")
        }
        for corner in TrackpadCorner.allCases {
            general.corners[corner.rawValue] = defaults.string(forKey: "corner.\(corner.rawValue)")
        }
        return Profiles(general: general)
    }

    private func note(_ application: NSRunningApplication?) {
        // Rebord lui-même ne compte pas : le menu doit parler de l'app qu'on utilisait.
        guard let application, application.processIdentifier != ProcessInfo.processInfo.processIdentifier,
              let id = application.bundleIdentifier
        else { return }
        frontApp = FrontApp(id: id, name: application.localizedName ?? id)
    }

    func setLaunchAtLogin(_ wanted: Bool) {
        do {
            if wanted {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            NSLog("Rebord : ouverture au démarrage impossible : \(error)")
        }
        // macOS peut demander une validation dans les Réglages.
        if SMAppService.mainApp.status == .requiresApproval {
            SMAppService.openSystemSettingsLoginItems()
        }
        launchAtLogin = SMAppService.mainApp.status == .enabled
    }

    func reloadShortcuts() {
        Shortcuts.list { [weak self] in self?.shortcuts = $0 }
    }

    /// La liste des raccourcis, plus celui déjà choisi même s'il n'a pas encore été relu.
    func shortcutChoices(including action: CornerAction) -> [String] {
        if case let .shortcut(name) = action, !shortcuts.contains(name) { return shortcuts + [name] }
        return shortcuts
    }

    // MARK: Gestes

    func requestAccessibility() {
        let prompt = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
        _ = AXIsProcessTrustedWithOptions([prompt: true] as CFDictionary)
        freezer.install()
    }

    private func start() {
        trackpadFound = trackpads.start { [weak self] touches in self?.handle(touches) }
    }

    private func handle(_ touches: [Touch]) {
        var sinceTyping = CGEventSource.secondsSinceLastEventType(
            .combinedSessionState, eventType: .keyDown)
        // La dernière « frappe » vient de nous : elle ne doit pas bloquer le geste suivant.
        if sinceTyping >= Date().timeIntervalSince(Keys.lastPost) - 0.05 { sinceTyping = .infinity }

        // Un geste commencé se termine même si l'application au premier plan change.
        let active = enabled && (slider.isSliding || !profiles.isDisabled(in: frontApp?.id))
        let frame = active ? touches : []

        let clicking = CGEventSource.buttonState(.combinedSessionState, button: .left)
            || CGEventSource.buttonState(.combinedSessionState, button: .right)
        let tapped = corners.process(
            frame, time: ProcessInfo.processInfo.systemUptime,
            secondsSinceTyping: sinceTyping, clicking: clicking)
        if active, let tapped, action(for: tapped) != .none {
            if let symbol = action(for: tapped).perform() {
                indicator.show(edge: .top, symbol: symbol, level: nil)
                indicator.hide()
            }
            haptic()
        }

        for event in slider.process(frame, secondsSinceTyping: sinceTyping) {
            switch event {
            case let .began(edge):
                current = action(for: edge)
                if current == .none { break }
                freezer.install()
                freezer.frozen = true
                if current == .switchApp { Keys.post(Keys.command, down: true, flags: .maskCommand) }
                indicator.show(edge: edge, symbol: current.symbol, level: apply(0))
                haptic()
            case let .step(edge, steps):
                if current == .none { break }
                let level = apply(steps)
                var symbol = current.symbol
                if current == .seek && steps < 0 { symbol = "backward.fill" }
                indicator.show(edge: edge, symbol: symbol, level: level)
                haptic()
            case .ended:
                if current == .switchApp { Keys.post(Keys.command, down: false) }
                current = .none
                freezer.frozen = false
                indicator.hide()
            }
        }
    }

    /// Applique `steps` crans à l'action en cours (0 = lire le niveau actuel).
    private func apply(_ steps: Int) -> Float? {
        let delta = Float(steps) * increment
        switch current {
        case .volume:
            let ceiling = headphoneCeiling > 0 ? Float(headphoneCeiling) / 100 : nil
            return Volume.change(by: delta, headphoneCeiling: ceiling)
        case .brightness: return Brightness.change(by: delta)
        case .keyboardLight: return KeyboardLight.change(by: delta)
        case .microphone: return Volume.changeMicrophone(by: delta)
        case .seek:
            for _ in 0..<abs(steps) { Keys.tap(steps > 0 ? Keys.rightArrow : Keys.leftArrow) }
        case .switchApp:
            let flags: CGEventFlags = steps > 0 ? .maskCommand : [.maskCommand, .maskShift]
            for _ in 0..<abs(steps) { Keys.tap(Keys.tab, flags: flags) }
        case .none: break
        }
        return nil
    }

    private func haptic() {
        NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
    }
}
