import Foundation

/// La grabadora y el analizador local comparten PCM mono de 16 kHz.
enum PCM {
    static let rate = 16_000
    static let maximum = rate * 60 * 10
    static let minimum = rate * 3 / 10

    static func wav(_ samples: [Int16]) -> Data {
        let bytes = UInt32(samples.count * MemoryLayout<Int16>.stride)
        var data = Data(capacity: 44 + Int(bytes))
        func write<T: FixedWidthInteger>(_ x: T) {
            var value = x.littleEndian
            withUnsafeBytes(of: &value) { data.append(contentsOf: $0) }
        }
        data.append(contentsOf: "RIFF".utf8)
        write(36 + bytes)
        data.append(contentsOf: "WAVEfmt ".utf8)
        write(UInt32(16))
        write(UInt16(1))
        write(UInt16(1))
        write(UInt32(rate))
        write(UInt32(rate * 2))
        write(UInt16(2))
        write(UInt16(16))
        data.append(contentsOf: "data".utf8)
        write(bytes)
        samples.withUnsafeBytes { data.append(contentsOf: $0) } // Apple Silicon es little-endian.
        return data
    }
}

enum TranscriptionError: LocalizedError, Equatable {
    case missingTool, session, network, limit, service, invalid, silent, audio, tooShort

    var errorDescription: String? {
        switch self {
        case .missingTool: "Falta codex-asr. Vuelve a instalar Sermo."
        case .session: "Abre Codex y vuelve a iniciar sesión con ChatGPT."
        case .network: "No se pudo conectar con ChatGPT. Comprueba tu conexión."
        case .limit: "ChatGPT ha alcanzado el límite de uso. Inténtalo más tarde."
        case .service: "ChatGPT no pudo transcribir el audio. Vuelve a intentarlo."
        case .invalid: "La respuesta de la transcripción no tiene el formato esperado."
        case .silent: "No se ha detectado voz. Comprueba el micrófono."
        case .audio: "No se pudo leer el audio del micrófono."
        case .tooShort: "Grabación demasiado corta."
        }
    }

    static func classify(_ diagnostic: String) -> Self {
        let lower = diagnostic.lowercased()
        if lower.contains("http 429") { return .limit }
        if ["http 401", "http 403", "auth.json", "access_token", "access token", "bearer", "jwt"]
            .contains(where: lower.contains) { return .session }
        if ["timed out", "timeout", "connect", "dns", "sending request", "network"]
            .contains(where: lower.contains) { return .network }
        return .service
    }
}

struct CodexASR: Sendable {
    let executable: URL
    let authFile: URL
    private struct Response: Decodable { let text: String }

    static var bundled: Self {
        let base = Bundle.main.bundleURL.appendingPathComponent("Contents/MacOS")
        let home = ProcessInfo.processInfo.environment["CODEX_HOME"].flatMap {
            $0.isEmpty ? nil : URL(fileURLWithPath: $0)
        } ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".codex")
        return Self(executable: base.appendingPathComponent("codex-asr"),
                    authFile: home.appendingPathComponent("auth.json"))
    }

    // Solo codex-asr abre las credenciales. La interfaz nunca lee ni almacena el token.
    var setupError: TranscriptionError? {
        let fm = FileManager.default
        if !fm.isExecutableFile(atPath: executable.path) { return .missingTool }
        if !fm.isReadableFile(atPath: authFile.path) { return .session }
        return nil
    }

    func arguments(language: String) -> [String] {
        var args = ["transcribe", "/dev/stdin", "--filename", "dictado.wav", "--content-type", "audio/wav",
                    "--no-silk-decode", "--json", "--auth-file", authFile.path,
                    "--connect-timeout-seconds", "12", "--request-timeout-seconds", "150"]
        if language != "auto" { args += ["--language", language] }
        return args
    }

    func transcribe(_ samples: [Int16], language: String) async throws -> String {
        guard samples.count >= PCM.minimum else { throw TranscriptionError.tooShort }
        guard samples.contains(where: { $0.magnitude > 12 }) else { throw TranscriptionError.silent }
        if let setupError { throw setupError }
        try Task.checkCancellation()
        let call = ASRProcess()
        let wav = PCM.wav(samples)
        let args = arguments(language: language)
        let data = try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Data, Error>) in
                DispatchQueue.global(qos: .userInitiated).async {
                    continuation.resume(with: Result { try call.run(executable, args: args, input: wav) })
                }
            }
        } onCancel: { call.cancel() }
        try Task.checkCancellation()
        guard let result = try? JSONDecoder().decode(Response.self, from: data) else {
            throw TranscriptionError.invalid
        }
        let text = result.text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { throw TranscriptionError.silent }
        return text
    }
}

/// Una ejecución por dictado. Mientras esté en curso se puede interrumpir incluso desde Esc.
/// El ayudante lee el WAV entero antes de emitir la respuesta. Ningún audio se escribe a disco.
private final class ASRProcess: @unchecked Sendable {
    private let lock = NSLock()
    private let process = Process()
    private var cancelled = false

    func cancel() {
        lock.withLock {
            cancelled = true
            if process.isRunning { process.terminate() }
        }
    }

    func run(_ url: URL, args: [String], input: Data) throws -> Data {
        let source = Pipe()
        let output = Pipe()
        let writer = source.fileHandleForWriting
        _ = fcntl(writer.fileDescriptor, F_SETNOSIGPIPE, 1)
        process.executableURL = url
        process.arguments = args
        process.environment = ["HOME": FileManager.default.homeDirectoryForCurrentUser.path]
        process.standardInput = source
        process.standardOutput = output
        process.standardError = output
        try lock.withLock {
            guard !cancelled else { throw CancellationError() }
            do { try process.run() } catch { throw TranscriptionError.missingTool }
        }
        // Un fallo de autenticación puede cerrar stdin antes de que terminemos de escribir.
        let wroteAll = (try? writer.write(contentsOf: input)) != nil
        try? writer.close()
        let data = try output.fileHandleForReading.readToEnd() ?? Data()
        process.waitUntilExit()
        if lock.withLock({ cancelled }) { throw CancellationError() }
        guard process.terminationStatus == 0, wroteAll else {
            // Nunca presentamos ni registramos el cuerpo del error de red.
            throw TranscriptionError.classify(String(decoding: data.prefix(2048), as: UTF8.self))
        }
        return data
    }
}
