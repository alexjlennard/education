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
        _store = StateObject(wrappedValue: ProgressStore())
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
                .environmentObject(voice)
                .preferredColorScheme(.light)
                .tint(Palette.sageDeep)
                .statusBarHidden()
        }
    }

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
