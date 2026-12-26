import Foundation

public enum LastWeighIn {
    public static let appGroupInfoKey = "SomaFuseAppGroup"
    static let dateKey = "lastWeighInDate"

    public static var sharedDefaults: UserDefaults? {
        (Bundle.main.object(forInfoDictionaryKey: appGroupInfoKey) as? String).flatMap(UserDefaults.init(suiteName:))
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
}
