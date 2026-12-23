import AppKit
import RebordCore
import SwiftUI

@main
struct RebordApp: App {
    @StateObject private var model = AppModel()

    var body: some Scene {
        MenuBarExtra("Rebord", systemImage: "slider.vertical.3") {
            Toggle("Activé", isOn: $model.enabled)
            Toggle("Inverser les bords", isOn: $model.swapped)
            Text(model.swapped ? "Gauche : volume · Droite : luminosité"
                               : "Gauche : luminosité · Droite : volume")
            if !model.trackpadFound {
                Text("Aucun trackpad détecté")
            }
            Divider()
            Button("Autoriser le blocage du pointeur…") { model.requestAccessibility() }
            Button("Quitter") { NSApp.terminate(nil) }
        }
    }
}

final class AppModel: ObservableObject {
    @Published var enabled = true
    @Published var swapped = UserDefaults.standard.bool(forKey: "swapped") {
        didSet { UserDefaults.standard.set(swapped, forKey: "swapped") }
    }
    @Published var trackpadFound = false

    private var slider = EdgeSlider()
    private let trackpads = Trackpads()
    private let freezer = CursorFreezer()
    /// Un cran = 1/16, comme les touches du clavier.
    private let increment: Float = 1.0 / 16

    init() {
        start()
        freezer.install()
        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification, object: nil, queue: .main
        ) { [weak self] _ in self?.start() }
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
        let sinceTyping = CGEventSource.secondsSinceLastEventType(
            .combinedSessionState, eventType: .keyDown)
        let events = slider.process(enabled ? touches : [], secondsSinceTyping: sinceTyping)
        for event in events {
            switch event {
            case .began:
                freezer.install()
                freezer.frozen = true
                haptic()
            case let .step(edge, steps):
                let delta = Float(steps) * increment
                if (edge == .right) != swapped {
                    Volume.change(by: delta)
                } else {
                    Brightness.change(by: delta)
                }
                haptic()
            case .ended:
                freezer.frozen = false
            }
        }
    }

    private func haptic() {
        NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
    }
}
