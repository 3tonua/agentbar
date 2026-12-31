import Foundation

public struct EngineConfiguration: Sendable, Hashable {
    public var staleAfter: TimeInterval
    public var historyLimit: Int
    public var retention: TimeInterval

    public init(
        staleAfter: TimeInterval = 15 * 60,
        historyLimit: Int = 200,
        retention: TimeInterval = 7 * 24 * 60 * 60
    ) {
        self.staleAfter = staleAfter
        self.historyLimit = historyLimit
        self.retention = retention
    }
}

public struct IngestResult: Sendable, Hashable {
    public var accepted: Bool
    public var duplicate: Bool
    public var late: Bool
    public var session: SessionRecord?
    public var shouldNotify: Bool
    public var diagnostic: LastEventDiagnostic

    public init(
        accepted: Bool,
        duplicate: Bool,
        late: Bool,
        session: SessionRecord?,
        shouldNotify: Bool,
        diagnostic: LastEventDiagnostic
    ) {
        self.accepted = accepted
        self.duplicate = duplicate
        self.late = late
        self.session = session
        self.shouldNotify = shouldNotify
        self.diagnostic = diagnostic
    }
}

public actor SessionEngine {
    public private(set) var sessions: [String: SessionRecord] = [:]
    public private(set) var events: [AgentEvent] = []
    public private(set) var seenEventIDs: Set<String> = []
    public private(set) var lastDiagnostic: LastEventDiagnostic?
    public var configuration: EngineConfiguration
    private let clock: any Clock

    public init(
        configuration: EngineConfiguration = EngineConfiguration(),
        clock: any Clock = SystemClock(),
        snapshot: HistorySnapshot = HistorySnapshot()
    ) {
        self.configuration = configuration
        self.clock = clock
        sessions = Dictionary(uniqueKeysWithValues: snapshot.sessions.map { ($0.id, $0) })
        events = snapshot.events
        seenEventIDs = Set(snapshot.seenEventIDs)
        for event in snapshot.events {
            seenEventIDs.insert(event.eventID)
        }
    }

    public func snapshot() -> HistorySnapshot {
        HistorySnapshot(
            sessions: orderedSessions(),
            events: events,
            seenEventIDs: Array(seenEventIDs).sorted()
        )
    }

    public func orderedSessions() -> [SessionRecord] {
        sessions.values.sorted { lhs, rhs in
            if lhs.needsAttention != rhs.needsAttention {
                return lhs.needsAttention && !rhs.needsAttention
            }
            if lhs.state == .running && rhs.state != .running { return true }
            if rhs.state == .running && lhs.state != .running { return false }
            if lhs.lastEventAt != rhs.lastEventAt {
                return lhs.lastEventAt > rhs.lastEventAt
            }
            return lhs.id < rhs.id
        }
    }

    public func totals() -> StatusTotals {
        let values = sessions.values
        let running = values.filter { $0.state == .running }.count
        let waiting = values.filter { $0.state == .needsApproval || $0.state == .needsInput }.count
        let attention = values.filter(\.needsAttention).count
        return StatusTotals(running: running, attention: attention, waiting: waiting)
    }

    @discardableResult
    public func ingest(_ event: AgentEvent, projectPath: String) -> IngestResult {
        let now = clock.now
        if seenEventIDs.contains(event.eventID) {
            let diagnostic = LastEventDiagnostic(
                receivedAt: now,
                provider: event.provider,
                sourceEvent: event.sourceEvent,
                accepted: false,
                reason: "Duplicate event"
            )
            lastDiagnostic = diagnostic
            return IngestResult(
                accepted: false,
                duplicate: true,
                late: false,
                session: sessions[SessionRecord.makeID(provider: event.provider, sessionID: event.sessionID)],
                shouldNotify: false,
                diagnostic: diagnostic
            )
        }

        seenEventIDs.insert(event.eventID)
        events.append(event)
        trimHistory(now: now)

        let id = SessionRecord.makeID(provider: event.provider, sessionID: event.sessionID)
        let existing = sessions[id]
        let incomingState = EventMapping.state(for: event.kind)
        let late = existing.map { event.timestamp < $0.lastEventAt } ?? false

        var record = existing ?? SessionRecord(
            provider: event.provider,
            sessionID: event.sessionID,
            projectPath: projectPath,
            projectName: event.project,
            state: incomingState == .unknown ? .unknown : incomingState,
            startedAt: event.timestamp,
            lastEventAt: event.timestamp,
            lastEventID: event.eventID,
            lastSourceEvent: event.sourceEvent,
            lastDetail: event.detail,
            observationMode: event.provider == .runner
        )

        if !late {
            if incomingState != .unknown || record.state == .unknown {
                record.state = incomingState
            }
            record.lastEventAt = event.timestamp
            record.lastEventID = event.eventID
            record.lastSourceEvent = event.sourceEvent
            record.lastDetail = event.detail
            if !projectPath.isEmpty {
                record.projectPath = projectPath
                record.projectName = event.project
            }
            if incomingState == .running || incomingState == .needsApproval || incomingState == .needsInput {
                record.seen = false
            }
        }

        let shouldNotify = NotificationPolicy.shouldNotify(
            previous: existing?.state,
            current: record.state,
            lastNotified: record.lastNotifiedState,
            restored: false
        )
        if shouldNotify {
            record.lastNotifiedState = record.state
        }

        sessions[id] = record
        let diagnostic = LastEventDiagnostic(
            receivedAt: now,
            provider: event.provider,
            sourceEvent: event.sourceEvent,
            accepted: true,
            reason: late ? "Late event stored without rewinding state" : nil
        )
        lastDiagnostic = diagnostic
        return IngestResult(
            accepted: true,
            duplicate: false,
            late: late,
            session: record,
            shouldNotify: shouldNotify,
            diagnostic: diagnostic
        )
    }

    public func ingestHook(_ data: Data, provider: ProviderID) throws -> IngestResult {
        let hook = try HookSanitizer.sanitize(data: data, provider: provider, now: clock.now)
        let event = EventMapping.event(from: hook)
        return ingest(event, projectPath: hook.projectPath)
    }

    public func markSeen(sessionID: String) {
        guard var record = sessions[sessionID] else { return }
        record.seen = true
        sessions[sessionID] = record
    }

    public func markAllFinishedSeen() {
        for (id, var record) in sessions where record.state == .finished {
            record.seen = true
            sessions[id] = record
        }
    }

    public func refreshStale() {
        let now = clock.now
        for (id, var record) in sessions {
            guard record.state == .running else { continue }
            if now.timeIntervalSince(record.lastEventAt) >= configuration.staleAfter {
                record.state = .stale
                record.lastDetail = "No events recently"
                sessions[id] = record
            }
        }
        trimHistory(now: now)
    }

    public func handleWake() {
        refreshStale()
    }

    public func clearHistory() {
        sessions.removeAll()
        events.removeAll()
        seenEventIDs.removeAll()
        lastDiagnostic = nil
    }

    public func restore(_ snapshot: HistorySnapshot) {
        sessions = Dictionary(uniqueKeysWithValues: snapshot.sessions.map { ($0.id, $0) })
        events = snapshot.events
        seenEventIDs = Set(snapshot.seenEventIDs)
        for event in snapshot.events {
            seenEventIDs.insert(event.eventID)
        }
    }

    private func trimHistory(now: Date) {
        let cutoff = now.addingTimeInterval(-configuration.retention)
        events.removeAll { $0.timestamp < cutoff }
        if events.count > configuration.historyLimit {
            events = Array(events.suffix(configuration.historyLimit))
        }
        if seenEventIDs.count > configuration.historyLimit * 2 {
            seenEventIDs = Set(events.map(\.eventID))
        }
        sessions = sessions.filter { _, record in
            record.lastEventAt >= cutoff || !record.state.isTerminal
        }
    }
}

public enum NotificationPolicy {
    public static func shouldNotify(
        previous: SessionState?,
        current: SessionState,
        lastNotified: SessionState?,
        restored: Bool
    ) -> Bool {
        if restored { return false }
        guard current == .needsApproval || current == .needsInput || current == .finished || current == .failed else {
            return false
        }
        if lastNotified == current { return false }
        if previous == current { return false }
        return true
    }

    public static func notificationBody(
        session: SessionRecord,
        hideNames: Bool,
        hideDetails: Bool
    ) -> (title: String, body: String) {
        let title: String
        switch session.state {
        case .needsApproval: title = "Agent needs approval"
        case .needsInput: title = "Agent needs input"
        case .finished: title = "Agent finished"
        case .failed: title = "Agent failed"
        default: title = "Agent update"
        }
        if hideDetails {
            return (title, "Open AgentBar to review.")
        }
        let agent = session.provider.shortName
        let project = hideNames ? "Hidden project" : session.projectName
        return (title, "\(agent) · \(project)")
    }
}
