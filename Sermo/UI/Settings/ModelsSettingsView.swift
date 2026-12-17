import SwiftUI

struct ModelsSettingsView: View {
    @ObservedObject private var state = AppState.shared
    @ObservedObject private var downloads = ModelDownloads.shared

    @AppStorage(PrefKey.sttModel) private var sttModel = SpeechModelOption.parakeetV3.rawValue
    @AppStorage(PrefKey.language) private var language = "auto"
    @AppStorage(PrefKey.correctionEnabled) private var correctionEnabled = true
    @AppStorage(PrefKey.correctionBackend) private var backend = CorrectionBackend.mlx.rawValue
    @AppStorage(PrefKey.mlxModelId) private var mlxModelId = LLMPreset.defaultModelId
    @AppStorage(PrefKey.openAIBaseURL) private var openAIBaseURL = "http://localhost:11434/v1"
    @AppStorage(PrefKey.openAIModel) private var openAIModel = "qwen3.5:0.8b"
    @AppStorage(PrefKey.correctionPrompt) private var prompt = CorrectionPrompt.defaultSystemPrompt

    // Los campos de texto se editan en borrador y se aplican con un botón,
    // para no recargar el modelo con cada tecla.
    @State private var customRepo = ""
    @State private var urlDraft = ""
    @State private var modelDraft = ""

    var body: some View {
        Form {
            speechSection
            correctionSection
            if correctionEnabled {
                promptSection
            }
        }
        .formStyle(.grouped)
        .onAppear {
            urlDraft = openAIBaseURL
            modelDraft = openAIModel
        }
    }

    // MARK: Voz a texto

    private var speechSection: some View {
        Section {
            ForEach(SpeechModelOption.allCases) { option in
                ModelRow(
                    title: option.title,
                    subtitle: option.subtitle,
                    item: .speech(option),
                    isActive: sttModel == option.rawValue
                ) {
                    sttModel = option.rawValue
                    ModelManager.shared.apply()
                }
            }

            Picker("Idioma", selection: $language) {
                ForEach(DictationLanguage.options, id: \.code) { Text($0.name).tag($0.code) }
            }
            LabeledContent("Estado") { ModelStatusView(status: state.speechStatus) }
        } header: {
            Text("Voz a texto")
        } footer: {
            Text("Se ejecuta con FluidAudio sobre CoreML (Neural Engine). Los modelos se guardan en ~/Library/Application Support/FluidAudio (carpeta compartida con otras apps que usen FluidAudio) y después funciona sin conexión.")
                .font(.caption).foregroundStyle(.secondary)
        }
    }

    // MARK: Corrección

    private var correctionSection: some View {
        Section {
            Toggle("Corregir la transcripción con un LLM", isOn: $correctionEnabled)
                .onChange(of: correctionEnabled) { ModelManager.shared.apply() }

            if correctionEnabled {
                Picker("Motor", selection: $backend) {
                    ForEach(CorrectionBackend.allCases) { Text($0.title).tag($0.rawValue) }
                }
                .onChange(of: backend) { ModelManager.shared.apply() }

                if backend == CorrectionBackend.mlx.rawValue {
                    ForEach(mlxModelIds, id: \.self) { id in
                        let preset = LLMPreset.all.first { $0.id == id }
                        ModelRow(
                            title: preset?.name ?? id,
                            subtitle: preset?.note ?? "Personalizado",
                            item: .mlx(id),
                            isActive: mlxModelId == id
                        ) {
                            mlxModelId = id
                            ModelManager.shared.apply()
                        }
                    }
                    HStack {
                        TextField("Otro modelo", text: $customRepo, prompt: Text("mlx-community/…"))
                            .onSubmit(downloadCustom)
                        Button("Descargar", action: downloadCustom)
                            .disabled(customRepoId.isEmpty || mlxModelIds.contains(customRepoId))
                    }
                } else {
                    TextField("URL base", text: $urlDraft, prompt: Text("http://localhost:11434/v1"))
                    HStack {
                        TextField("Modelo", text: $modelDraft, prompt: Text("qwen3.5:0.8b"))
                        Button("Aplicar") {
                            openAIBaseURL = urlDraft
                            openAIModel = modelDraft
                            ModelManager.shared.apply()
                        }
                        .disabled(urlDraft == openAIBaseURL && modelDraft == openAIModel)
                    }
                }
                LabeledContent("Estado") { ModelStatusView(status: state.correctorStatus) }
            }
        } header: {
            Text("Corrección")
        } footer: {
            if correctionEnabled {
                Text(backend == CorrectionBackend.mlx.rawValue
                     ? "Cualquier modelo MLX de Hugging Face con arquitectura soportada (Qwen, Gemma, Llama, Phi, Mistral…). Se guardan en ~/.cache/huggingface."
                     : "Cualquier servidor con API compatible con OpenAI. Ollama: http://localhost:11434/v1 · LM Studio: http://localhost:1234/v1 · llama-server: http://localhost:8080/v1")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    /// Sugeridos, el que está en uso y cualquier otro MLX descargado o descargándose.
    private var mlxModelIds: [String] {
        _ = downloads.diskRevision
        var ids = LLMPreset.all.map(\.id)
        let extra = [mlxModelId] + ModelStorage.downloadedMLXModelIds() + downloads.downloadingMLXModelIds.sorted()
        for id in extra where !ids.contains(id) { ids.append(id) }
        return ids
    }

    private var customRepoId: String {
        customRepo.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func downloadCustom() {
        let id = customRepoId
        guard !id.isEmpty, !mlxModelIds.contains(id) else { return }
        downloads.download(.mlx(id))
        customRepo = ""
    }

    // MARK: Prompt

    private var promptSection: some View {
        Section {
            TextEditor(text: $prompt)
                .font(.system(.body, design: .monospaced))
                .frame(minHeight: 220)
            HStack {
                Spacer()
                Button("Restaurar por defecto") { prompt = CorrectionPrompt.defaultSystemPrompt }
                    .disabled(prompt == CorrectionPrompt.defaultSystemPrompt)
            }
        } header: {
            Text("Instrucciones del corrector")
        } footer: {
            Text("La transcripción se envía como mensaje del usuario entre etiquetas <transcripcion>. Las palabras del Diccionario se añaden al final de estas instrucciones.")
                .font(.caption).foregroundStyle(.secondary)
        }
    }
}

/// Fila de un modelo: indica si está en uso y ofrece descargar, cancelar, usar o eliminar.
/// Nada se descarga ni se cancela sin pulsar el botón correspondiente.
private struct ModelRow: View {
    let title: String
    let subtitle: String
    let item: ModelItem
    let isActive: Bool
    let onUse: () -> Void

    @ObservedObject private var downloads = ModelDownloads.shared
    @State private var confirmingDelete = false

    private var isDownloaded: Bool {
        _ = downloads.diskRevision
        return ModelStorage.isDownloaded(item)
    }

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: isActive ? "checkmark.circle.fill" : "circle")
                .foregroundStyle(isActive ? Color.accentColor : Color.secondary.opacity(0.4))
                .font(.system(size: 14))
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                Text(subtitle).font(.caption).foregroundStyle(.secondary)
                if let error = downloads.errors[item] {
                    Text(error).font(.caption).foregroundStyle(.orange).lineLimit(2)
                }
            }
            Spacer(minLength: 12)
            trailing
        }
        .confirmationDialog("¿Eliminar \(title)?", isPresented: $confirmingDelete) {
            Button("Eliminar", role: .destructive) { downloads.delete(item) }
        } message: {
            Text("Se liberarán \(ByteCountFormatter.string(fromByteCount: ModelStorage.diskSize(item), countStyle: .file)). Podrás volver a descargarlo cuando quieras.")
        }
    }

    @ViewBuilder
    private var trailing: some View {
        if downloads.isDownloading(item) {
            HStack(spacing: 8) {
                let fraction = downloads.progress[item] ?? 0
                if fraction > 0 {
                    ProgressView(value: fraction).frame(width: 90)
                } else {
                    ProgressView().controlSize(.small)
                }
                Button {
                    downloads.cancel(item)
                } label: {
                    Image(systemName: "xmark.circle.fill")
                }
                .buttonStyle(.borderless)
                .foregroundStyle(.secondary)
                .help("Cancelar la descarga")
            }
        } else if isActive {
            Text("En uso").foregroundStyle(.secondary)
        } else if isDownloaded {
            HStack(spacing: 8) {
                Button("Usar", action: onUse)
                Button {
                    confirmingDelete = true
                } label: {
                    Image(systemName: "trash")
                }
                .buttonStyle(.borderless)
                .foregroundStyle(.secondary)
                .help("Eliminar del disco")
            }
        } else {
            Button("Descargar") { downloads.download(item) }
        }
    }
}
