import Carbon.HIToolbox
import CoreGraphics

@MainActor
final class GlobeKey {
    private var tap: CFMachPort?
    private var pressed = false
    private let changed: (Bool) -> Void
    private let interrupted: () -> Void

    init(changed: @escaping (Bool) -> Void, interrupted: @escaping () -> Void) {
        self.changed = changed
        self.interrupted = interrupted
    }

    func install() -> Bool {
        if let tap { return CGEvent.tapIsEnabled(tap: tap) }
        let flagsOnly = CGEventMask(1) << CGEventType.flagsChanged.rawValue
        guard let port = CGEvent.tapCreate(tap: .cgSessionEventTap, place: .headInsertEventTap, options: .listenOnly,
                                           eventsOfInterest: flagsOnly, callback: { _, type, event, context in
            guard let context else { return Unmanaged.passUnretained(event) }
            let key = Unmanaged<GlobeKey>.fromOpaque(context).takeUnretainedValue()
            // The source below belongs to the main run loop, including while a menu is tracking.
            MainActor.assumeIsolated {
                if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
                    key.pressed = false
                    key.interrupted()
                    if let tap = key.tap { CGEvent.tapEnable(tap: tap, enable: true) }
                } else if type == .flagsChanged, event.getIntegerValueField(.keyboardEventKeycode) == Int64(kVK_Function) {
                    let down = event.flags.contains(.maskSecondaryFn)
                    if down != key.pressed {
                        key.pressed = down
                        key.changed(down)
                    }
                }
            }
            return Unmanaged.passUnretained(event)
        }, userInfo: Unmanaged.passUnretained(self).toOpaque()) else { return false }
        tap = port
        let source = CFMachPortCreateRunLoopSource(nil, port, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: port, enable: true)
        return true
    }
}
