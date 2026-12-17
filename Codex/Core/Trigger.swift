import Foundation

struct Trigger {
    enum Action: Equatable { case start, finish, waitForHold, cancel, none }
    static let holdDelay: TimeInterval = 0.18
    static let doubleTapWindow: TimeInterval = 0.4

    private enum Press {
        case pending, recording, latched, stopOnRelease, ignored
    }
    private var pressState: Press?
    private var down: TimeInterval = 0
    private var firstTap: TimeInterval?
    private var heldMode: TriggerMode?

    var pending: Bool { pressState == .pending }

    mutating func press(at now: TimeInterval, mode: TriggerMode, recording: Bool,
                        standalone: Bool = false) -> Action {
        guard pressState == nil else { return .none }
        down = now
        heldMode = mode
        if recording {
            firstTap = nil
            // Espera a soltar el modificador para distinguir un toque de ⌥ + otra tecla.
            pressState = standalone ? .stopOnRelease : .ignored
            return standalone ? .none : .finish
        }
        let second = firstTap.map { now - $0 >= 0 && now - $0 <= Self.doubleTapWindow } ?? false
        firstTap = nil
        if mode == .holdAndDoubleTap || mode == .doubleTap {
            if second {
                pressState = .latched
                return .start
            }
            if mode == .holdAndDoubleTap {
                pressState = .pending
                return .waitForHold
            }
            firstTap = now
            pressState = .ignored
            return .none
        }
        pressState = .recording
        return .start
    }

    mutating func holdElapsed() -> Action {
        guard pending else { return .none }
        pressState = .recording
        return .start
    }

    mutating func release(at now: TimeInterval) -> Action {
        defer { pressState = nil; heldMode = nil }
        switch pressState {
        case .pending:
            firstTap = now
            return .none
        case .stopOnRelease: return .finish
        case .recording:
            if heldMode == .automatic && now - down < 0.35 { return .none }
            return heldMode == .toggle ? .none : .finish
        case .latched, .ignored, nil: return .none
        }
    }

    /// Una combinación de teclas nunca envía el dictado. Si estaba en manos libres
    /// antes de pulsar el modificador, conserva la grabación en curso.
    mutating func chord() -> Action {
        defer { self = Trigger() }
        return pressState == .recording || pressState == .latched ? .cancel : .none
    }
}
