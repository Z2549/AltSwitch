import AppKit
import CoreGraphics
import ScreenCaptureKit

/// Captures live per-window previews through ScreenCaptureKit.
/// Requires the Screen Recording permission; callers fall back to app icons when unavailable.
enum WindowThumbnailProvider {
    static var hasScreenRecordingPermission: Bool {
        CGPreflightScreenCaptureAccess()
    }

    @discardableResult
    static func requestScreenRecordingPermission() -> Bool {
        CGRequestScreenCaptureAccess()
    }

    static func openScreenRecordingSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture") {
            NSWorkspace.shared.open(url)
        }
    }

    /// Captures the requested windows at up to `maxPixelWidth` pixels wide.
    /// Windows that are minimized, on another Space, or otherwise unavailable are omitted from the result.
    static func captureThumbnails(
        for windowIDs: [CGWindowID],
        maxPixelWidth: CGFloat = 480
    ) async -> [CGWindowID: CGImage] {
        guard !windowIDs.isEmpty, hasScreenRecordingPermission else { return [:] }

        let content: SCShareableContent
        do {
            content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: false)
        } catch {
            AppLog.thumbnails.error("shareable content failed: \(error.localizedDescription, privacy: .public)")
            return [:]
        }

        var windowsByID: [CGWindowID: SCWindow] = [:]
        for window in content.windows where windowsByID[window.windowID] == nil {
            windowsByID[window.windowID] = window
        }
        let targets = windowIDs.compactMap { windowsByID[$0] }
        guard !targets.isEmpty else { return [:] }

        let width = Int(min(max(maxPixelWidth, 64), 640))
        return await withTaskGroup(of: (CGWindowID, CGImage?).self) { group in
            for window in targets {
                group.addTask {
                    let frame = window.frame
                    guard frame.width > 1, frame.height > 1 else { return (window.windowID, nil) }
                    let ratio = frame.height / frame.width
                    let height = min(max(Int((CGFloat(width) * ratio).rounded()), 48), 800)
                    let configuration = SCStreamConfiguration()
                    configuration.width = width
                    configuration.height = height
                    configuration.showsCursor = false
                    configuration.capturesAudio = false
                    let filter = SCContentFilter(desktopIndependentWindow: window)
                    do {
                        let image = try await SCScreenshotManager.captureImage(
                            contentFilter: filter,
                            configuration: configuration
                        )
                        return (window.windowID, image)
                    } catch {
                        return (window.windowID, nil)
                    }
                }
            }
            var results: [CGWindowID: CGImage] = [:]
            for await (id, image) in group {
                if let image {
                    results[id] = image
                }
            }
            return results
        }
    }
}
