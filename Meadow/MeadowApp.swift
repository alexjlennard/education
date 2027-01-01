import CoreText
import SwiftUI

@main
struct MeadowApp: App {
    @StateObject private var store: ProgressStore
    @StateObject private var voice = Voice()
    @StateObject private var listener = Listener()
    @StateObject private var log = LearningLog()
    @StateObject private var watcher = WeatherWatcher()
    @Environment(\.scenePhase) private var phase

    init() {
        Self.registerFont()
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-fresh") {
            ProgressStore.eraseSaved()
            try? FileManager.default.removeItem(at: LearningLog.defaultFile)
        }
        #endif
        let store = ProgressStore()
        #if DEBUG
        Self.preset(store)
        #endif
        _store = StateObject(wrappedValue: store)
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
                .environmentObject(voice)
                .environmentObject(listener)
                .environmentObject(log)
                .environmentObject(watcher)
                .onChange(of: phase) {
                    log.setAway(phase == .background)
                    if phase == .active { watcher.refresh() }
                }
                .preferredColorScheme(.light)
                .tint(Palette.sageDeep)
                .statusBarHidden()
                .onAppear {
                    voice.softSounds = store.progress.softSounds
                    listener.isOn = store.progress.listens
                    watcher.isOn = store.progress.realWeather
                }
                .onChange(of: store.progress.realWeather) { _, on in watcher.isOn = on }
                .onChange(of: store.progress.listens) { _, on in listener.isOn = on }
                .onReceive(NotificationCenter.default.publisher(for: UIApplication.didReceiveMemoryWarningNotification)) { _ in listener.rest() }
                .onChange(of: store.progress.softSounds) { _, on in voice.softSounds = on }
        }
    }

    #if DEBUG
    /// Lets the UI tests start with a meadow in bloom: `-grown 8` finishes the
    /// first eight lessons and all but the last visit of the ninth.
    private static func preset(_ store: ProgressStore) {
        let args = ProcessInfo.processInfo.arguments
        func value(_ flag: String) -> String? {
            args.firstIndex(of: flag).flatMap { $0 + 1 < args.count ? args[$0 + 1] : nil }
        }
        if args.contains("-fresh") {
            store.progress.askedName = !args.contains("-ask")
            store.progress.askedListening = !args.contains("-ask")
        }
        if args.contains("-pretend-reading") { store.progress.listens = true }
        if let name = value("-name") { store.progress.name = name }
        if let count = value("-listened").flatMap(Int.init) { store.progress.listened = count }
        if args.contains("-busy") {
            // A few weeks in: some sounds known, some found things in the meadow.
            for (i, g) in Curriculum.shared.graphemes(through: 3).enumerated() {
                store.progress.tries[g] = [true, i % 3 != 0, true, true, i % 3 != 0]
            }
            store.progress.listening = ["first": [true, true, false, true], "rhyme": [false, true, false], "slow": [true, true, true, true]]
            store.progress.treasures = [0: "pan", 2: "map", 8: "cup"]
            store.progress.waterLilies = 3
            store.progress.nameBuilt = true
            store.progress.visits = [ReadingProgress.day(): 2]
        }
        guard let i = args.firstIndex(of: "-grown"), i + 1 < args.count, let count = Int(args[i + 1]) else { return }
        let lessons = Curriculum.shared.lessons
        for lesson in lessons.indices where lesson <= count {
            store.progress.finished[lesson] = lessons[lesson].stages.count - (lesson == count ? 1 : 0)
            store.progress.seeds[lesson] = lesson % 3
        }
        if args.contains("-shaky") {
            // The last lesson is finished too, but its first sound isn't solid.
            store.progress.finished[count] = lessons[count].stages.count
            for g in Curriculum.shared.graphemes(through: count) { store.progress.tries[g] = [true, true, true] }
            store.progress.tries[lessons[count].graphemes[0]] = [false, false]
        }
    }
    #endif

    private static func registerFont() {
        guard let url = Bundle.main.url(forResource: "Andika-Regular", withExtension: "ttf") else { return }
        CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
    }
}

struct RootView: View {
    @EnvironmentObject private var store: ProgressStore
    @State private var visit: Visit? = RootView.debugVisit
    @State private var activity: Activity?
    @EnvironmentObject private var log: LearningLog

    var body: some View {
        ZStack {
            if let visit {
                VisitView(visit: visit, progress: store.progress) {
                    log.end()
                    self.visit = nil
                }
                    .id(visit)
                    .transition(.opacity)
            } else if let activity {
                activityView(activity) {
                    log.end()
                    self.activity = nil
                }
                    .transition(.opacity)
            } else {
                HomeView(open: open, play: play)
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.5), value: visit)
        .animation(.easeInOut(duration: 0.5), value: activity)
        .sheet(isPresented: Binding(
            get: { !store.progress.askedName || !store.progress.askedListening },
            set: {
                guard !$0 else { return }
                store.progress.askedName = true
                store.progress.askedListening = true
            })) { HelloView(asksName: !store.progress.askedName) }
    }

    private func open(_ next: Visit) {
        let isReread = store.progress.stagesDone(next.lesson) > next.stage.rawValue
        log.begin(next.isPractice ? "practice" : isReread ? "reread" : "lesson")
        visit = next
    }

    private func play(_ next: Activity) {
        switch next {
        case .listening: log.begin("robin")
        case .name: log.begin("name")
        case .pond: log.begin("pond")
        case .hunt: log.begin("hunt")
        }
        activity = next
    }

    @ViewBuilder
    private func activityView(_ activity: Activity, close: @escaping () -> Void) -> some View {
        switch activity {
        case .listening(let visit): ListeningView(visit: visit, help: store.progress.firstSoundHelp, close: close)
        case .name: NameView(letters: NameLetter.letters(in: store.progress.name), close: close)
        case .pond: PondView(progress: store.progress, close: close)
        case .hunt: HuntView(progress: store.progress, close: close)
        }
    }

    /// Lets the UI tests open any visit: `-visit 11,2` is lesson 11 (from 0), stage 2.
    private static var debugVisit: Visit? {
        #if DEBUG
        let args = ProcessInfo.processInfo.arguments
        guard let i = args.firstIndex(of: "-visit"), i + 1 < args.count else { return nil }
        let parts = args[i + 1].split(separator: ",").compactMap { Int($0) }
        guard parts.count == 2, let stage = Stage(rawValue: parts[1]) else { return nil }
        return Visit(lesson: parts[0], stage: stage)
        #else
        return nil
        #endif
    }
}
