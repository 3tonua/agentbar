import Darwin
import Foundation

public struct IncomingPayload: Sendable {
    public var provider: ProviderID
    public var data: Data

    public init(provider: ProviderID, data: Data) {
        self.provider = provider
        self.data = data
    }
}

public enum EventTransport {
    public static func send(data: Data, provider: ProviderID, supportDirectory: URL) throws {
        if data.count > HookSanitizer.maxPayloadBytes {
            throw AgentBarCoreError.payloadTooLarge(data.count)
        }
        let envelope = try wrap(data: data, provider: provider)
        let socketURL = SupportPaths.socketURL(in: supportDirectory)
        if FileManager.default.fileExists(atPath: socketURL.path) {
            do {
                try sendToSocket(envelope, path: socketURL.path)
                return
            } catch {
                // Fall through to the inbox if the socket is stale.
            }
        }
        try writeInbox(envelope, supportDirectory: supportDirectory)
    }

    public static func wrap(data: Data, provider: ProviderID) throws -> Data {
        let object = try JSONSerialization.jsonObject(with: data)
        let envelope: [String: Any] = [
            "provider": provider.rawValue,
            "payload": object,
        ]
        return try JSONSerialization.data(withJSONObject: envelope, options: [.sortedKeys])
    }

    public static func unwrap(_ data: Data) throws -> IncomingPayload {
        if data.count > HookSanitizer.maxPayloadBytes + 512 {
            throw AgentBarCoreError.payloadTooLarge(data.count)
        }
        let object = try JSONSerialization.jsonObject(with: data)
        guard let dictionary = object as? [String: Any] else {
            throw AgentBarCoreError.schemaRejected("Envelope must be a JSON object")
        }
        if let providerRaw = dictionary["provider"] as? String,
           let provider = ProviderID(rawValue: providerRaw),
           let payload = dictionary["payload"]
        {
            let payloadData = try JSONSerialization.data(withJSONObject: payload)
            return IncomingPayload(provider: provider, data: payloadData)
        }
        return IncomingPayload(provider: .claude, data: data)
    }

    private static func writeInbox(_ data: Data, supportDirectory: URL) throws {
        try SupportPaths.prepare(supportDirectory)
        let inbox = SupportPaths.inboxURL(in: supportDirectory)
        let file = inbox.appendingPathComponent("\(UUID().uuidString).json")
        try data.write(to: file, options: .atomic)
        try FileManager.default.setAttributes(
            [.posixPermissions: 0o600],
            ofItemAtPath: file.path
        )
    }

    private static func sendToSocket(_ data: Data, path: String) throws {
        let fd = socket(AF_UNIX, SOCK_STREAM, 0)
        guard fd >= 0 else { throw AgentBarCoreError.socketUnavailable }
        defer { close(fd) }

        var addr = sockaddr_un()
        addr.sun_family = sa_family_t(AF_UNIX)
        let pathBytes = path.utf8CString
        guard pathBytes.count <= MemoryLayout.size(ofValue: addr.sun_path) else {
            throw AgentBarCoreError.socketUnavailable
        }
        withUnsafeMutablePointer(to: &addr.sun_path) { pointer in
            pointer.withMemoryRebound(to: CChar.self, capacity: pathBytes.count) { dest in
                for (index, byte) in pathBytes.enumerated() {
                    dest[index] = byte
                }
            }
        }

        let connected = withUnsafePointer(to: &addr) { pointer in
            pointer.withMemoryRebound(to: sockaddr.self, capacity: 1) { sockPtr in
                Darwin.connect(fd, sockPtr, socklen_t(MemoryLayout<sockaddr_un>.size))
            }
        }
        guard connected == 0 else { throw AgentBarCoreError.socketUnavailable }

        var length = UInt32(data.count).bigEndian
        let header = Data(bytes: &length, count: 4)
        try writeAll(fd: fd, data: header)
        try writeAll(fd: fd, data: data)
    }

    private static func writeAll(fd: Int32, data: Data) throws {
        try data.withUnsafeBytes { buffer in
            var sent = 0
            while sent < buffer.count {
                let n = Darwin.send(fd, buffer.baseAddress!.advanced(by: sent), buffer.count - sent, 0)
                if n <= 0 { throw AgentBarCoreError.socketUnavailable }
                sent += n
            }
        }
    }
}

public final class EventReceiver: @unchecked Sendable {
    public let supportDirectory: URL
    private let queue = DispatchQueue(label: "com.3tonua.agentbar.receiver")
    private var listenFD: Int32 = -1
    private var acceptSource: DispatchSourceRead?
    private var inboxSource: DispatchSourceFileSystemObject?
    private var inboxFD: Int32 = -1
    private var handler: (@Sendable (IncomingPayload) -> Void)?

    public init(supportDirectory: URL) {
        self.supportDirectory = supportDirectory
    }

    public func start(handler: @escaping @Sendable (IncomingPayload) -> Void) throws {
        self.handler = handler
        try SupportPaths.prepare(supportDirectory)
        try startSocket()
        try startInboxWatcher()
        drainInbox()
    }

    public func stop() {
        acceptSource?.cancel()
        acceptSource = nil
        inboxSource?.cancel()
        inboxSource = nil
        listenFD = -1
        inboxFD = -1
        unlink(SupportPaths.socketURL(in: supportDirectory).path)
    }

    public func drainInbox() {
        let inbox = SupportPaths.inboxURL(in: supportDirectory)
        guard let files = try? FileManager.default.contentsOfDirectory(
            at: inbox,
            includingPropertiesForKeys: nil
        ) else { return }
        for file in files where file.pathExtension == "json" {
            ingestFile(file)
        }
    }

    private func startSocket() throws {
        let path = SupportPaths.socketURL(in: supportDirectory).path
        unlink(path)
        listenFD = socket(AF_UNIX, SOCK_STREAM, 0)
        guard listenFD >= 0 else { throw AgentBarCoreError.socketUnavailable }

        var addr = sockaddr_un()
        addr.sun_family = sa_family_t(AF_UNIX)
        let pathBytes = path.utf8CString
        guard pathBytes.count <= MemoryLayout.size(ofValue: addr.sun_path) else {
            throw AgentBarCoreError.socketUnavailable
        }
        withUnsafeMutablePointer(to: &addr.sun_path) { pointer in
            pointer.withMemoryRebound(to: CChar.self, capacity: pathBytes.count) { dest in
                for (index, byte) in pathBytes.enumerated() {
                    dest[index] = byte
                }
            }
        }

        let bound = withUnsafePointer(to: &addr) { pointer in
            pointer.withMemoryRebound(to: sockaddr.self, capacity: 1) { sockPtr in
                Darwin.bind(listenFD, sockPtr, socklen_t(MemoryLayout<sockaddr_un>.size))
            }
        }
        guard bound == 0 else { throw AgentBarCoreError.socketUnavailable }
        chmod(path, 0o600)
        guard listen(listenFD, 16) == 0 else { throw AgentBarCoreError.socketUnavailable }

        let source = DispatchSource.makeReadSource(fileDescriptor: listenFD, queue: queue)
        source.setEventHandler { [weak self] in
            self?.acceptClient()
        }
        let fd = listenFD
        source.setCancelHandler {
            if fd >= 0 { close(fd) }
        }
        acceptSource = source
        source.resume()
    }

    private func startInboxWatcher() throws {
        let inbox = SupportPaths.inboxURL(in: supportDirectory)
        inboxFD = open(inbox.path, O_EVTONLY)
        guard inboxFD >= 0 else { throw AgentBarCoreError.inboxUnavailable }
        let source = DispatchSource.makeFileSystemObjectSource(
            fileDescriptor: inboxFD,
            eventMask: [.write, .extend, .attrib, .rename],
            queue: queue
        )
        source.setEventHandler { [weak self] in
            self?.drainInbox()
        }
        let fd = inboxFD
        source.setCancelHandler {
            if fd >= 0 { close(fd) }
        }
        inboxSource = source
        source.resume()
    }

    private func acceptClient() {
        let client = accept(listenFD, nil, nil)
        guard client >= 0 else { return }
        queue.async { [weak self] in
            defer { close(client) }
            guard let self, let data = Self.readFrame(fd: client) else { return }
            self.deliver(data)
        }
    }

    private func ingestFile(_ file: URL) {
        defer { try? FileManager.default.removeItem(at: file) }
        guard let data = try? Data(contentsOf: file) else { return }
        deliver(data)
    }

    private func deliver(_ data: Data) {
        guard let payload = try? EventTransport.unwrap(data) else { return }
        handler?(payload)
    }

    private static func readFrame(fd: Int32) -> Data? {
        var header = [UInt8](repeating: 0, count: 4)
        guard readExact(fd: fd, buffer: &header, count: 4) else { return nil }
        let length = header.withUnsafeBytes { ptr -> UInt32 in
            ptr.load(as: UInt32.self).bigEndian
        }
        if length == 0 || length > UInt32(HookSanitizer.maxPayloadBytes + 512) {
            return nil
        }
        var body = [UInt8](repeating: 0, count: Int(length))
        guard readExact(fd: fd, buffer: &body, count: Int(length)) else { return nil }
        return Data(body)
    }

    private static func readExact(fd: Int32, buffer: inout [UInt8], count: Int) -> Bool {
        var received = 0
        while received < count {
            let n = buffer.withUnsafeMutableBytes { ptr in
                recv(fd, ptr.baseAddress!.advanced(by: received), count - received, 0)
            }
            if n <= 0 { return false }
            received += n
        }
        return true
    }
}
