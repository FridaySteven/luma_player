import AVFoundation
import Flutter
import MediaPlayer
import UIKit

protocol BrightnessOutput: AnyObject {
    var brightness: CGFloat { get set }
}

extension UIScreen: BrightnessOutput {}

/// Keep the original only while we still own the displayed value. A change
/// made in Control Center should survive leaving the player.
final class PlaybackBrightness {
    private weak var output: BrightnessOutput?
    private var original: CGFloat?
    private var applied: CGFloat?

    func set(_ value: Double, on screen: BrightnessOutput, reply: @escaping (Double?) -> Void) {
        if output !== screen { restore() }
        let previous = screen.brightness
        if original == nil || abs(previous - (applied ?? previous)) >= 0.002 {
            output = screen
            original = previous
        }
        let target = max(0.01, min(1, CGFloat(value)))
        applied = target
        screen.brightness = target
        let current = screen.brightness
        guard abs(current - previous) < 0.001 && abs(target - previous) > 0.02 else {
            applied = current
            reply(Double(current))
            return
        }

        // Give slow displays a chance to update. Some outputs, including
        // Simulator, can expose a readable but fixed brightness.
        DispatchQueue.main.asyncAfter(deadline: .now() + .milliseconds(65)) { [weak self, weak screen] in
            guard let self, let screen, self.output === screen, self.applied == target else {
                reply(nil)
                return
            }
            let actual = screen.brightness
            guard abs(actual - previous) >= 0.001 else {
                self.applied = previous
                reply(nil)
                return
            }
            self.applied = actual
            reply(Double(actual))
        }
    }

    func restore() {
        if let output, let original, let applied, abs(output.brightness - applied) < 0.002 {
            output.brightness = original
        }
        original = nil
        applied = nil
        output = nil
    }
}

/// The Flutter gesture is the only source of volume changes. Leave the app's
/// playback gain and the system audio session configuration alone.
final class DeviceLevels: NSObject, FlutterPlugin {
    private let channel: FlutterMethodChannel
    private var volumeView: MPVolumeView?
    private let brightness = PlaybackBrightness()

    static func register(with registrar: FlutterPluginRegistrar) {
        let levels = DeviceLevels(messenger: registrar.messenger())
        registrar.addMethodCallDelegate(levels, channel: levels.channel)
        registrar.publish(levels)
    }

    private init(messenger: FlutterBinaryMessenger) {
        channel = FlutterMethodChannel(name: "dev.nativevideo.luma/levels", binaryMessenger: messenger)
        super.init()
        NotificationCenter.default.addObserver(self, selector: #selector(restore),
                                               name: UIApplication.willResignActiveNotification, object: nil)
    }

    func detachFromEngine(for registrar: FlutterPluginRegistrar) {
        NotificationCenter.default.removeObserver(self)
        restore()
        channel.setMethodCallHandler(nil)
    }

    func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        if call.method == "restore" {
            restore()
            result(nil)
            return
        }
        guard call.method == "read" || call.method == "write" else {
            result(FlutterMethodNotImplemented)
            return
        }
        guard let args = call.arguments as? [String: Any],
              let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene })
                .first(where: { $0.activationState == .foregroundActive }),
              let window = scene.windows.first(where: { $0.isKeyWindow }) else {
            result(nil)
            return
        }
        var value: Double?
        if call.method == "write" {
            guard let number = (args["value"] as? NSNumber)?.doubleValue, number.isFinite else {
                result(FlutterError(code: "argument", message: "Invalid level", details: nil))
                return
            }
            value = max(0, min(1, number))
        }
        switch args["level"] as? String {
        case "brightness":
            let screen = scene.screen
            if let value {
                brightness.set(value, on: screen) { result($0) }
            } else {
                result(Double(screen.brightness))
            }
        case "volume":
            #if targetEnvironment(simulator)
            // MPVolumeView cannot change system output in Simulator.
            result(nil)
            #else
            volume(value, in: window, result: result)
            #endif
        default:
            result(nil)
        }
    }

    private func volume(_ value: Double?, in window: UIWindow, result: @escaping FlutterResult) {
        if volumeView?.window !== window {
            volumeView?.removeFromSuperview()
            let view = MPVolumeView(frame: CGRect(x: 0, y: 0, width: 160, height: 36))
            view.isUserInteractionEnabled = false
            view.accessibilityElementsHidden = true
            window.insertSubview(view, at: 0)
            view.layoutIfNeeded()
            volumeView = view
        }
        guard let value else {
            result(Double(AVAudioSession.sharedInstance().outputVolume))
            return
        }
        guard let view = volumeView,
              Self.applyVolume(value, in: view) else {
            result(nil)
            return
        }
        // Read the system value after the route has processed the change.
        // The actual output can differ from what the slider requested.
        DispatchQueue.main.asyncAfter(deadline: .now() + .milliseconds(32)) { [weak self, weak view] in
            guard let self, let view, self.volumeView === view, view.window != nil else {
                result(nil)
                return
            }
            result(Double(AVAudioSession.sharedInstance().outputVolume))
        }
    }

    static func applyVolume(_ value: Double, in view: UIView) -> Bool {
        guard value.isFinite, !view.isHidden,
              let slider = view.subviews.compactMap({ $0 as? UISlider }).first,
              slider.isEnabled, !slider.isHidden else { return false }
        slider.setValue(Float(max(0, min(1, value))), animated: false)
        slider.sendActions(for: .valueChanged)
        slider.sendActions(for: .touchUpInside)
        return true
    }

    @objc private func restore() {
        brightness.restore()
        volumeView?.removeFromSuperview()
        volumeView = nil
    }
}
