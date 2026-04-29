import Combine
import Foundation

#if canImport(GameplayKit)
import GameplayKit
private typealias PomodoroBaseState = GKState
private typealias PomodoroPreviousState = GKState
#else
private typealias PomodoroBaseState = WatchCompatibleState
private typealias PomodoroPreviousState = WatchCompatibleState

private class WatchCompatibleState: NSObject {
    func didEnter(from previousState: WatchCompatibleState?) {}
    func isValidNextState(_ stateClass: AnyClass) -> Bool { true }
}

private final class GKStateMachine {
    private let states: [WatchCompatibleState]
    private var currentState: WatchCompatibleState?

    init(states: [WatchCompatibleState]) {
        self.states = states
    }

    @discardableResult
    func enter(_ stateClass: AnyClass) -> Bool {
        guard let nextState = states.first(where: { type(of: $0) == stateClass }) else {
            return false
        }

        if let currentState, !currentState.isValidNextState(stateClass) {
            return false
        }

        let previousState = currentState
        currentState = nextState
        nextState.didEnter(from: previousState)
        return true
    }
}
#endif

public enum PomodoroPhase: String, CaseIterable, Identifiable, Equatable {
    case idle
    case focus
    case shortBreak
    case longBreak
    case paused
    case finished

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .idle: "Ready"
        case .focus: "Focus"
        case .shortBreak: "Short Break"
        case .longBreak: "Long Break"
        case .paused: "Paused"
        case .finished: "Complete"
        }
    }

    public var prompt: String {
        switch self {
        case .idle: "Settle in and start a clean session."
        case .focus: "Protect this block from distractions."
        case .shortBreak: "Reset your eyes and shoulders."
        case .longBreak: "Step away and recharge properly."
        case .paused: "Paused. Resume when you are ready."
        case .finished: "Session set complete."
        }
    }
}

public struct PomodoroConfiguration: Equatable, Sendable {
    public var focusSeconds: Int
    public var shortBreakSeconds: Int
    public var longBreakSeconds: Int
    public var roundsBeforeLongBreak: Int
    public var totalFocusRounds: Int

    public init(
        focusSeconds: Int = 25 * 60,
        shortBreakSeconds: Int = 5 * 60,
        longBreakSeconds: Int = 15 * 60,
        roundsBeforeLongBreak: Int = 4,
        totalFocusRounds: Int = 4
    ) {
        self.focusSeconds = focusSeconds
        self.shortBreakSeconds = shortBreakSeconds
        self.longBreakSeconds = longBreakSeconds
        self.roundsBeforeLongBreak = max(1, roundsBeforeLongBreak)
        self.totalFocusRounds = max(1, totalFocusRounds)
    }
}

public final class PomodoroSession: NSObject, ObservableObject {
    @Published public private(set) var phase: PomodoroPhase = .idle
    @Published public private(set) var previousActivePhase: PomodoroPhase = .focus
    @Published public fileprivate(set) var secondsRemaining: Int
    @Published public private(set) var completedFocusRounds: Int = 0
    @Published public private(set) var isRunning = false

    public let configuration: PomodoroConfiguration

    private var timer: Timer?
    private var machine: GKStateMachine!

    public init(configuration: PomodoroConfiguration = PomodoroConfiguration()) {
        self.configuration = configuration
        self.secondsRemaining = configuration.focusSeconds
        super.init()
        machine = GKStateMachine(states: [
            IdleTimerState(session: self),
            FocusTimerState(session: self),
            ShortBreakTimerState(session: self),
            LongBreakTimerState(session: self),
            PausedTimerState(session: self),
            FinishedTimerState(session: self)
        ])
        machine.enter(IdleTimerState.self)
    }

    deinit {
        timer?.invalidate()
    }

    public var totalSecondsForCurrentPhase: Int {
        duration(for: phase == .paused ? previousActivePhase : phase)
    }

    public var progress: Double {
        let total = max(1, totalSecondsForCurrentPhase)
        return 1 - (Double(secondsRemaining) / Double(total))
    }

    public var roundLabel: String {
        "\(min(completedFocusRounds + (phase == .finished ? 0 : 1), configuration.totalFocusRounds)) / \(configuration.totalFocusRounds)"
    }

    public var timeText: String {
        let minutes = secondsRemaining / 60
        let seconds = secondsRemaining % 60
        return String(format: "%02d:%02d", minutes, seconds)
    }

    public func start() {
        completedFocusRounds = 0
        enter(FocusTimerState.self)
    }

    public func pause() {
        guard isRunning else { return }
        previousActivePhase = phase
        enter(PausedTimerState.self)
    }

    public func resume() {
        guard phase == .paused else { return }
        switch previousActivePhase {
        case .focus: enter(FocusTimerState.self, resetDuration: false)
        case .shortBreak: enter(ShortBreakTimerState.self, resetDuration: false)
        case .longBreak: enter(LongBreakTimerState.self, resetDuration: false)
        default: enter(FocusTimerState.self, resetDuration: false)
        }
    }

    public func skip() {
        guard phase == .focus || phase == .shortBreak || phase == .longBreak || phase == .paused else { return }
        completeCurrentPhase()
    }

    public func reset() {
        completedFocusRounds = 0
        secondsRemaining = configuration.focusSeconds
        enter(IdleTimerState.self)
    }

    fileprivate func configure(phase: PomodoroPhase, resetDuration: Bool) {
        self.phase = phase
        if phase != .paused, phase != .idle, phase != .finished {
            previousActivePhase = phase
        }
        if resetDuration {
            secondsRemaining = duration(for: phase)
        }
    }

    fileprivate func startClock() {
        isRunning = true
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            self?.tick()
        }
    }

    fileprivate func stopClock() {
        isRunning = false
        timer?.invalidate()
        timer = nil
    }

    private func tick() {
        guard isRunning else { return }
        guard secondsRemaining > 0 else {
            completeCurrentPhase()
            return
        }

        secondsRemaining -= 1
        if secondsRemaining == 0 {
            completeCurrentPhase()
        }
    }

    private func completeCurrentPhase() {
        let activePhase = phase == .paused ? previousActivePhase : phase

        switch activePhase {
        case .focus:
            completedFocusRounds += 1
            if completedFocusRounds >= configuration.totalFocusRounds {
                enter(FinishedTimerState.self)
            } else if completedFocusRounds % configuration.roundsBeforeLongBreak == 0 {
                enter(LongBreakTimerState.self)
            } else {
                enter(ShortBreakTimerState.self)
            }
        case .shortBreak, .longBreak:
            enter(FocusTimerState.self)
        default:
            enter(FocusTimerState.self)
        }
    }

    private func enter(_ stateClass: AnyClass, resetDuration: Bool = true) {
        nextStateShouldResetDuration = resetDuration
        machine.enter(stateClass)
        nextStateShouldResetDuration = true
    }

    fileprivate var nextStateShouldResetDuration = true

    private func duration(for phase: PomodoroPhase) -> Int {
        switch phase {
        case .focus: configuration.focusSeconds
        case .shortBreak: configuration.shortBreakSeconds
        case .longBreak: configuration.longBreakSeconds
        case .idle, .paused, .finished: configuration.focusSeconds
        }
    }
}

private class PomodoroTimerState: PomodoroBaseState {
    unowned let session: PomodoroSession

    init(session: PomodoroSession) {
        self.session = session
        super.init()
    }

    func activate(_ phase: PomodoroPhase, runsClock: Bool) {
        session.configure(phase: phase, resetDuration: session.nextStateShouldResetDuration)
        runsClock ? session.startClock() : session.stopClock()
    }
}

private final class IdleTimerState: PomodoroTimerState {
    override func didEnter(from previousState: PomodoroPreviousState?) {
        activate(.idle, runsClock: false)
    }

    override func isValidNextState(_ stateClass: AnyClass) -> Bool {
        stateClass == FocusTimerState.self
    }
}

private final class FocusTimerState: PomodoroTimerState {
    override func didEnter(from previousState: PomodoroPreviousState?) {
        activate(.focus, runsClock: true)
    }

    override func isValidNextState(_ stateClass: AnyClass) -> Bool {
        stateClass == ShortBreakTimerState.self ||
            stateClass == LongBreakTimerState.self ||
            stateClass == PausedTimerState.self ||
            stateClass == FinishedTimerState.self
    }
}

private final class ShortBreakTimerState: PomodoroTimerState {
    override func didEnter(from previousState: PomodoroPreviousState?) {
        activate(.shortBreak, runsClock: true)
    }

    override func isValidNextState(_ stateClass: AnyClass) -> Bool {
        stateClass == FocusTimerState.self || stateClass == PausedTimerState.self
    }
}

private final class LongBreakTimerState: PomodoroTimerState {
    override func didEnter(from previousState: PomodoroPreviousState?) {
        activate(.longBreak, runsClock: true)
    }

    override func isValidNextState(_ stateClass: AnyClass) -> Bool {
        stateClass == FocusTimerState.self || stateClass == PausedTimerState.self
    }
}

private final class PausedTimerState: PomodoroTimerState {
    override func didEnter(from previousState: PomodoroPreviousState?) {
        activate(.paused, runsClock: false)
    }

    override func isValidNextState(_ stateClass: AnyClass) -> Bool {
        stateClass == FocusTimerState.self ||
            stateClass == ShortBreakTimerState.self ||
            stateClass == LongBreakTimerState.self ||
            stateClass == FinishedTimerState.self
    }
}

private final class FinishedTimerState: PomodoroTimerState {
    override func didEnter(from previousState: PomodoroPreviousState?) {
        activate(.finished, runsClock: false)
        session.secondsRemaining = 0
    }

    override func isValidNextState(_ stateClass: AnyClass) -> Bool {
        stateClass == FocusTimerState.self || stateClass == IdleTimerState.self
    }
}
