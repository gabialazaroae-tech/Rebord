import AppKit
import RebordCore
import SwiftUI

@main
struct RebordApp: App {
    @StateObject private var model = AppModel()

    var body: some Scene {
        MenuBarExtra("Rebord", systemImage: "slider.vertical.3") {
            Toggle("Activé", isOn: $model.enabled)
            Divider()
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
            Button("Autoriser l'Accessibilité…") { model.requestAccessibility() }
            Button("Quitter") { NSApp.terminate(nil) }
        }
    }

    private func cornerPicker(_ title: String, _ corner: TrackpadCorner) -> some View {
        Picker(title, selection: Binding(
            get: { model.action(for: corner) },
            set: { model.set($0, for: corner) }
        )) {
            ForEach(CornerAction.allCases) { Text($0.title).tag($0) }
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
}

final class AppModel: ObservableObject {
    @Published var enabled = true
    @Published private var actions: [TrackpadEdge: EdgeAction] = [:]
    @Published var trackpadFound = false
    @Published private var cornerActions: [TrackpadCorner: CornerAction] = [:]
    private var corners = CornerTapDetector()

    private var slider = EdgeSlider()
    private let trackpads = Trackpads()
    private let freezer = CursorFreezer()
    private let indicator = Indicator()
    /// Action du geste en cours, figée au début du geste.
    private var current = EdgeAction.none
    /// Un cran = 1/16, comme les touches du clavier.
    private let increment: Float = 1.0 / 16

    init() {
        for edge in TrackpadEdge.allCases {
            let saved = UserDefaults.standard.string(forKey: "edge.\(edge.rawValue)")
            actions[edge] = saved.flatMap(EdgeAction.init(rawValue:)) ?? .defaultAction(for: edge)
        }
        for corner in TrackpadCorner.allCases {
            let saved = UserDefaults.standard.string(forKey: "corner.\(corner.rawValue)")
            cornerActions[corner] = saved.flatMap(CornerAction.init(rawValue:))
                ?? .defaultAction(for: corner)
        }
        start()
        freezer.install()
        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification, object: nil, queue: .main
        ) { [weak self] _ in self?.start() }
    }

    func action(for edge: TrackpadEdge) -> EdgeAction {
        actions[edge] ?? .none
    }

    func set(_ action: EdgeAction, for edge: TrackpadEdge) {
        actions[edge] = action
        UserDefaults.standard.set(action.rawValue, forKey: "edge.\(edge.rawValue)")
    }

    func action(for corner: TrackpadCorner) -> CornerAction {
        cornerActions[corner] ?? .none
    }

    func set(_ action: CornerAction, for corner: TrackpadCorner) {
        cornerActions[corner] = action
        UserDefaults.standard.set(action.rawValue, forKey: "corner.\(corner.rawValue)")
    }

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

        let clicking = CGEventSource.buttonState(.combinedSessionState, button: .left)
            || CGEventSource.buttonState(.combinedSessionState, button: .right)
        let tapped = corners.process(
            enabled ? touches : [], time: ProcessInfo.processInfo.systemUptime,
            secondsSinceTyping: sinceTyping, clicking: clicking)
        if enabled, let tapped, action(for: tapped) != .none {
            if let symbol = action(for: tapped).perform() {
                indicator.show(edge: .top, symbol: symbol, level: nil)
                indicator.hide()
            }
            haptic()
        }

        for event in slider.process(enabled ? touches : [], secondsSinceTyping: sinceTyping) {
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
        case .volume: return Volume.change(by: delta)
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
