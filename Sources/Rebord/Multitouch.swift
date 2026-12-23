import Foundation
import RebordCore

// MultitouchSupport est un framework privé d'Apple : il n'a pas d'en-têtes et peut
// changer avec une mise à jour de macOS. On le charge donc à l'exécution.

private typealias ContactCallback = @convention(c) (
    UnsafeMutableRawPointer?, UnsafeMutableRawPointer?, Int32, Double, Int32
) -> Int32
private typealias CreateList = @convention(c) () -> Unmanaged<CFMutableArray>?
private typealias Register = @convention(c) (UnsafeMutableRawPointer, ContactCallback) -> Void
private typealias Start = @convention(c) (UnsafeMutableRawPointer, Int32) -> Void
private typealias Stop = @convention(c) (UnsafeMutableRawPointer) -> Void

/// Disposition mémoire d'un contact (issue de la rétro-ingénierie communautaire).
private enum ContactLayout {
    static let stride = 96
    static let identifier = 16
    static let state = 20
    static let x = 32
    static let y = 36
}

private var frameHandler: (([Touch]) -> Void)?

private let contactCallback: ContactCallback = { _, data, count, _, _ in
    var touches: [Touch] = []
    if let data {
        for index in 0..<Int(count) {
            let contact = data + index * ContactLayout.stride
            let state = contact.load(fromByteOffset: ContactLayout.state, as: Int32.self)
            // 3 = le doigt se pose, 4 = le doigt est posé.
            guard state == 3 || state == 4 else { continue }
            touches.append(Touch(
                id: contact.load(fromByteOffset: ContactLayout.identifier, as: Int32.self),
                x: Double(contact.load(fromByteOffset: ContactLayout.x, as: Float.self)),
                y: Double(contact.load(fromByteOffset: ContactLayout.y, as: Float.self))
            ))
        }
    }
    DispatchQueue.main.async { frameHandler?(touches) }
    return 0
}

final class Trackpads {
    private var devices: CFMutableArray?
    private let handle = dlopen(
        "/System/Library/PrivateFrameworks/MultitouchSupport.framework/MultitouchSupport", RTLD_NOW)

    private func symbol<T>(_ name: String, as type: T.Type) -> T? {
        guard let handle, let pointer = dlsym(handle, name) else { return nil }
        return unsafeBitCast(pointer, to: type)
    }

    /// Renvoie `false` si aucun trackpad n'a pu être ouvert.
    @discardableResult
    func start(onFrame: @escaping ([Touch]) -> Void) -> Bool {
        stop()
        frameHandler = onFrame
        guard let createList = symbol("MTDeviceCreateList", as: CreateList.self),
              let register = symbol("MTRegisterContactFrameCallback", as: Register.self),
              let startDevice = symbol("MTDeviceStart", as: Start.self),
              let list = createList()?.takeRetainedValue()
        else { return false }
        devices = list
        forEachDevice(list) { device in
            register(device, contactCallback)
            startDevice(device, 0)
        }
        return CFArrayGetCount(list) > 0
    }

    func stop() {
        guard let devices, let stopDevice = symbol("MTDeviceStop", as: Stop.self) else { return }
        forEachDevice(devices) { stopDevice($0) }
        self.devices = nil
    }

    private func forEachDevice(_ list: CFMutableArray, _ body: (UnsafeMutableRawPointer) -> Void) {
        for index in 0..<CFArrayGetCount(list) {
            if let device = CFArrayGetValueAtIndex(list, index) {
                body(UnsafeMutableRawPointer(mutating: device))
            }
        }
    }
}
