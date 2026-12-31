import AppKit

@MainActor
enum WindowCapture {
    static func writePNG(of window: NSWindow, to url: URL) throws {
        window.displayIfNeeded()
        let windowID = CGWindowID(window.windowNumber)
        guard windowID != 0 else { throw CaptureError.emptyView }
        guard let image = CGWindowListCreateImage(
            .null,
            .optionIncludingWindow,
            windowID,
            [.boundsIgnoreFraming, .bestResolution]
        ) else {
            throw CaptureError.emptyView
        }
        let rep = NSBitmapImageRep(cgImage: image)
        guard let data = rep.representation(using: .png, properties: [:]) else {
            throw CaptureError.encodeFailed
        }
        try FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        try data.write(to: url, options: .atomic)
    }

    enum CaptureError: Error {
        case emptyView
        case encodeFailed
    }
}
