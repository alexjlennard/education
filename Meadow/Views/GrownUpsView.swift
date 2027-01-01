import SwiftUI

/// How she is getting on, and one thing to try together away from the screen.
struct GrownUpsView: View {
    @EnvironmentObject private var store: ProgressStore
    @EnvironmentObject private var voice: Voice
    @Environment(\.dismiss) private var dismiss
    @State private var skipped = 0

    private let curriculum = Curriculum.shared

    var body: some View {
        let progress = store.progress
        NavigationStack {
            Form {
                Section("Today, away from the screen") {
                    let idea = OffScreenIdea.today(for: progress, skipping: skipped)
                    VStack(alignment: .leading, spacing: 6) {
                        Text(idea.title).font(.headline)
                        Text(idea.text(for: progress))
                    }
                    .padding(.vertical, 4)
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("Idea")
                    Button("Show another idea") { skipped += 1 }
                }
                Section {
                    sounds(progress)
                } header: {
                    Text("Letter sounds")
                } footer: {
                    Text("Tap a sound to hear it. Green means right the first time in at least four of the last five tries. Outlined means still learning.")
                }
                if let next = progress.nextVisit(in: curriculum), next.isPractice {
                    Section {
                        Button("Move on to new sounds") { store.progress.movedOnTo = next.lesson + 1 }
                    } header: {
                        Text("Practising first")
                    } footer: {
                        Text("Meadow is holding back new sounds until these are solid: \(progress.shakySounds(before: next.lesson + 1, in: curriculum).joined(separator: ", ")). They're solid once she gets each one right the first time in three of her last five tries. You can move on sooner if you hear her say them easily.")
                    }
                }
                Section("Listening") {
                    ForEach([ListeningGames.Kind.first, .rhyme, .slow], id: \.self) { kind in
                        LabeledContent(title(of: kind), value: summary(progress.listening[kind.rawValue]))
                    }
                    LabeledContent("Help with first sounds", value: helpNow(progress.firstSoundHelp))
                }
                Section("Reading") {
                    let week = progress.visitsThisWeek()
                    LabeledContent("Visits this week", value: week.visits == 0 ? "None yet" : "\(week.visits) on \(week.days) \(week.days == 1 ? "day" : "days")")
                    LabeledContent("Coming next", value: next(progress))
                    let words = progress.readWords(in: curriculum).map(\.text)
                    if !words.isEmpty {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Words practised")
                            Text(words.joined(separator: "  ")).font(.reading(20)).foregroundStyle(Palette.inkSoft)
                        }
                    }
                    if !progress.readAloud.isEmpty {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Heard reading aloud")
                            Text(progress.readAloud.keys.sorted().joined(separator: "  ")).font(.reading(20)).foregroundStyle(Palette.inkSoft)
                        }
                    }
                }
                Section {
                    NavigationLink("How she learns") { LearningView() }
                    NavigationLink("Settings") { SettingsView() }
                }
            }
            .navigationTitle(progress.name.isEmpty ? "Grown-ups" : "How \(progress.name) is doing")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
            .onDisappear { voice.stop() }
        }
    }

    private func sounds(_ progress: ReadingProgress) -> some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 48), spacing: 8)], spacing: 8) {
            ForEach(curriculum.graphemes, id: \.text) { g in
                let mastery = progress.mastery(of: g.text, in: curriculum)
                Button { voice.say(.sound(g.text)) } label: {
                    Text(g.text)
                        .font(.reading(22))
                        .foregroundStyle(mastery == .notMet ? Palette.inkSoft.opacity(0.7) : Palette.ink)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(RoundedRectangle(cornerRadius: 10).fill(mastery == .knows ? Palette.sage : Palette.paper.opacity(0.6)))
                        .overlay(RoundedRectangle(cornerRadius: 10).stroke(Palette.sageDeep, lineWidth: mastery == .learning ? 2 : 0))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(g.text), \(mastery == .knows ? "knows" : mastery == .learning ? "learning" : "not started")")
            }
        }
        .padding(.vertical, 6)
    }

    private func helpNow(_ help: ListeningGames.FirstSoundHelp) -> String {
        switch help {
        case .two: return "Sound before each word, 2 pictures"
        case .three: return "Sound before each word, 3 pictures"
        case .usual: return "Not needed now"
        }
    }

    private func title(of kind: ListeningGames.Kind) -> String {
        switch kind {
        case .beats: return "Beats in words"
        case .first: return "First sounds"
        case .rhyme: return "Rhymes"
        case .slow: return "Slow words"
        }
    }

    private func summary(_ tries: [Bool]?) -> String {
        guard let tries, !tries.isEmpty else { return "Not played yet" }
        return "\(tries.filter { $0 }.count) of last \(tries.count) first try"
    }

    private func next(_ progress: ReadingProgress) -> String {
        if let visit = progress.nextListening(in: curriculum) { return "Listening game \(visit + 1) of \(ListeningGames.visits.count)" }
        guard let visit = progress.nextVisit(in: curriculum) else { return "Every lesson is done" }
        if visit.isPractice {
            return "Practice: " + progress.shakySounds(before: visit.lesson + 1, in: curriculum).prefix(3).joined(separator: ", ")
        }
        let lesson = curriculum.lessons[visit.lesson]
        switch visit.stage {
        case .sounds: return lesson.graphemes.isEmpty ? "Review" : "Sounds: " + lesson.graphemes.joined(separator: ", ")
        case .words: return "Words: " + lesson.words.prefix(3).map(\.text).joined(separator: ", ")
        case .story: return "Story: \(lesson.title)"
        }
    }
}

/// Asked once. After an update it only asks what is new.
struct HelloView: View {
    let asksName: Bool
    @EnvironmentObject private var store: ProgressStore
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var listens = true

    var body: some View {
        NavigationStack {
            Form {
                if asksName {
                    Section {
                        TextField("First name", text: $name)
                            .textInputAutocapitalization(.words)
                            .autocorrectionDisabled()
                            .submitLabel(.done)
                    } header: {
                        Text("Who is learning to read?")
                    } footer: {
                        Text("Her name goes on a sign in the meadow, and she learns the sounds in it. It stays on this device.")
                    }
                }
                Section {
                    Toggle("Listen when it's her turn to speak", isOn: $listens)
                } header: {
                    Text("Reading aloud")
                } footer: {
                    Text("Meadow can listen when it asks her to say a sound, a word or a line of a story. It needs the microphone, so your device will ask you next. Nothing she says leaves this device or is kept.")
                }
            }
            .navigationTitle("For a grown-up")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Skip") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Save", action: save) }
            }
        }
    }

    private func save() {
        let clean = name.trimmingCharacters(in: .whitespaces)
        if !NameLetter.letters(in: clean).isEmpty { store.progress.name = clean }
        guard listens else { return dismiss() }
        Task {
            store.progress.listens = await Listener.askPermission()
            dismiss()
        }
    }
}

/// What the learning record shows so far. It describes, and changes nothing.
struct LearningView: View {
    @EnvironmentObject private var log: LearningLog

    var body: some View {
        let summary = LearningSummary(log.sessions)
        Form {
            Section {
                if let middle = LearningSummary.middle(summary.minutes) {
                    LabeledContent("Usual length", value: length(middle))
                    LabeledContent("Finished", value: share(summary.completed))
                    LabeledContent("Right first time, screens 1 to 3", value: share(summary.byPosition[0]))
                    LabeledContent("Screens 4 to 6", value: share(summary.byPosition[1]))
                    LabeledContent("Screens 7 and later", value: share(summary.byPosition[2]))
                } else {
                    Text("Nothing recorded yet")
                }
            } header: {
                Text("Focus")
            } footer: {
                Text("Meadow is only recording these for now. Nothing here changes her visits, and it all stays on this device. Give it a few weeks before reading much into it.")
            }
            Section {
                rows(summary.lasting.sorted { $0.value.total > $1.value.total }.map { (LearningSummary.name(of: $0.key), share($0.value)) })
            } header: {
                Text("What helps a sound stick")
            } footer: {
                Text("After she practises a sound this way, how often she gets it right the first time on a later day. Most sounds are practised several ways in a day, and each one is counted.")
            }
            Section {
                if let middle = LearningSummary.middle(summary.repetitions.values.map(Double.init)) {
                    LabeledContent("Usual number of tries", value: middle.formatted(.number.precision(.fractionLength(0...1))))
                }
                rows(summary.repetitions.sorted { ($1.value, $0.key) < ($0.value, $1.key) }.map { ($0.key, "\($0.value)") })
            } header: {
                Text("Repetition")
            } footer: {
                Text("Tries at each sound before she first got it right the first time on a later day.")
            }
            Section {
                rows(summary.help.sorted { $0.value.steps > $1.value.steps }.map { (LearningSummary.name(of: $0.key), help($0.value)) })
            } header: {
                Text("Help")
            } footer: {
                Text("For each kind of screen: wrong picks, times she asked to hear it again, and how long she usually thinks before her first answer.")
            }
        }
        .navigationTitle("How she learns")
        .navigationBarTitleDisplayMode(.inline)
    }

    @ViewBuilder
    private func rows(_ items: [(String, String)]) -> some View {
        if items.isEmpty { Text("Not enough yet") }
        ForEach(items, id: \.0) { LabeledContent($0.0, value: $0.1) }
    }

    private func share(_ share: LearningSummary.Share) -> String {
        share.total == 0 ? "Not yet" : "\(share.right) of \(share.total)"
    }

    private func length(_ minutes: Double) -> String {
        let seconds = Int((minutes * 60).rounded())
        return seconds < 60 ? "\(seconds) sec" : "\(seconds / 60) min \(seconds % 60) sec"
    }

    private func help(_ help: LearningSummary.Help) -> String {
        let thinking = LearningSummary.middle(help.firstAnswers).map { ", \(Int($0.rounded())) sec" } ?? ""
        return "\(help.misses) wrong, \(help.replays) again\(thinking)"
    }
}

struct SettingsView: View {
    @EnvironmentObject private var log: LearningLog
    @EnvironmentObject private var store: ProgressStore
    @EnvironmentObject private var voice: Voice
    @State private var confirmReset = false
    @State private var microphoneDenied = false
    @EnvironmentObject private var watcher: WeatherWatcher
    @State private var locationDenied = false

    private let curriculum = Curriculum.shared

    /// A new name needs building on the sign again.
    private var name: Binding<String> {
        Binding(get: { store.progress.name }, set: { new in
            guard new != store.progress.name else { return }
            store.progress.name = new
            store.progress.nameBuilt = false
        })
    }

    private var listens: Binding<Bool> {
        Binding(get: { store.progress.listens }, set: { on in
            store.progress.listens = on
            guard on else { return }
            Task {
                let allowed = await Listener.askPermission()
                store.progress.listens = allowed
                microphoneDenied = !allowed
            }
        })
    }

    private var now: String {
        if watcher.checked != nil { return watcher.weather.name }
        if !watcher.isAllowed { return "Needs permission, turn off and on" }
        return watcher.isChecking ? "Looking" : "Not known yet"
    }

    private var realWeather: Binding<Bool> {
        Binding(get: { store.progress.realWeather }, set: { on in
            store.progress.realWeather = on
            guard on else { return }
            Task {
                let allowed = await watcher.askPermission()
                store.progress.realWeather = allowed
                locationDenied = !allowed
            }
        })
    }

    var body: some View {
        Form {
            Section {
                TextField("First name", text: name)
                    .textInputAutocapitalization(.words)
                    .autocorrectionDisabled()
            } header: {
                Text("Her name")
            } footer: {
                Text("It goes on the sign in the meadow and stays on this device.")
            }
            Section {
                Toggle("Listening games first", isOn: $store.progress.gentleStart)
                Picker("Start at", selection: $store.progress.startLesson) {
                    ForEach(curriculum.lessons.indices, id: \.self) { Text(title(of: $0)).tag($0) }
                }
                Picker("New visits a day", selection: $store.progress.dailyVisits) {
                    Text("1").tag(1)
                    Text("2").tag(2)
                    Text("3").tag(3)
                    Text("No limit").tag(0)
                }
            } header: {
                Text("Her level")
            } footer: {
                Text("Knowing letter names isn't the same as knowing their sounds. If she can't read short words yet, start at lesson 1 with the listening games on. They only appear when starting at lesson 1.")
            }
            Section {
                Toggle("Listen when it's her turn", isOn: listens)
            } header: {
                Text("Reading aloud")
            } footer: {
                Text("Meadow recognizes words and story lines she reads, with a speech model made for children's voices. Single letter sounds are harder to tell apart, so it plays her voice back next to the right sound. Nothing leaves this device.")
            }
            .alert("Meadow can't use the microphone", isPresented: $microphoneDenied) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("You can allow it in the Settings app, under Meadow.")
            }
            Section {
                Toggle("Match the weather outside", isOn: realWeather)
                if store.progress.realWeather {
                    LabeledContent("Now", value: now)
                }
                Link("Weather data by Open-Meteo.com", destination: URL(string: "https://open-meteo.com/")!)
                    .font(.footnote)
            } header: {
                Text("Weather")
            } footer: {
                Text("When this is on, Meadow sends the device's location, rounded to about 10 km, to Open-Meteo, a weather service. Like any website, it also sees the device's internet address. It deletes its logs after 90 days. Her name, her progress and her voice are never sent. Without a connection, the meadow has its usual sky. Night falls in the meadow either way, a little more exactly when this is on.")
            }
            .alert("Meadow can't see where it is", isPresented: $locationDenied) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("You can allow it in the Settings app, under Meadow. The approximate location is enough.")
            }
            Section("Comfort") {
                Toggle("Soft sounds", isOn: $store.progress.softSounds)
                Toggle("Gentle movement", isOn: $store.progress.gentleMovement)
            }
            Section {
                NavigationLink {
                    RecordView()
                } label: {
                    LabeledContent("Use your own voice") {
                        Text("\(voice.recordedSounds.count) of \(Set(curriculum.graphemes.map(\.sound)).count)")
                    }
                }
            } footer: {
                Text("This is optional. Your recording replaces the app's voice for that sound, which helps if your accent is different. Recordings stay on this device.")
            }
            SavedCopySection()
            Section {
                NavigationLink("Speech model and license") { LicenseView() }
            }
            Section {
                Button("Start over", role: .destructive) { confirmReset = true }
            }
        }
        .navigationTitle("Settings")
        .navigationBarTitleDisplayMode(.inline)
        .confirmationDialog("Clear the meadow?", isPresented: $confirmReset, titleVisibility: .visible) {
            Button("Clear all progress", role: .destructive) {
                var fresh = ReadingProgress()
                fresh.name = store.progress.name
                fresh.askedName = true
                fresh.listens = store.progress.listens
                fresh.askedListening = true
                fresh.realWeather = store.progress.realWeather
                store.progress = fresh
                log.erase()
            }
        } message: {
            Text("Her name and your voice recordings are kept.")
        }
    }

    private func title(of i: Int) -> String {
        let letters = curriculum.lessons[i].graphemes
        return "\(i + 1). " + (letters.isEmpty ? "review" : letters.joined(separator: ", "))
    }
}

/// The speech model's license asks that its terms come with the app.
struct LicenseView: View {
    private let license = Bundle.main.url(forResource: "pasketti-license", withExtension: "txt").flatMap { try? String(contentsOf: $0, encoding: .utf8) } ?? ""

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("Meadow recognizes speech with pasketti-phonetic by DrivenData, made smaller to fit on this device. Using Meadow means agreeing to the use restrictions in Attachment A below.")
                Text(license).font(.footnote).foregroundStyle(Palette.inkSoft)
            }
            .padding(24)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .navigationTitle("Speech model")
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// Saves her progress to a file, or brings it back, for a new phone or a new
/// copy of the app.
struct SavedCopySection: View {
    @EnvironmentObject private var store: ProgressStore
    @EnvironmentObject private var voice: Voice
    @EnvironmentObject private var watcher: WeatherWatcher
    @EnvironmentObject private var log: LearningLog
    @State private var file: SavedCopyFile?
    @State private var isSaving = false
    @State private var isOpening = false
    @State private var found: SavedCopy?
    @State private var isAsking = false
    @State private var message = ""
    @State private var isTelling = false

    var body: some View {
        Section {
            Button("Save a copy", action: save)
                .fileExporter(isPresented: $isSaving, document: file, contentType: .json, defaultFilename: "Meadow copy") { result in
                    file = nil
                    switch result {
                    case .success: tell("The copy is saved. Check that you can see it in the Files app before you delete Meadow.")
                    case .failure: tell("The copy couldn't be saved. Try another place.")
                    }
                }
                .alert(message, isPresented: $isTelling) { Button("OK", role: .cancel) {} }
            Button("Restore a copy") { isOpening = true }
                .fileImporter(isPresented: $isOpening, allowedContentTypes: [.json], onCompletion: open)
                .confirmationDialog("Replace what's in this meadow?", isPresented: $isAsking, titleVisibility: .visible, presenting: found) { copy in
                    Button("Replace with the copy", role: .destructive) { restore(copy) }
                } message: { copy in
                    Text("The copy was saved on \(copy.saved.formatted(date: .long, time: .shortened)). Her progress and your voice recordings here will be replaced.")
                }
        } header: {
            Text("Moving to a new device")
        } footer: {
            Text("A copy holds her name, her progress and your voice recordings. It goes only where you choose to save it, so pick somewhere private, such as iCloud Drive.")
        }
    }

    private func save() {
        guard let made = try? SavedCopyFile(SavedCopy(progress: store.progress, sounds: voice.savedRecordings(), learning: log.sessions)) else {
            return tell("The copy couldn't be made.")
        }
        file = made
        isSaving = true
    }

    private func open(_ result: Result<URL, Error>) {
        do {
            found = try SavedCopy.read(result.get())
            // The file screen has to close before a question can open.
            afterClosing { isAsking = true }
        } catch SavedCopy.Problem.tooNew {
            tell("This copy came from a newer Meadow. Update the app, then try again.")
        } catch {
            tell("That file isn't a Meadow copy.")
        }
    }

    private func restore(_ copy: SavedCopy) {
        voice.restore(copy.sounds)
        log.restore(copy.learning ?? [])
        store.progress = copy.progress
        store.progress.askedName = true
        store.progress.askedListening = true
        tell("Her meadow is back.")
        // A new copy of the app has to ask for the microphone and the place again.
        Task {
            if copy.progress.listens { store.progress.listens = await Listener.askPermission() }
            if copy.progress.realWeather { store.progress.realWeather = await watcher.askPermission() }
        }
    }

    private func tell(_ text: String) {
        message = text
        afterClosing { isTelling = true }
    }

    private func afterClosing(_ action: @escaping @MainActor () -> Void) {
        Task {
            try? await Task.sleep(for: .seconds(0.6))
            action()
        }
    }
}

struct RecordView: View {
    @EnvironmentObject private var voice: Voice

    /// One row per sound: c, k and ck share a recording.
    private var sounds: [(sound: String, spellings: [Grapheme])] {
        var order: [String] = []
        var groups: [String: [Grapheme]] = [:]
        for g in Curriculum.shared.graphemes {
            if groups[g.sound] == nil { order.append(g.sound) }
            groups[g.sound, default: []].append(g)
        }
        return order.map { ($0, groups[$0] ?? []) }
    }

    var body: some View {
        List {
            Section {
                ForEach(sounds, id: \.sound) { row($0.sound, $0.spellings) }
            } header: {
                Text("Say the sound, not the letter's name. Keep it short and clean: “t”, not “tuh”. Stretch the ones that stretch, like “mmm” and “sss”.")
                    .textCase(nil)
                    .font(.subheadline)
                    .padding(.bottom, 8)
            }
        }
        .navigationTitle("Letter sounds")
        .alert("Meadow can't use the microphone", isPresented: $voice.microphoneDenied) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("You can allow it in Settings, under Meadow.")
        }
        .onDisappear {
            voice.finishRecording()
            voice.stop()
        }
    }

    private func row(_ sound: String, _ spellings: [Grapheme]) -> some View {
        let recording = voice.recordingSound == sound
        let recorded = voice.recordedSounds.contains(sound)
        return HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 0) {
                Text(spellings.map(\.text).joined(separator: "  ")).font(.reading(26))
                Text(hint(spellings[0])).font(.footnote).foregroundStyle(Palette.inkSoft)
            }
            Spacer()
            Button { voice.say(.sound(spellings[0].text)) } label: { Image(systemName: "play.circle") }
                .accessibilityLabel("Play")
                .disabled(voice.recordingSound != nil)
            Button { voice.toggleRecording(sound) } label: {
                Image(systemName: recording ? "stop.circle.fill" : recorded ? "checkmark.circle.fill" : "mic.circle")
            }
            .foregroundStyle(recording ? Palette.clay : Palette.sageDeep)
            .accessibilityLabel(recording ? "Stop" : recorded ? "Record again" : "Record")
            .disabled(voice.recordingSound != nil && !recording)
        }
        .font(.title)
        .buttonStyle(.borderless)
        .swipeActions {
            if recorded { Button("Delete", role: .destructive) { voice.deleteRecording(sound) } }
        }
    }

    private func hint(_ g: Grapheme) -> String {
        Voice.example(for: g.text)
    }
}
