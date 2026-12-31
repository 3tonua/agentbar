import Foundation

public enum ProviderID: String, Codable, Sendable, CaseIterable, Hashable {
    case claude
    case grok
    case codex
    case runner

    public var displayName: String {
        switch self {
        case .claude: "Claude Code"
        case .grok: "Grok Build"
        case .codex: "Codex"
        case .runner: "CLI runner"
        }
    }

    public var shortName: String {
        switch self {
        case .claude: "Claude"
        case .grok: "Grok"
        case .codex: "Codex"
        case .runner: "Runner"
        }
    }
}

public enum SessionState: String, Codable, Sendable, CaseIterable, Hashable {
    case running
    case needsApproval
    case needsInput
    case finished
    case failed
    case unknown
    case stale

    public var needsAttention: Bool {
        switch self {
        case .needsApproval, .needsInput, .failed, .finished:
            true
        case .running, .unknown, .stale:
            false
        }
    }

    public var isTerminal: Bool {
        self == .finished || self == .failed
    }

    public var shortLabel: String {
        switch self {
        case .running: "Running"
        case .needsApproval: "Needs approval"
        case .needsInput: "Needs input"
        case .finished: "Finished"
        case .failed: "Failed"
        case .unknown: "Unknown"
        case .stale: "Stale"
        }
    }
}

public enum EventKind: String, Codable, Sendable, Hashable {
    case sessionStarted
    case running
    case needsApproval
    case needsInput
    case turnCompleted
    case sessionEnded
    case failed
    case unknown
}

public struct AgentEvent: Codable, Sendable, Hashable, Identifiable {
    public var id: String { eventID }
    public var provider: ProviderID
    public var sessionID: String
    public var project: String
    public var kind: EventKind
    public var eventID: String
    public var timestamp: Date
    public var safeLink: String?
    public var sourceEvent: String
    public var detail: String?

    public init(
        provider: ProviderID,
        sessionID: String,
        project: String,
        kind: EventKind,
        eventID: String,
        timestamp: Date,
        safeLink: String? = nil,
        sourceEvent: String,
        detail: String? = nil
    ) {
        self.provider = provider
        self.sessionID = sessionID
        self.project = project
        self.kind = kind
        self.eventID = eventID
        self.timestamp = timestamp
        self.safeLink = safeLink
        self.sourceEvent = sourceEvent
        self.detail = detail
    }
}

public struct SessionRecord: Codable, Sendable, Hashable, Identifiable {
    public var id: String { Self.makeID(provider: provider, sessionID: sessionID) }
    public var provider: ProviderID
    public var sessionID: String
    public var projectPath: String
    public var projectName: String
    public var state: SessionState
    public var startedAt: Date
    public var lastEventAt: Date
    public var lastEventID: String
    public var lastSourceEvent: String
    public var lastDetail: String?
    public var seen: Bool
    public var lastNotifiedState: SessionState?
    public var observationMode: Bool

    public init(
        provider: ProviderID,
        sessionID: String,
        projectPath: String,
        projectName: String,
        state: SessionState,
        startedAt: Date,
        lastEventAt: Date,
        lastEventID: String,
        lastSourceEvent: String,
        lastDetail: String? = nil,
        seen: Bool = false,
        lastNotifiedState: SessionState? = nil,
        observationMode: Bool = false
    ) {
        self.provider = provider
        self.sessionID = sessionID
        self.projectPath = projectPath
        self.projectName = projectName
        self.state = state
        self.startedAt = startedAt
        self.lastEventAt = lastEventAt
        self.lastEventID = lastEventID
        self.lastSourceEvent = lastSourceEvent
        self.lastDetail = lastDetail
        self.seen = seen
        self.lastNotifiedState = lastNotifiedState
        self.observationMode = observationMode
    }

    public static func makeID(provider: ProviderID, sessionID: String) -> String {
        "\(provider.rawValue):\(sessionID)"
    }

    public var needsAttention: Bool {
        if state == .finished { return !seen }
        return state.needsAttention
    }
}

public struct HistorySnapshot: Codable, Sendable, Hashable {
    public var sessions: [SessionRecord]
    public var events: [AgentEvent]
    public var seenEventIDs: [String]

    public init(sessions: [SessionRecord] = [], events: [AgentEvent] = [], seenEventIDs: [String] = []) {
        self.sessions = sessions
        self.events = events
        self.seenEventIDs = seenEventIDs
    }
}

public struct StatusTotals: Sendable, Hashable {
    public var running: Int
    public var attention: Int
    public var waiting: Int

    public init(running: Int, attention: Int, waiting: Int) {
        self.running = running
        self.attention = attention
        self.waiting = waiting
    }
}

public struct LastEventDiagnostic: Codable, Sendable, Hashable {
    public var receivedAt: Date
    public var provider: ProviderID
    public var sourceEvent: String
    public var accepted: Bool
    public var reason: String?

    public init(
        receivedAt: Date,
        provider: ProviderID,
        sourceEvent: String,
        accepted: Bool,
        reason: String? = nil
    ) {
        self.receivedAt = receivedAt
        self.provider = provider
        self.sourceEvent = sourceEvent
        self.accepted = accepted
        self.reason = reason
    }
}

public protocol Clock: Sendable {
    var now: Date { get }
}

public struct SystemClock: Clock {
    public init() {}
    public var now: Date { Date() }
}

public struct FixedClock: Clock {
    public var now: Date
    public init(_ now: Date) { self.now = now }
}

public enum AgentBarCoreError: Error, Equatable, Sendable {
    case payloadTooLarge(Int)
    case invalidJSON
    case schemaRejected(String)
    case unsupportedProvider
    case socketUnavailable
    case inboxUnavailable
}
