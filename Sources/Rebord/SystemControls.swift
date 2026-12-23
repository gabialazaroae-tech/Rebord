import AudioToolbox
import CoreAudio
import CoreGraphics
import Foundation

/// Volume de la sortie audio par défaut (API publique CoreAudio).
enum Volume {
    static func change(by delta: Float) {
        guard let device = defaultOutput() else { return }
        var address = property(kAudioHardwareServiceDeviceProperty_VirtualMainVolume)
        var value: Float32 = 0
        var size = UInt32(MemoryLayout<Float32>.size)
        guard AudioObjectGetPropertyData(device, &address, 0, nil, &size, &value) == noErr else { return }
        value = min(max(value + delta, 0), 1)
        AudioObjectSetPropertyData(device, &address, 0, nil, size, &value)

        // Monter le volume enlève le mode muet, comme les touches du clavier.
        if delta > 0 {
            var mute = property(kAudioDevicePropertyMute)
            var off: UInt32 = 0
            AudioObjectSetPropertyData(device, &mute, 0, nil, UInt32(MemoryLayout<UInt32>.size), &off)
        }
    }

    private static func property(_ selector: AudioObjectPropertySelector) -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(
            mSelector: selector,
            mScope: kAudioDevicePropertyScopeOutput,
            mElement: kAudioObjectPropertyElementMain)
    }

    private static func defaultOutput() -> AudioDeviceID? {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain)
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

    static func change(by delta: Float) {
        guard let handle,
              let getPointer = dlsym(handle, "DisplayServicesGetBrightness"),
              let setPointer = dlsym(handle, "DisplayServicesSetBrightness")
        else { return }
        let get = unsafeBitCast(getPointer, to: Get.self)
        let set = unsafeBitCast(setPointer, to: Set.self)
        let display = builtInDisplay()
        var value: Float = 0
        guard get(display, &value) == 0 else { return }
        _ = set(display, min(max(value + delta, 0), 1))
    }

    private static func builtInDisplay() -> CGDirectDisplayID {
        var displays = [CGDirectDisplayID](repeating: 0, count: 8)
        var count: UInt32 = 0
        CGGetOnlineDisplayList(8, &displays, &count)
        return displays.prefix(Int(count)).first { CGDisplayIsBuiltin($0) != 0 } ?? CGMainDisplayID()
    }
}
