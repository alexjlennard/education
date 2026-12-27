import CoreText
import SwiftUI

@main
struct MeadowApp: App {
    @StateObject private var store: ProgressStore
    @StateObject private var voice = Voice()

    init() {
        Self.registerFont()
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-fresh") {
            ProgressStore.eraseSaved()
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
                .preferredColorScheme(.light)
                .tint(Palette.sageDeep)
                .statusBarHidden()
                .onAppear { voice.softSounds = store.progress.softSounds }
                .onChange(of: store.progress.softSounds) { _, on in voice.softSounds = on }
        }
    }

    #if DEBUG
    /// Lets the UI tests start with a meadow in bloom: `-grown 8` finishes the
    /// first eight lessons and all but the last visit of the ninth.
    private static func preset(_ store: ProgressStore) {
        let args = ProcessInfo.processInfo.arguments
        guard let i = args.firstIndex(of: "-grown"), i + 1 < args.count, let count = Int(args[i + 1]) else { return }
        let lessons = Curriculum.shared.lessons
        for lesson in lessons.indices where lesson <= count {
            store.progress.finished[lesson] = lessons[lesson].stages.count - (lesson == count ? 1 : 0)
            store.progress.seeds[lesson] = lesson % 3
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

    var body: some View {
        ZStack {
            if let visit {
                VisitView(visit: visit, progress: store.progress) { self.visit = nil }
                    .id(visit)
                    .transition(.opacity)
            } else {
                HomeView { visit = $0 }
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.5), value: visit)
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
