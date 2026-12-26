import Foundation

public enum LastWeighIn {
    public static let appGroupInfoKey = "SomaFuseAppGroup"
    static let dateKey = "lastWeighInDate"
    static let faceWeightEnabledKey = "faceWeightEnabled"
    static let faceKilogramsKey = "faceWeightKg"
    static let faceUnitKey = "faceWeightUnit"

    public static var sharedDefaults: UserDefaults? {
        (Bundle.main.object(forInfoDictionaryKey: appGroupInfoKey) as? String)
            .flatMap { $0.isEmpty ? nil : UserDefaults(suiteName: $0) }
    }

    public static func days(since date: Date, now: Date = .now, calendar: Calendar = .current) -> Int {
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: date), to: calendar.startOfDay(for: now)).day ?? 0
        return max(days, 0)
    }

    public static func date(in defaults: UserDefaults?) -> Date? {
        defaults?.object(forKey: dateKey) as? Date
    }

    @discardableResult
    public static func store(_ date: Date?, in defaults: UserDefaults?) -> Bool {
        guard let defaults, Self.date(in: defaults) != date else { return false }
        defaults.set(date, forKey: dateKey)
        return true
    }

    public static func isFaceWeightEnabled(in defaults: UserDefaults?) -> Bool {
        defaults?.bool(forKey: faceWeightEnabledKey) ?? false
    }

    public static func setFaceWeightEnabled(_ enabled: Bool, in defaults: UserDefaults?) {
        defaults?.set(enabled, forKey: faceWeightEnabledKey)
        if !enabled { storeFaceWeight(nil, in: defaults) }
    }

    public static func faceWeight(in defaults: UserDefaults?) -> Measurement<UnitMass>? {
        guard let defaults, isFaceWeightEnabled(in: defaults),
              let kilograms = defaults.object(forKey: faceKilogramsKey) as? Double,
              let unit = defaults.string(forKey: faceUnitKey).flatMap(WatchUnit.init(rawValue:))
        else { return nil }
        return Measurement(value: kilograms, unit: UnitMass.kilograms).converted(to: unit.mass)
    }

    @discardableResult
    public static func storeFaceWeight(_ summary: WatchSummary?, in defaults: UserDefaults?) -> Bool {
        guard let defaults else { return false }
        let storedKilograms = defaults.object(forKey: faceKilogramsKey) as? Double
        let storedUnit = defaults.string(forKey: faceUnitKey)
        guard let summary, isFaceWeightEnabled(in: defaults) else {
            defaults.removeObject(forKey: faceKilogramsKey)
            defaults.removeObject(forKey: faceUnitKey)
            return storedKilograms != nil || storedUnit != nil
        }
        defaults.set(summary.kilograms, forKey: faceKilogramsKey)
        defaults.set(summary.unit.rawValue, forKey: faceUnitKey)
        return storedKilograms != summary.kilograms || storedUnit != summary.unit.rawValue
    }

    public static func clear(in defaults: UserDefaults?) {
        setFaceWeightEnabled(false, in: defaults)
        store(nil, in: defaults)
    }
}
