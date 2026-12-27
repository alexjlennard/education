import SwiftUI

struct GrownUpsView: View {
    @EnvironmentObject private var store: ProgressStore
    @EnvironmentObject private var voice: Voice
    @Environment(\.dismiss) private var dismiss
    @State private var confirmReset = false

    private let curriculum = Curriculum.shared

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Start at", selection: $store.progress.startLesson) {
                        ForEach(curriculum.lessons.indices, id: \.self) { Text(name($0)).tag($0) }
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
                    Text("If she knows letter names but can't read short words yet, start at lesson 1, which teaches their sounds. Each lesson takes two or three short visits, on whatever days suit you.")
                }
                Section("Comfort") {
                    Toggle("Soft sounds", isOn: $store.progress.softSounds)
                    Toggle("Gentle movement", isOn: $store.progress.gentleMovement)
                }
                Section("Practising now") {
                    let needs = store.progress.needsPractice.sorted { ($1.value, $0.key) < ($0.value, $1.key) }
                    if needs.isEmpty {
                        Text("Nothing has been tricky lately.").foregroundStyle(Palette.inkSoft)
                    } else {
                        Text(needs.map(\.key).joined(separator: "   ")).font(.reading(28))
                    }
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
                Section {
                    Button("Start over", role: .destructive) { confirmReset = true }
                }
            }
            .navigationTitle("Grown-ups")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
            .confirmationDialog("Clear the meadow?", isPresented: $confirmReset, titleVisibility: .visible) {
                Button("Clear all progress", role: .destructive) { store.progress = ReadingProgress() }
            } message: {
                Text("Your voice recordings are kept.")
            }
        }
    }

    private func name(_ i: Int) -> String {
        let letters = curriculum.lessons[i].graphemes
        return "\(i + 1). " + (letters.isEmpty ? "review" : letters.joined(separator: ", "))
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
