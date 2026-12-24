import AppKit
import AudioToolbox
import CoreAudio
import CoreGraphics
import Foundation
import RebordCore

/// Volume de la sortie et niveau du micro (API publique CoreAudio).
/// Les fonctions renvoient le nouveau niveau, ou `nil` si le réglage est impossible.
enum Volume {
    /// `headphoneCeiling` ne s'applique que si un casque est branché.
    static func change(by delta: Float, headphoneCeiling: Float? = nil) -> Float? {
        adjust(delta, scope: kAudioDevicePropertyScopeOutput,
               device: kAudioHardwarePropertyDefaultOutputDevice,
               ceiling: headphonesConnected() ? headphoneCeiling : nil)
    }

    /// Casque sur la prise jack, ou sortie Bluetooth (une enceinte Bluetooth compte aussi).
    /// Les casques USB ne sont pas reconnus.
    private static func headphonesConnected() -> Bool {
        guard let device = defaultDevice(kAudioHardwarePropertyDefaultOutputDevice) else { return false }
        let scope = kAudioDevicePropertyScopeOutput
        let transport = number(kAudioDevicePropertyTransportType, scope, of: device)
        if transport == kAudioDeviceTransportTypeBluetooth
            || transport == kAudioDeviceTransportTypeBluetoothLE { return true }
        guard transport == kAudioDeviceTransportTypeBuiltIn else { return false }
        // 'hdpn' sur les anciens Mac ; les récents exposent un périphérique séparé.
        if number(kAudioDevicePropertyDataSource, scope, of: device) == 0x6864_706E { return true }
        return text(kAudioDevicePropertyDeviceUID, of: device)?.contains("Headphone") ?? false
    }

    private static func number(
        _ selector: AudioObjectPropertySelector, _ scope: AudioObjectPropertyScope, of device: AudioDeviceID
    ) -> UInt32? {
        var address = property(selector, scope)
        var value: UInt32 = 0
        var size = UInt32(MemoryLayout<UInt32>.size)
        return AudioObjectGetPropertyData(device, &address, 0, nil, &size, &value) == noErr ? value : nil
    }

    private static func text(_ selector: AudioObjectPropertySelector, of device: AudioDeviceID) -> String? {
        var address = property(selector, kAudioObjectPropertyScopeGlobal)
        var value: Unmanaged<CFString>?
        var size = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
        guard AudioObjectGetPropertyData(device, &address, 0, nil, &size, &value) == noErr else { return nil }
        return value?.takeRetainedValue() as String?
    }

    static func changeMicrophone(by delta: Float) -> Float? {
        adjust(delta, scope: kAudioDevicePropertyScopeInput,
               device: kAudioHardwarePropertyDefaultInputDevice)
    }

    /// Bascule le mode muet. Renvoie `true` si le son est maintenant coupé.
    static func toggleMute() -> Bool? {
        toggle(scope: kAudioDevicePropertyScopeOutput,
               device: kAudioHardwarePropertyDefaultOutputDevice)
    }

    static func toggleMicrophoneMute() -> Bool? {
        toggle(scope: kAudioDevicePropertyScopeInput,
               device: kAudioHardwarePropertyDefaultInputDevice)
    }

    private static func toggle(
        scope: AudioObjectPropertyScope, device selector: AudioObjectPropertySelector
    ) -> Bool? {
        guard let device = defaultDevice(selector) else { return nil }
        var mute = property(kAudioDevicePropertyMute, scope)
        var value: UInt32 = 0
        var size = UInt32(MemoryLayout<UInt32>.size)
        guard AudioObjectGetPropertyData(device, &mute, 0, nil, &size, &value) == noErr else { return nil }
        value = value == 0 ? 1 : 0
        guard AudioObjectSetPropertyData(device, &mute, 0, nil, size, &value) == noErr else { return nil }
        return value == 1
    }

    private static func adjust(
        _ delta: Float, scope: AudioObjectPropertyScope, device selector: AudioObjectPropertySelector,
        ceiling: Float? = nil
    ) -> Float? {
        guard let device = defaultDevice(selector) else { return nil }
        var address = property(kAudioHardwareServiceDeviceProperty_VirtualMainVolume, scope)
        var value: Float32 = 0
        var size = UInt32(MemoryLayout<Float32>.size)
        guard AudioObjectGetPropertyData(device, &address, 0, nil, &size, &value) == noErr else { return nil }
        if delta == 0 { return value }
        value = limitedVolume(current: value, delta: delta, ceiling: ceiling)
        guard AudioObjectSetPropertyData(device, &address, 0, nil, size, &value) == noErr else { return nil }

        // Monter le niveau enlève le mode muet, comme les touches du clavier.
        if delta > 0 {
            var mute = property(kAudioDevicePropertyMute, scope)
            var off: UInt32 = 0
            AudioObjectSetPropertyData(device, &mute, 0, nil, UInt32(MemoryLayout<UInt32>.size), &off)
        }
        return value
    }

    private static func property(
        _ selector: AudioObjectPropertySelector, _ scope: AudioObjectPropertyScope
    ) -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(
            mSelector: selector, mScope: scope, mElement: kAudioObjectPropertyElementMain)
    }

    private static func defaultDevice(_ selector: AudioObjectPropertySelector) -> AudioDeviceID? {
        var address = property(selector, kAudioObjectPropertyScopeGlobal)
        var device = AudioDeviceID(0)
        var size = UInt32(MemoryLayout<AudioDeviceID>.size)
        let status = AudioObjectGetPropertyData(
            AudioObjectID(kAudioObjectSystemObject), &address, 0, nil, &size, &device)
        return status == noErr && device != 0 ? device : nil
    }
}

/// Luminosité de l'écran intégré, via le framework privé DisplayServices.
enum Brightness {
    private typealias Get = @convention(c) (CGDirectDisplayID, UnsafeMutablePointer<Float>) -> Int32
    private typealias Set = @convention(c) (CGDirectDisplayID, Float) -> Int32

    private static let handle = dlopen(
        "/System/Library/PrivateFrameworks/DisplayServices.framework/DisplayServices", RTLD_NOW)

    static func change(by delta: Float) -> Float? {
        guard let handle,
              let getPointer = dlsym(handle, "DisplayServicesGetBrightness"),
              let setPointer = dlsym(handle, "DisplayServicesSetBrightness")
        else { return nil }
        let get = unsafeBitCast(getPointer, to: Get.self)
        let set = unsafeBitCast(setPointer, to: Set.self)
        let display = builtInDisplay()
        var value: Float = 0
        guard get(display, &value) == 0 else { return nil }
        if delta == 0 { return value }
        let next = min(max(value + delta, 0), 1)
        return set(display, next) == 0 ? next : nil
    }

    private static func builtInDisplay() -> CGDirectDisplayID {
        var displays = [CGDirectDisplayID](repeating: 0, count: 8)
        var count: UInt32 = 0
        CGGetOnlineDisplayList(8, &displays, &count)
        return displays.prefix(Int(count)).first { CGDisplayIsBuiltin($0) != 0 } ?? CGMainDisplayID()
    }
}

/// Rétroéclairage du clavier, via le framework privé CoreBrightness.
enum KeyboardLight {
    private typealias Get = @convention(c) (AnyObject, Selector, UInt64) -> Float
    private typealias Set = @convention(c) (AnyObject, Selector, Float, UInt64) -> Bool

    private static let client: NSObject? = {
        _ = dlopen("/System/Library/PrivateFrameworks/CoreBrightness.framework/CoreBrightness", RTLD_NOW)
        return (NSClassFromString("KeyboardBrightnessClient") as? NSObject.Type)?.init()
    }()

    static func change(by delta: Float) -> Float? {
        let getSelector = NSSelectorFromString("brightnessForKeyboard:")
        let setSelector = NSSelectorFromString("setBrightness:forKeyboard:")
        guard let client, client.responds(to: getSelector), client.responds(to: setSelector)
        else { return nil }
        let get = unsafeBitCast(client.method(for: getSelector), to: Get.self)
        let set = unsafeBitCast(client.method(for: setSelector), to: Set.self)
        let keyboard = keyboardID(client)
        let value = get(client, getSelector, keyboard)
        if delta == 0 { return value }
        let next = min(max(value + delta, 0), 1)
        return set(client, setSelector, next, keyboard) ? next : nil
    }

    private static func keyboardID(_ client: NSObject) -> UInt64 {
        let selector = NSSelectorFromString("copyKeyboardBacklightIDs")
        guard client.responds(to: selector),
              let ids = client.perform(selector)?.takeRetainedValue() as? [NSNumber],
              let first = ids.first
        else { return 1 }
        return first.uint64Value
    }
}

/// Frappes simulées (avance dans les vidéos, changement d'app). Demande l'Accessibilité.
enum Keys {
    static let leftArrow: CGKeyCode = 123
    static let rightArrow: CGKeyCode = 124
    static let tab: CGKeyCode = 48
    static let command: CGKeyCode = 55

    /// Date de la dernière frappe simulée, pour ne pas la confondre avec une vraie frappe.
    private(set) static var lastPost = Date.distantPast

    static func post(_ key: CGKeyCode, down: Bool, flags: CGEventFlags = []) {
        let event = CGEvent(keyboardEventSource: nil, virtualKey: key, keyDown: down)
        event?.flags = flags
        event?.post(tap: .cghidEventTap)
        lastPost = Date()
    }

    /// Touche multimédia « lecture / pause » du clavier.
    static func playPause() {
        let playKey = 16  // NX_KEYTYPE_PLAY
        for state in [0x0A, 0x0B] {  // enfoncée, relâchée
            let event = NSEvent.otherEvent(
                with: .systemDefined, location: .zero,
                modifierFlags: NSEvent.ModifierFlags(rawValue: UInt(state << 8)),
                timestamp: 0, windowNumber: 0, context: nil, subtype: 8,
                data1: (playKey << 16) | (state << 8), data2: -1)
            event?.cgEvent?.post(tap: .cghidEventTap)
        }
    }

    static func tap(_ key: CGKeyCode, flags: CGEventFlags = []) {
        post(key, down: true, flags: flags)
        post(key, down: false, flags: flags)
    }
}
