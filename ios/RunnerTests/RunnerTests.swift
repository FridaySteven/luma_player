import UIKit
import UniformTypeIdentifiers
import XCTest
@testable import Runner

private final class TestDisplay: BrightnessOutput {
    private var stored: CGFloat
    let fixed: Bool
    var brightness: CGFloat {
        get { stored }
        set { if !fixed { stored = newValue } }
    }

    init(_ value: CGFloat, fixed: Bool = false) {
        stored = value
        self.fixed = fixed
    }
}

final class RunnerTests: XCTestCase {
    func testFilesRecognizesMatroskaMovies() throws {
        // Match the UTI supplied to UIDocumentPicker by the Flutter importer.
        let movie = try XCTUnwrap(UTType("org.matroska.mkv"))
        XCTAssertTrue(movie.conforms(to: .movie))
        let matches = UTType.types(tag: "mkv", tagClass: .filenameExtension, conformingTo: .movie)
        XCTAssertTrue(matches.contains(movie))
        for mime in ["video/x-matroska", "application/x-matroska"] {
            let types = UTType.types(tag: mime, tagClass: .mimeType, conformingTo: .movie)
            XCTAssertTrue(types.contains(movie), mime)
        }
    }

    func testBrightnessChangesBothDirectionsAndRestoresOriginal() {
        let display = TestDisplay(0.43)
        let control = PlaybackBrightness()
        var values: [Double?] = []
        for value in [0.7, 0.18, 1.5, -0.1] {
            control.set(value, on: display) { values.append($0) }
        }
        XCTAssertEqual(values, [0.7, 0.18, 1, 0.01])
        XCTAssertEqual(display.brightness, 0.01)
        control.restore()
        control.restore()
        XCTAssertEqual(display.brightness, 0.43)
    }

    func testSystemChangeSurvivesRestoreAndBecomesNewBaseline() {
        let display = TestDisplay(0.45)
        let control = PlaybackBrightness()
        control.set(0.85, on: display) { XCTAssertEqual($0, 0.85) }
        display.brightness = 0.28
        control.restore()
        XCTAssertEqual(display.brightness, 0.28)
        control.set(0.2, on: display) { XCTAssertEqual($0, 0.2) }
        display.brightness = 0.63
        control.set(0.55, on: display) { XCTAssertEqual($0, 0.55) }
        control.restore()
        XCTAssertEqual(display.brightness, 0.63)
    }

    func testSwitchingDisplayRestoresOnlyOwnedValues() {
        let first = TestDisplay(0.2)
        let second = TestDisplay(0.7)
        let control = PlaybackBrightness()
        control.set(0.6, on: first) { XCTAssertEqual($0, 0.6) }
        control.set(0.3, on: second) { XCTAssertEqual($0, 0.3) }
        XCTAssertEqual(first.brightness, 0.2)
        XCTAssertEqual(second.brightness, 0.3)
        control.restore()
        XCTAssertEqual(second.brightness, 0.7)
    }

    func testFixedDisplayDeclinesAChange() {
        let display = TestDisplay(0.5, fixed: true)
        let control = PlaybackBrightness()
        let replied = expectation(description: "Fixed display reports unavailable")
        control.set(0.9, on: display) { value in
            XCTAssertNil(value)
            replied.fulfill()
        }
        wait(for: [replied], timeout: 2)
        control.restore()
        XCTAssertEqual(display.brightness, 0.5)
    }

    func testDelayedReplyCannotOwnANewDisplay() {
        let control = PlaybackBrightness()
        let fixed = TestDisplay(0.5, fixed: true)
        let other = TestDisplay(0.29)
        let replied = expectation(description: "Late display reply is ignored")
        control.set(0.85, on: fixed) { value in
            XCTAssertNil(value)
            replied.fulfill()
        }
        control.set(0.82, on: other) { XCTAssertEqual($0, 0.82) }
        wait(for: [replied], timeout: 2)
        XCTAssertEqual(other.brightness, 0.82)
        control.restore()
        XCTAssertEqual(other.brightness, 0.29)
    }

    @MainActor
    func testSliderAppliesUserVolumeAndSendsControlEvents() {
        let surface = UIView()
        let slider = UISlider()
        surface.addSubview(slider)
        var updates: [Float] = []
        var releases = 0
        slider.addAction(UIAction { [weak slider] _ in
            if let slider { updates.append(slider.value) }
        }, for: .valueChanged)
        slider.addAction(UIAction { _ in releases += 1 }, for: .touchUpInside)
        for value in [0.29, 0.82, 0.1, 1.8, -2] {
            XCTAssertTrue(DeviceLevels.applyVolume(value, in: surface))
        }
        XCTAssertEqual(updates, [0.29, 0.82, 0.1, 1, 0])
        XCTAssertEqual(releases, 5)
    }

    @MainActor
    func testMissingOrRestrictedSliderNeverSimulatesVolume() {
        let surface = UIView()
        XCTAssertFalse(DeviceLevels.applyVolume(0.42, in: surface))
        let slider = UISlider()
        slider.value = 0.5
        surface.addSubview(slider)
        slider.isEnabled = false
        XCTAssertFalse(DeviceLevels.applyVolume(0.18, in: surface))
        slider.isEnabled = true
        slider.isHidden = true
        XCTAssertFalse(DeviceLevels.applyVolume(0.84, in: surface))
        slider.isHidden = false
        XCTAssertFalse(DeviceLevels.applyVolume(.nan, in: surface))
        XCTAssertEqual(slider.value, 0.5)
    }
}
