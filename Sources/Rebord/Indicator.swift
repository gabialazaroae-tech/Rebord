import AppKit
import RebordCore
import SwiftUI

/// Petite jauge affichée au bord de l'écran correspondant au bord du trackpad.
/// Elle ne prend jamais le focus et laisse passer les clics.
final class Indicator {
    private var panel: NSPanel?
    private var pendingHide: DispatchWorkItem?

    func show(edge: TrackpadEdge, symbol: String, level: Float?) {
        pendingHide?.cancel()
        let panel = self.panel ?? makePanel()
        self.panel = panel

        let size = edge.isVertical ? NSSize(width: 44, height: 220) : NSSize(width: 260, height: 44)
        panel.contentView = NSHostingView(rootView: Gauge(
            vertical: edge.isVertical, symbol: symbol, level: level.map { CGFloat($0) }))
        panel.setFrame(frame(for: edge, size: size), display: true)
        panel.alphaValue = 1
        panel.orderFrontRegardless()
    }

    func hide(after delay: TimeInterval = 0.8) {
        pendingHide?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.panel?.orderOut(nil) }
        pendingHide = work
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: work)
    }

    private func makePanel() -> NSPanel {
        let panel = NSPanel(
            contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered, defer: false)
        panel.level = .statusBar
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.ignoresMouseEvents = true
        panel.hidesOnDeactivate = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        return panel
    }

    private func frame(for edge: TrackpadEdge, size: NSSize) -> NSRect {
        let mouse = NSEvent.mouseLocation
        let screen = NSScreen.screens.first { $0.frame.contains(mouse) } ?? NSScreen.main
        let area = screen?.visibleFrame ?? .zero
        let margin: CGFloat = 12
        var origin = NSPoint(x: area.midX - size.width / 2, y: area.midY - size.height / 2)
        switch edge {
        case .left: origin.x = area.minX + margin
        case .right: origin.x = area.maxX - size.width - margin
        case .top: origin.y = area.maxY - size.height - margin
        case .bottom: origin.y = area.minY + margin
        }
        return NSRect(origin: origin, size: size)
    }
}

private struct Gauge: View {
    let vertical: Bool
    let symbol: String
    let level: CGFloat?

    var body: some View {
        Group {
            if vertical {
                VStack(spacing: 10) { bar; icon }.padding(.vertical, 14)
            } else {
                HStack(spacing: 10) { icon; bar }.padding(.horizontal, 14)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.ultraThinMaterial, in: Capsule())
    }

    private var icon: some View {
        Image(systemName: symbol).font(.system(size: 16)).frame(width: 24, height: 20)
    }

    @ViewBuilder private var bar: some View {
        if let level {
            GeometryReader { space in
                ZStack(alignment: vertical ? .bottom : .leading) {
                    Capsule().fill(Color.primary.opacity(0.18))
                    Capsule().fill(Color.primary)
                        .frame(
                            width: vertical ? nil : space.size.width * level,
                            height: vertical ? space.size.height * level : nil)
                }
            }
            .frame(width: vertical ? 6 : nil, height: vertical ? nil : 6)
        } else {
            // Pas de niveau à montrer (avance vidéo, changement d'app).
            Spacer()
        }
    }
}
