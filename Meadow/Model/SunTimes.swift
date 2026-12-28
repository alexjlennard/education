import Foundation

/// When the sun comes up and goes down. One day's times also do for the days
/// around it, because they only move by a minute or two.
struct SunTimes: Equatable {
    var sunrise: Date
    var sunset: Date

    init?(sunrise: Date, sunset: Date) {
        let day = sunset.timeIntervalSince(sunrise)
        // Near the poles there may be no sunrise or sunset at all.
        guard day > 3600, day < 23 * 3600 else { return nil }
        self.sunrise = sunrise
        self.sunset = sunset
    }

    /// Night begins half an hour after sunset, when it is properly getting
    /// dark, and ends half an hour before sunrise.
    func light(at date: Date) -> Daylight {
        let hour = 3600.0, wholeDay = 24 * hour
        let day = sunset.timeIntervalSince(sunrise)
        var t = date.timeIntervalSince(sunrise).truncatingRemainder(dividingBy: wholeDay)
        if t < 0 { t += wholeDay }
        if t >= wholeDay - hour / 2 { return .morning }
        if t >= day + hour / 2 { return .night }
        if t >= day - 1.5 * hour { return .evening }
        return t < 2 * hour ? .morning : .day
    }

    /// A fair guess without knowing the place, from the clock and the season.
    /// Places that change their clocks have long summer days and short winter
    /// ones, and when they change them tells north from south. Other places
    /// are mostly nearer the equator, where days stay about the same.
    static func estimated(on date: Date, in zone: TimeZone = .current) -> SunTimes {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        let year = calendar.component(.year, from: date)
        let june = calendar.date(from: DateComponents(year: year, month: 6, day: 21, hour: 12))!
        let december = calendar.date(from: DateComponents(year: year, month: 12, day: 21, hour: 12))!
        let juneShift = zone.secondsFromGMT(for: june), decemberShift = zone.secondsFromGMT(for: december)
        // 1 in the north, -1 in the south, 0 where the clocks never change.
        let side = Double((juneShift - decemberShift).signum())
        let winterShift = min(juneShift, decemberShift)
        let season = cos(date.timeIntervalSince(june) / (365.25 * 86400) * 2 * .pi)
        let half = (6 + 1.5 * side * season) * 3600
        // The sun is highest at about 12, or at 1 in summer time.
        let clockMidnight = calendar.startOfDay(for: date)
        let noon = clockMidnight.addingTimeInterval(12 * 3600 + Double(zone.secondsFromGMT(for: date) - winterShift))
        return SunTimes(sunrise: noon.addingTimeInterval(-half), sunset: noon.addingTimeInterval(half))!
    }
}
