import Foundation

public struct RunnerReport: Sendable, Hashable {
    public var sessionID: String
    public var projectPath: String
    public var startedAt: Date
    public var endedAt: Date?
    public var duration: TimeInterval?
    public var exitCode: Int32?
    public var failedToLaunch: Bool

    public init(
        sessionID: String,
        projectPath: String,
        startedAt: Date,
        endedAt: Date? = nil,
        duration: TimeInterval? = nil,
        exitCode: Int32? = nil,
        failedToLaunch: Bool = false
    ) {
        self.sessionID = sessionID
        self.projectPath = projectPath
        self.startedAt = startedAt
        self.endedAt = endedAt
        self.duration = duration
        self.exitCode = exitCode
        self.failedToLaunch = failedToLaunch
    }
}

public enum CLIRunner {
    public static func startEvent(sessionID: String, projectPath: String, at date: Date) -> AgentEvent {
        AgentEvent(
            provider: .runner,
            sessionID: sessionID,
            project: EventMapping.projectName(from: projectPath),
            kind: .sessionStarted,
            eventID: "runner|\(sessionID)|start|\(Int(date.timeIntervalSince1970 * 1000))",
            timestamp: date,
            safeLink: EventMapping.safeFileLink(projectPath),
            sourceEvent: "RunnerStart",
            detail: "Observation started"
        )
    }

    public static func finishEvent(report: RunnerReport) -> AgentEvent {
        let failed = report.failedToLaunch || (report.exitCode ?? 1) != 0
        let ended = report.endedAt ?? Date()
        let detail: String
        if report.failedToLaunch {
            detail = "Launch failed"
        } else if let code = report.exitCode {
            detail = "Exit \(code)"
        } else {
            detail = "Finished"
        }
        return AgentEvent(
            provider: .runner,
            sessionID: report.sessionID,
            project: EventMapping.projectName(from: report.projectPath),
            kind: failed ? .failed : .sessionEnded,
            eventID: "runner|\(report.sessionID)|end|\(Int(ended.timeIntervalSince1970 * 1000))",
            timestamp: ended,
            safeLink: EventMapping.safeFileLink(report.projectPath),
            sourceEvent: failed ? "RunnerFail" : "RunnerFinish",
            detail: detail
        )
    }

    public static func run(
        executable: URL,
        arguments: [String],
        projectPath: String,
        sessionID: String = UUID().uuidString,
        clock: any Clock = SystemClock()
    ) -> RunnerReport {
        let started = clock.now
        let process = Process()
        process.executableURL = executable
        process.arguments = arguments
        process.currentDirectoryURL = URL(fileURLWithPath: projectPath)
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        process.standardInput = FileHandle.nullDevice
        do {
            try process.run()
            process.waitUntilExit()
            let ended = clock.now
            return RunnerReport(
                sessionID: sessionID,
                projectPath: projectPath,
                startedAt: started,
                endedAt: ended,
                duration: ended.timeIntervalSince(started),
                exitCode: process.terminationStatus
            )
        } catch {
            let ended = clock.now
            return RunnerReport(
                sessionID: sessionID,
                projectPath: projectPath,
                startedAt: started,
                endedAt: ended,
                duration: ended.timeIntervalSince(started),
                failedToLaunch: true
            )
        }
    }
}
