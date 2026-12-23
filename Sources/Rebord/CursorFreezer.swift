import ApplicationServices

/// Bloque le pointeur et le défilement pendant qu'un doigt sert de curseur.
/// Nécessite l'autorisation Accessibilité ; sans elle, le pointeur bouge simplement.
final class CursorFreezer {
    var frozen = false
    private var tap: CFMachPort?

    func install() {
        guard tap == nil, AXIsProcessTrusted() else { return }
        let types: [CGEventType] = [.mouseMoved, .scrollWheel]
        let mask = types.reduce(CGEventMask(0)) { $0 | (CGEventMask(1) << $1.rawValue) }
        let callback: CGEventTapCallBack = { _, type, event, context in
            let freezer = Unmanaged<CursorFreezer>.fromOpaque(context!).takeUnretainedValue()
            // macOS coupe un tap trop lent : on le réactive.
            if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
                if let tap = freezer.tap { CGEvent.tapEnable(tap: tap, enable: true) }
                return Unmanaged.passUnretained(event)
            }
            return freezer.frozen ? nil : Unmanaged.passUnretained(event)
        }
        guard let port = CGEvent.tapCreate(
            tap: .cgSessionEventTap, place: .headInsertEventTap, options: .defaultTap,
            eventsOfInterest: mask, callback: callback,
            userInfo: Unmanaged.passUnretained(self).toOpaque())
        else { return }
        tap = port
        let source = CFMachPortCreateRunLoopSource(nil, port, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
    }
}
