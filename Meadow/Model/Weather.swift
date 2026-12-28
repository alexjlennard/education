import CoreLocation
import Foundation

/// The weather in the meadow.
struct Weather: Equatable {
    enum Kind: String { case clear, partly, cloudy, fog, rain, snow }

    /// How the meadow looks when the real weather isn't known.
    static let usual = Weather(kind: .partly)

    var kind: Kind
    /// Light, usual or heavy rain and snow: 0.5, 1 or 1.5.
    var strength = 1.0

    /// From the weather codes (WMO 4677) that forecasts use. Thunder is only
    /// heavy rain here, because the meadow never flashes or bangs.
    init?(code: Int) {
        switch code {
        case 0: self.init(kind: .clear)
        case 1, 2: self.init(kind: .partly)
        case 3: self.init(kind: .cloudy)
        case 45, 48: self.init(kind: .fog)
        case 51...57, 61, 66, 80: self.init(kind: .rain, strength: 0.5)
        case 63, 81: self.init(kind: .rain)
        case 65, 67, 82, 95...99: self.init(kind: .rain, strength: 1.5)
        case 71, 77, 85: self.init(kind: .snow, strength: 0.5)
        case 73: self.init(kind: .snow)
        case 75, 86: self.init(kind: .snow, strength: 1.5)
        default: return nil
        }
    }

    init(kind: Kind, strength: Double = 1) {
        self.kind = kind
        self.strength = strength
    }

    var name: String {
        switch kind {
        case .clear: return "Clear"
        case .partly: return "Some clouds"
        case .cloudy: return "Cloudy"
        case .fog: return "Foggy"
        case .rain: return "Rain"
        case .snow: return "Snow"
        }
    }

    // MARK: Asking for it

    /// The only thing Meadow ever sends: a place rounded to about 10 km.
    static func request(latitude: Double, longitude: Double) -> URLRequest {
        func rounded(_ degrees: Double) -> String { String(format: "%.1f", locale: Locale(identifier: "en_US_POSIX"), degrees) }
        var address = URLComponents(string: "https://api.open-meteo.com/v1/forecast")!
        address.queryItems = [
            URLQueryItem(name: "latitude", value: rounded(latitude)),
            URLQueryItem(name: "longitude", value: rounded(longitude)),
            URLQueryItem(name: "current", value: "weather_code"),
            URLQueryItem(name: "daily", value: "sunrise,sunset"),
            URLQueryItem(name: "forecast_days", value: "1"),
            URLQueryItem(name: "timeformat", value: "unixtime"),
            URLQueryItem(name: "timezone", value: "auto"),
        ]
        return URLRequest(url: address.url!, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 15)
    }

    static func read(_ data: Data) -> Weather? {
        struct Answer: Decodable {
            struct Current: Decodable { let weather_code: Int }
            let current: Current
        }
        return (try? JSONDecoder().decode(Answer.self, from: data)).flatMap { Weather(code: $0.current.weather_code) }
    }

    static func readSun(_ data: Data) -> SunTimes? {
        struct Answer: Decodable {
            struct Daily: Decodable { let sunrise: [Double], sunset: [Double] }
            let daily: Daily
        }
        guard let daily = try? JSONDecoder().decode(Answer.self, from: data).daily,
              let sunrise = daily.sunrise.first, let sunset = daily.sunset.first else { return nil }
        return SunTimes(sunrise: Date(timeIntervalSince1970: sunrise), sunset: Date(timeIntervalSince1970: sunset))
    }
}

/// Finds out what the weather is like where the device is. Does nothing until
/// a grown-up turns it on, and keeps no record of where that was.
@MainActor
final class WeatherWatcher: NSObject, ObservableObject {
    @Published private(set) var weather = Weather.usual
    /// The real sunrise and sunset, once known.
    @Published private(set) var sun: SunTimes?
    /// When the weather was last found out.
    @Published private(set) var checked: Date?
    @Published private(set) var isChecking = false
    /// Set by a grown-up.
    var isOn = false {
        didSet {
            guard isOn != oldValue else { return }
            if isOn { refresh() } else { forget(); sun = nil }
        }
    }

    private let locator = CLLocationManager()
    private var asking: CheckedContinuation<Bool, Never>?
    private var tried: Date?
    private var check: Task<Void, Never>?

    override init() {
        super.init()
        locator.delegate = self
        // Never more exact than a few kilometres.
        locator.desiredAccuracy = kCLLocationAccuracyReduced
        #if DEBUG
        let args = ProcessInfo.processInfo.arguments
        if let i = args.firstIndex(of: "-weather"), i + 1 < args.count, let kind = Weather.Kind(rawValue: args[i + 1]) {
            weather = Weather(kind: kind)
        }
        #endif
    }

    var isAllowed: Bool { [.authorizedWhenInUse, .authorizedAlways].contains(locator.authorizationStatus) }

    func askPermission() async -> Bool {
        guard locator.authorizationStatus == .notDetermined else { return isAllowed }
        asking?.resume(returning: false)
        return await withCheckedContinuation { continuation in
            asking = continuation
            locator.requestWhenInUseAuthorization()
        }
    }

    /// Looks again if the last look was a while ago. Without an answer for a
    /// few hours, the meadow goes back to its usual sky.
    func refresh() {
        if let checked, Date().timeIntervalSince(checked) > 3 * 3600 { forget() }
        guard isOn, isAllowed, !isChecking else { return }
        if let checked, Date().timeIntervalSince(checked) < 20 * 60 { return }
        if let tried, Date().timeIntervalSince(tried) < 60 { return }
        tried = Date()
        isChecking = true
        locator.requestLocation()
    }

    private func forget() {
        check?.cancel()
        weather = .usual
        checked = nil
        tried = nil
        isChecking = false
    }

    private func look(latitude: Double, longitude: Double) {
        guard isOn, isChecking else { return }
        check?.cancel()
        check = Task {
            let found = try? await URLSession(configuration: .ephemeral).data(for: Weather.request(latitude: latitude, longitude: longitude))
            guard !Task.isCancelled else { return }
            isChecking = false
            guard let found, (found.1 as? HTTPURLResponse)?.statusCode == 200, let now = Weather.read(found.0) else { return }
            weather = now
            sun = Weather.readSun(found.0) ?? sun
            checked = Date()
        }
    }
}

extension WeatherWatcher: CLLocationManagerDelegate {
    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        Task { @MainActor in
            guard locator.authorizationStatus != .notDetermined else { return }
            asking?.resume(returning: isAllowed)
            asking = nil
            refresh()
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let place = locations.last?.coordinate else { return }
        Task { @MainActor in look(latitude: place.latitude, longitude: place.longitude) }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        Task { @MainActor in isChecking = false }
    }
}
