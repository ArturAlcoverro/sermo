import SwiftUI

/// El selector y los ajustes del motor comparten el formulario y el desplazamiento de General.
struct TranscriptionSections: View {
    let busy: Bool
    @ObservedObject private var service = TranscriptionService.shared
    @AppStorage(PrefKey.language) private var cloudLanguage = Preferences.defaultLanguage
    @State private var cloudError: TranscriptionError?

    private var choice: EngineChoice { service.choice }

    var body: some View {
        Section {
            HStack(spacing: 10) {
                ForEach(TranscriptionSource.allCases) { source in
                    sourceButton(source)
                }
            }
            .disabled(busy)
            .padding(.vertical, 3)

            if choice.source == .chatGPT { cloudSettings }
        } header: {
            Text(localized("Transcription"))
        } footer: {
            if busy {
                Text(localized("You can switch engines when dictation ends."))
            } else if choice.source == .chatGPT {
                Text(LocalizedStringKey(localized("When you finish, Sermo sends the recording to ChatGPT through [codex-asr](https://github.com/Wangnov/codex-asr), an unofficial tool that uses your Codex session. Press Esc to cancel before sending.")))
            } else {
                Text(localized("Audio and text stay on this Mac."))
            }
        }
        .onChange(of: choice.source, initial: true) { checkSession() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            checkSession()
        }

        if choice.source == .local {
            LocalModelSections(busy: busy)
        }
    }

    private func checkSession() {
        cloudError = choice.source == .chatGPT ? CodexASR.bundled.setupError : nil
    }

    @ViewBuilder private var cloudSettings: some View {
        HStack {
            Label(localized("ChatGPT account"), systemImage: "person.crop.circle")
            Spacer()
            if let cloudError {
                Text(cloudError.localizedDescription).foregroundStyle(.orange).font(.callout)
            } else {
                Label(localized("Session detected"), systemImage: "checkmark.circle.fill")
                    .foregroundStyle(.secondary).labelStyle(.titleAndIcon)
            }
        }
        Picker(localized("Dictation language"), selection: $cloudLanguage) {
            ForEach(Preferences.languages, id: \.0) { code, title in Text(title).tag(code) }
        }.disabled(busy)
        if cloudError != nil {
            Link(localized("How to sign in to Codex"), destination: URL(string: "https://developers.openai.com/codex/auth/")!)
        }
    }

    private func sourceButton(_ source: TranscriptionSource) -> some View {
        let active = choice.source == source
        return Button {
            service.changeSource(source)
        } label: {
            HStack(spacing: 11) {
                Image(systemName: source.icon)
                    .font(.system(size: 20, weight: .medium))
                    .foregroundStyle(active ? Color.accentColor : .secondary)
                    .frame(width: 28)
                VStack(alignment: .leading, spacing: 3) {
                    Text(source.title).font(.headline)
                    Text(source == .chatGPT ? localized("Codex session") : localized("Offline"))
                        .foregroundStyle(.secondary).font(.callout)
                }
                Spacer(minLength: 0)
                Image(systemName: active ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(active ? Color.accentColor : Color.secondary.opacity(0.45))
            }
            .padding(.horizontal, 15)
            .frame(maxWidth: .infinity, minHeight: 68)
            .background(active ? Color.accentColor.opacity(0.10) : .primary.opacity(0.045),
                        in: RoundedRectangle(cornerRadius: 13))
            .overlay {
                RoundedRectangle(cornerRadius: 13)
                    .strokeBorder(active ? Color.accentColor : .primary.opacity(0.1), lineWidth: active ? 1.5 : 1)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(source.title)
        .accessibilityAddTraits(active ? .isSelected : [])
    }
}

private struct LocalModelSections: View {
    let busy: Bool
    @ObservedObject private var service = TranscriptionService.shared
    @ObservedObject private var downloads = ModelDownloads.shared
    @State private var moreCorrectors = false
    @State private var installed: Set<ModelItem>?

    private var choice: EngineChoice { service.choice }

    private func binding<Value>(_ key: WritableKeyPath<EngineChoice, Value>) -> Binding<Value> {
        Binding(get: { choice[keyPath: key] }, set: { value in
            var next = choice
            next[keyPath: key] = value
            service.select(next)
        })
    }

    var body: some View {
        speechModels.task(id: downloads.diskRevision) {
            // Leer los índices de los modelos una vez, fuera de la interfaz. Ni el
            // desplazamiento ni el progreso de una descarga deben volver a leerlos.
            let items = await Task.detached(priority: .userInitiated) {
                let speech = SpeechModelOption.allCases.map(ModelItem.speech)
                let correctors = LLMPreset.all.map { ModelItem.mlx($0.id) }
                return Set((speech + correctors).filter(ModelStorage.isDownloaded))
            }.value
            guard !Task.isCancelled, choice.source == .local else { return }
            installed = items
            if !busy, case .failed = service.status, items.contains(.speech(choice.model)) {
                service.prepare()
            }
        }
        correction
    }

    private var speechModels: some View {
        Section {
            ForEach(SpeechModelOption.allCases) { option in
                ModelActionRow(item: .speech(option), installed: installed?.contains(.speech(option)),
                               title: option.title, detail: option.subtitle,
                               selected: choice.model == option, busy: busy) {
                    binding(\.model).wrappedValue = option
                }
            }
            if choice.model == .parakeetV2 {
                LabeledContent(localized("Dictation language"), value: localized("English"))
            } else {
                Picker(localized("Dictation language"), selection: binding(\.language)) {
                    ForEach(DictationLanguage.options, id: \.code) { code, name in Text(name).tag(code) }
                }.disabled(busy)
            }
        } header: {
            HStack {
                Text(localized("Speech model"))
                Spacer()
                switch service.status {
                case .ready: Label(localized("Ready"), systemImage: "checkmark.circle.fill").foregroundStyle(.green)
                case .loading: HStack { ProgressView().controlSize(.small); Text(localized("Preparing…")) }
                default: EmptyView()
                }
            }
        } footer: {
            if case .failed(let reason) = service.status {
                HStack {
                    Text(reason.localizedDescription).foregroundStyle(.orange)
                    if installed?.contains(.speech(choice.model)) == true {
                        Button(localized("Retry")) { service.prepare() }.disabled(busy)
                    }
                }
            } else {
                Text(localized("Download a model once. Sermo reuses models already on this Mac."))
            }
        }
    }

    private var correction: some View {
        let correctors = LLMPreset.all.filter { installed?.contains(.mlx($0.id)) == true }
        return Section {
            Picker(localized("Cleanup model"), selection: binding(\.corrector)) {
                Text(localized("Off")).tag(nil as String?)
                ForEach(correctors) { option in Text(option.name).tag(Optional(option.id)) }
                if let id = choice.corrector, !correctors.contains(where: { $0.id == id }) {
                    Text(installed == nil ? localized("Checking…") : localized("Unavailable")).tag(Optional(id))
                }
            }.disabled(busy || installed == nil)
            if let warning = service.correctionWarning {
                Text(warning).font(.callout).foregroundStyle(.orange)
            }
            DisclosureGroup(localized("Available cleanup models"), isExpanded: $moreCorrectors) {
                ForEach(LLMPreset.all) { preset in
                    ModelActionRow(item: .mlx(preset.id), installed: installed?.contains(.mlx(preset.id)),
                                   title: preset.name, detail: preset.note,
                                   selected: choice.corrector == preset.id, busy: busy) {
                        binding(\.corrector).wrappedValue = preset.id
                    }
                }
            }
        } header: {
            Text(localized("On-device text cleanup"))
        } footer: {
            Text(localized("An optional second model fixes punctuation and removes filler words. This may take a little longer."))
        }
    }
}

private struct ModelActionRow: View {
    let item: ModelItem
    let installed: Bool?
    let title: String
    let detail: String
    let selected: Bool
    let busy: Bool
    let use: () -> Void
    @ObservedObject private var downloads = ModelDownloads.shared
    @State private var confirmRemoval = false

    var body: some View {
        let isSelected = selected && installed == true
        HStack(spacing: 10) {
            Image(systemName: isSelected ? "checkmark.circle.fill" : "waveform")
                .foregroundStyle(isSelected ? Color.accentColor : .secondary)
                .frame(width: 18).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).fontWeight(isSelected ? .medium : .regular)
                Text(detail).font(.caption).foregroundStyle(.secondary)
                if downloads.errors[item] != nil {
                    Text(localized("Couldn’t complete the operation. Check your connection and free disk space."))
                        .font(.caption).foregroundStyle(.orange)
                }
            }
            Spacer(minLength: 6)
            if downloads.isDownloading(item) {
                let fraction = downloads.progress[item] ?? 0
                if fraction > 0 { ProgressView(value: fraction).frame(width: 76) }
                else { ProgressView().controlSize(.small) }
                Button { downloads.cancel(item) } label: { Image(systemName: "xmark.circle.fill") }
                    .buttonStyle(.borderless).help(localized("Cancel download of \(title)"))
                    .accessibilityLabel(localized("Cancel download of \(title)"))
            } else if installed == nil {
                Color.clear.frame(width: 76, height: 20)
            } else if installed == false {
                Button(localized("Download")) { downloads.download(item) }
                    .accessibilityLabel(localized("Download \(title)"))
            } else if selected {
                Text(localized("Selected")).foregroundStyle(.secondary).font(.callout)
            } else {
                Button(localized("Use"), action: use).disabled(busy).accessibilityLabel(localized("Use \(title)"))
                Button { confirmRemoval = true } label: { Image(systemName: "trash") }
                    .buttonStyle(.borderless).foregroundStyle(.secondary)
                    .disabled(busy).help(localized("Move to Trash")).accessibilityLabel(localized("Move \(title) to Trash"))
            }
        }
        .padding(.vertical, 3)
        .confirmationDialog(localized("Move \(title) to Trash?"), isPresented: $confirmRemoval) {
            Button(localized("Move to Trash"), role: .destructive) {
                guard !selected, !AppState.shared.phase.isBusy else { return }
                downloads.delete(item)
            }
        } message: {
            Text(localized("Other apps that use this model will need to download it again."))
        }
    }
}
