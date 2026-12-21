import AfterglowCore
import AppKit
import SwiftUI

@main struct EnergyChecks {
  @MainActor static func main() async {
    var checks = 0
    func check(_ condition: Bool, _ name: String) {
      precondition(condition, name)
      checks += 1
      print("PASS \(name)")
    }
    let normal = EnergyBudget()
    check(normal.framesPerSecond == 30, "AC playback retains its existing 30 Hz cap")
    check(EnergyBudget(onBattery: true).framesPerSecond == 20, "battery playback automatically reduces rendering")
    check(EnergyBudget(lowPower: true).framesPerSecond == 20, "Low Power Mode reduces rendering")
    check(EnergyBudget(thermalPressure: .serious).framesPerSecond == 15, "serious thermal pressure reduces rendering")
    check(EnergyBudget(thermalPressure: .critical).framesPerSecond == 10, "critical thermal pressure takes priority")
    check(normal.previewInterval == 1 / 15, "small previews do not spend a full playback budget")
    check(normal.pollInterval(visible: false, playing: true) == 5, "hidden player polling backs off")
    check(normal.pollInterval(visible: true, playing: false) == 2, "paused player polling backs off")
    check(EnergyBudget(onBattery: true).pollInterval(visible: true, playing: true) == 1.5,
      "battery player polling backs off without changing media time")
    let date = Date(timeIntervalSince1970: 125.25)
    let minutes = Array(WallClockSchedule(seconds: false).entries(from: date, mode: .normal).prefix(3))
    check(minutes.map(\.timeIntervalSince1970) == [125.25, 180, 240], "clock ticks align to minute boundaries")
    let seconds = Array(WallClockSchedule(seconds: true).entries(from: date, mode: .normal).prefix(3))
    check(seconds.map(\.timeIntervalSince1970) == [125.25, 126, 127], "optional seconds align to second boundaries")
    check(Array(WallClockSchedule(seconds: true, paused: true).entries(from: date, mode: .normal)) == [date],
      "hidden clock has no recurring ticks")

    // These paths never request capture or permission: audio is suspended throughout.
    let beats = BeatCapture()
    beats.setActivity(active: false)
    await beats.start(source: .spotify)
    check(beats.running && !beats.starting && beats.frame.timestamp == 0,
      "enabling beat sync while paused retains intent without starting capture")
    beats.setActivity(active: true)
    beats.stop()
    await Task.yield()
    check(!beats.running && !beats.starting && beats.state == "Ambient motion",
      "explicit stop cancels a queued automatic resume")
    beats.setActivity(active: false)
    await beats.start(source: .spotify)
    beats.setActivity(active: true)
    beats.setActivity(active: false)
    beats.stop()
    await Task.yield()
    check(!beats.running && !beats.starting, "rapid hide/reveal cannot resurrect stopped capture")
    await beats.start(source: .spotify)
    beats.stop()
    await beats.start(source: .music)
    check(beats.running && !beats.starting, "source changes can retain the new suspended choice")
    beats.setActivity(active: true)
    beats.stop()
    await Task.yield()
    check(!beats.running, "source teardown invalidates a queued old-source resume")
    beats.setActivity(active: false)
    await beats.start(source: .spotify)
    beats.updateSource(nil)
    check(beats.running && !beats.starting, "temporary player loss keeps beat sync enabled")
    beats.updateSource(.spotify)
    check(beats.running && !beats.starting, "returning player preserves the session choice")
    beats.updateSource(.music)
    check(beats.running && !beats.starting, "switching players keeps beat sync enabled")
    beats.setActivity(active: true)
    beats.setActivity(active: false)
    await Task.yield()
    check(beats.running && !beats.starting, "interrupted resume preserves opt-in and releases capture")
    try? await Task.sleep(for: .milliseconds(1100))
    check(beats.running, "beat sync remains enabled past the one-second health interval")
    beats.stop()
    beats.updateSource(.spotify)
    check(!beats.running, "player updates cannot enable beat sync after explicit disable")
    print("ALL \(checks) ENERGY CHECKS PASSED (no capture permissions requested)")
  }
}
