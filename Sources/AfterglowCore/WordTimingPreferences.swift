import Foundation

public enum WordTimingPreferences {
    public static let key = "afterglow.estimatedWords"
    public static let defaultEstimate = true

    public static func prepare(_ defaults: UserDefaults) {
        let legacyMarker = "afterglow.suppliedWordTimingDefaultApplied"
        let restoredMarker = "afterglow.wordEstimatesRestored"
        guard defaults.bool(forKey: legacyMarker), !defaults.bool(forKey: restoredMarker) else { return }
        // The previous migration wrote false over the playback preference. Restore the
        // previous default once, then honor any changes the listener makes from here.
        defaults.set(defaultEstimate, forKey: key)
        defaults.set(true, forKey: restoredMarker)
    }
}
