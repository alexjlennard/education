import SwiftUI

/// The meadow she grows. It scrolls sideways, holds one plant for each lesson,
/// and is the menu, the reward and a place to wander.
struct HomeView: View {
    let open: (Visit) -> Void
    let play: (Activity) -> Void

    @EnvironmentObject private var store: ProgressStore
    @EnvironmentObject private var voice: Voice
    @EnvironmentObject private var watcher: WeatherWatcher
    @State private var showGrownUps = false
    /// How far she has scrolled, in steps of 200 meadow units.
    @State private var scrolled = 0

    private let curriculum = Curriculum.shared
    /// Kept up to date, so that night falls while she plays.
    @State private var time = Date()
    private let minute = Timer.publish(every: 60, on: .main, in: .common).autoconnect()
    @Environment(\.scenePhase) private var phase
    private var light: Daylight { Daylight.now(time, sun: watcher.sun) }

    var body: some View {
        let progress = store.progress
        let resting = progress.isRestingToday(ReadingProgress.day())
        let next = progress.nextVisit(in: curriculum)
        let listening = progress.nextListening(in: curriculum)
        // One thing at a time: the robin, then the next plant, never both.
        let offered = resting || listening != nil || progress.inHand != nil ? nil : next

        GeometryReader { geo in
            let unit = geo.size.height / 1000
            ZStack(alignment: .topLeading) {
                Sky(light: light, weather: watcher.weather)
                ScrollViewReader { scroll in
                    ScrollView(.horizontal, showsIndicators: false) {
                        ZStack(alignment: .topLeading) {
                            land(unit)
                            anchors(unit)
                            MeadowPlaces(unit: unit, listening: listening, resting: resting, play: play)
                                .zIndex(650)
                            FoundThings(unit: unit).zIndex(2000)
                            ForEach(curriculum.lessons.indices, id: \.self) { i in
                                spot(i, unit: unit, next: offered, isInView: isInView(Plant.all[i].spot.x, width: geo.size.width / unit))
                                if progress.isComplete(i, in: curriculum) { VisitorView(spot: Plant.all[i].spot, unit: unit, seed: i, light: light, isInView: isInView(Plant.all[i].spot.visitor.x, width: geo.size.width / unit)) }
                            }
                        }
                        .frame(width: 2600 * unit, height: geo.size.height)
                        .onGeometryChange(for: Int.self) { Int(-$0.frame(in: .global).minX / unit / 200) } action: { scrolled = $0 }
                    }
                    .onAppear {
                        let mark = listening != nil ? 0 : next?.lesson ?? curriculum.lessons.count - 1
                        scroll.scrollTo("mark \(mark)", anchor: .center)
                    }
                }
                light.tint.blendMode(.multiply).allowsHitTesting(false)
                watcher.weather.tint.blendMode(.multiply).allowsHitTesting(false)
                if light == .night { Moonlight().opacity(1 - watcher.weather.cover) }
                Precipitation(weather: watcher.weather).transition(.opacity)
            }
            .animation(.easeInOut(duration: 2), value: watcher.weather)
            .animation(.easeInOut(duration: 4), value: light)
        }
        .onReceive(minute) { time = $0 }
        .onChange(of: phase) { if phase == .active { time = Date() } }
        .ignoresSafeArea()
        .overlay(alignment: .topTrailing) { grownUpsButton }
        .onAppear {
            if progress.inHand != nil {
                voice.say(.pause(0.6), .line(.place))
            } else if next == nil {
                voice.say(.line(.full))
            } else if resting {
                // The pond or the word hunt glows instead, if there's a go left.
                if !MeadowPlaces.hasMore(progress, on: ReadingProgress.day()) { voice.say(.line(.resting)) }
            } else if progress.finished.isEmpty, progress.listened == 0 {
                voice.say(.pause(0.6), .line(listening != nil ? .welcomeRobin : .welcome))
            }
        }
        .sheet(isPresented: $showGrownUps) { GrownUpsView() }
    }

    private func land(_ unit: CGFloat) -> some View {
        ZStack(alignment: .topLeading) {
            GeometryReader { geo in
                // The far hills move at half speed.
                snowy("meadow-far")
                    .frame(width: 2600 * unit, height: 1000 * unit)
                    .offset(x: -geo.frame(in: .global).minX * 0.5)
            }
            snowy("meadow-near").frame(width: 2600 * unit, height: 1000 * unit)
        }
    }

    /// The land, white over when it snows. Plants and animals keep their colours.
    private func snowy(_ art: String) -> some View {
        Art(art).overlay {
            if watcher.weather.kind == .snow {
                Color(hex: "#f7f9fa").opacity(0.62).mask { Art(art) }.transition(.opacity)
            }
        }
    }

    /// Invisible, evenly spaced marks to scroll to.
    private func anchors(_ unit: CGFloat) -> some View {
        HStack(spacing: 0) {
            Color.clear.frame(width: 58 * unit, height: 1)
            ForEach(curriculum.lessons.indices, id: \.self) { i in
                Color.clear.frame(width: 124 * unit, height: 1).id("mark \(i)")
            }
        }
        .accessibilityHidden(true)
    }

    private func isInView(_ x: Double, width: Double) -> Bool {
        x > Double(scrolled) * 200 - 200 && x < Double(scrolled + 1) * 200 + width + 200
    }

    private func spot(_ i: Int, unit: CGFloat, next: Visit?, isInView: Bool) -> some View {
        let plant = Plant.all[i]
        let done = store.progress.stagesDone(i)
        let isNext = next?.lesson == i
        let height = 240 * plant.spot.scale * unit
        return Button {
            if isNext, let next {
                open(next)
            } else if done > 0 {
                open(Visit(lesson: i, stage: curriculum.lessons[i].stages[done - 1]))
            }
        } label: {
            ZStack(alignment: .bottom) {
                if isNext {
                    Circle().fill(Palette.card.opacity(0.75))
                        .frame(width: height * 0.72, height: height * 0.72)
                        .offset(y: height * 0.08)
                        .drift(.glow)
                }
                Ellipse().fill(Palette.soil.opacity(isNext || done > 0 ? 0.85 : 0.3))
                    .frame(width: height * 0.26, height: height * 0.07)
                    .offset(y: -height * 0.03)
                if isNext, done == 0 {
                    Seed(color: Palette.sageDeep).frame(width: height * 0.13, height: height * 0.18).offset(y: -height * 0.16)
                }
                Living(isInView: isInView) { time in
                    PlantView(plant: plant, color: store.progress.seeds[i] ?? 0, growth: store.progress.growth(i, in: curriculum),
                              thirst: isNext && next?.isPractice == true ? 1 : 0, time: time, seed: i)
                }
            }
            .frame(width: height * 200 / 240, height: height)
            // Plants stand close together, so only the middle of each one takes taps.
            .contentShape(Rectangle().scale(x: 0.6, y: 1))
        }
        .buttonStyle(QuietPress())
        .allowsHitTesting(isNext || done > 0)
        .disabled((!isNext && done == 0) || store.progress.inHand != nil)
        .accessibilityLabel(isNext ? (next?.isPractice == true ? "Practice, the \(plant.name) is thirsty" : "Next lesson") : done > 0 ? "\(plant.name), lesson \(i + 1)" : "Lesson \(i + 1), not planted yet")
        .accessibilityIdentifier(isNext ? "Next lesson" : "Lesson \(i + 1)")
        .position(x: plant.spot.x * unit, y: plant.spot.y * unit - height * (0.5 - 15 / 240))
        .zIndex(plant.spot.y)
    }

    private var grownUpsButton: some View {
        Text("Grown-ups: hold")
            .font(.footnote)
            .foregroundStyle(Palette.ink)
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(Capsule().fill(Palette.card.opacity(0.75)))
            .padding(12)
            .contentShape(Rectangle())
            .onLongPressGesture(minimumDuration: 2) { showGrownUps = true }
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { showGrownUps = true }
            .accessibilityIdentifier("Grown-ups")
    }
}

struct Seed: View {
    let color: Color

    var body: some View {
        Ellipse().fill(color)
            .overlay(Ellipse().stroke(Palette.soil.opacity(0.6), lineWidth: 2))
            .overlay(alignment: .topLeading) {
                Ellipse().fill(.white.opacity(0.35)).scaleEffect(x: 0.25, y: 0.35, anchor: .center).offset(x: -2, y: -4)
            }
            .rotationEffect(.degrees(14))
    }
}

/// The meadow follows the real time of day, and gets sleepy in the evening.
enum Daylight {
    case morning, day, evening, night

    static func now(_ date: Date = Date(), sun: SunTimes? = nil) -> Daylight {
        #if DEBUG
        let args = ProcessInfo.processInfo.arguments
        if let i = args.firstIndex(of: "-hour"), i + 1 < args.count, let hour = Int(args[i + 1]) {
            switch hour {
            case 5..<9: return .morning
            case 9..<17: return .day
            case 17..<20: return .evening
            default: return .night
            }
        }
        #endif
        return (sun ?? .estimated(on: date)).light(at: date)
    }

    var sky: [Color] {
        switch self {
        case .morning: return [Color(hex: "#d9e4e8"), Color(hex: "#f3e6d3")]
        case .day: return [Color(hex: "#cfe0e4"), Color(hex: "#eaefe6")]
        case .evening: return [Color(hex: "#d8c3c0"), Color(hex: "#f0d3b4")]
        case .night: return [Color(hex: "#6f8096"), Color(hex: "#a9b4bd")]
        }
    }

    var tint: Color {
        switch self {
        case .morning: return Color(hex: "#fff6e6")
        case .day: return .white
        case .evening: return Color(hex: "#fbe3cb")
        case .night: return Color(hex: "#8f9fba")
        }
    }
}

struct Sky: View {
    let light: Daylight
    var weather = Weather.usual

    var body: some View {
        GeometryReader { geo in
            ZStack {
                LinearGradient(colors: light.sky, startPoint: .top, endPoint: .center)
                LinearGradient(colors: light == .night ? [Color(hex: "#76808c"), Color(hex: "#a2aab0")] : [Color(hex: "#c3cbcd"), Color(hex: "#e2e3de")],
                               startPoint: .top, endPoint: .center)
                    .opacity(weather.cover)
                if light != .night {
                    Circle()
                        .fill(Color(hex: "#f3dc9d"))
                        .frame(width: 74, height: 74)
                        .position(x: geo.size.width * 0.24, y: geo.size.height * (light == .day ? 0.13 : 0.2))
                        .opacity(1 - weather.cover * 0.95)
                }
                Group {
                    Cloud().frame(width: 130, height: 54).position(x: geo.size.width * 0.66, y: geo.size.height * 0.19).drift(.bob)
                    Cloud().frame(width: 90, height: 38).position(x: geo.size.width * 0.3, y: geo.size.height * 0.29).drift(.bob, seed: 3)
                }
                .opacity(weather.kind == .clear ? 0 : 1)
                if weather.cover > 0 {
                    Group {
                        Cloud().frame(width: 210, height: 84).position(x: geo.size.width * 0.2, y: geo.size.height * 0.13).drift(.bob, seed: 1)
                        Cloud().frame(width: 170, height: 68).position(x: geo.size.width * 0.93, y: geo.size.height * 0.26).drift(.bob, seed: 2)
                        Cloud().frame(width: 150, height: 58).position(x: geo.size.width * 0.52, y: geo.size.height * 0.08).drift(.bob, seed: 4)
                    }
                    .transition(.opacity)
                }
            }
        }
        .accessibilityHidden(true)
    }
}

/// The moon and a few still stars, drawn over the dimmed meadow.
struct Moonlight: View {
    private let stars: [(CGFloat, CGFloat)] = [(0.08, 0.1), (0.42, 0.07), (0.56, 0.13), (0.9, 0.15), (0.75, 0.09), (0.14, 0.27), (0.5, 0.24), (0.86, 0.28)]

    var body: some View {
        GeometryReader { geo in
            Circle().fill(Color(hex: "#f7f0e0"))
                .frame(width: 74, height: 74)
                .position(x: geo.size.width * 0.24, y: geo.size.height * 0.17)
            ForEach(stars.indices, id: \.self) { i in
                Circle().fill(Color(hex: "#f7f0e0").opacity(0.8))
                    .frame(width: 4, height: 4)
                    .position(x: geo.size.width * stars[i].0, y: geo.size.height * stars[i].1)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

struct Cloud: View {
    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            ZStack {
                Capsule().frame(width: w, height: h * 0.46).position(x: w / 2, y: h * 0.76)
                Circle().frame(width: h * 0.7).position(x: w * 0.36, y: h * 0.52)
                Circle().frame(width: h * 0.9).position(x: w * 0.6, y: h * 0.46)
            }
            .foregroundStyle(Color(hex: "#fffaf0").opacity(0.8))
        }
    }
}
