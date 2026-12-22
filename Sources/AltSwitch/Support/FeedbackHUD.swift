import AppKit

/// Small non-activating HUD used for gesture feedback and error messages.
final class FeedbackHUD {
    static let shared = FeedbackHUD()

    private var panel: NSPanel?
    private var label: NSTextField?
    private var iconView: NSImageView?
    private var hideWorkItem: DispatchWorkItem?

    private init() {}

    func show(_ message: String, symbolName: String = "checkmark.circle.fill", duration: TimeInterval = 1.6) {
        if !Thread.isMainThread {
            DispatchQueue.main.async { [weak self] in
                self?.show(message, symbolName: symbolName, duration: duration)
            }
            return
        }
        hideWorkItem?.cancel()

        let panel = ensurePanel()
        label?.stringValue = message
        if let image = NSImage(systemSymbolName: symbolName, accessibilityDescription: nil) {
            let configuration = NSImage.SymbolConfiguration(pointSize: 14, weight: .semibold)
            iconView?.image = image.withSymbolConfiguration(configuration)
        }

        let textWidth = (message as NSString).size(withAttributes: [
            .font: NSFont.systemFont(ofSize: 13, weight: .medium),
        ]).width
        let width = min(max(textWidth + 58, 110), 520)
        let size = NSSize(width: width, height: 40)
        panel.setContentSize(size)

        let screen = NSScreen.screens.first { $0.frame.contains(NSEvent.mouseLocation) } ?? NSScreen.main ?? NSScreen.screens.first
        if let visible = screen?.visibleFrame {
            panel.setFrameOrigin(
                NSPoint(
                    x: visible.midX - size.width / 2,
                    y: visible.minY + 110
                )
            )
        }
        panel.alphaValue = 0
        panel.orderFrontRegardless()
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.14
            panel.animator().alphaValue = 1
        }

        let work = DispatchWorkItem { [weak self] in
            guard let self, let panel = self.panel else { return }
            NSAnimationContext.runAnimationGroup({ context in
                context.duration = 0.2
                panel.animator().alphaValue = 0
            }, completionHandler: {
                panel.orderOut(nil)
            })
        }
        hideWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + duration, execute: work)
    }

    private func ensurePanel() -> NSPanel {
        if let panel {
            return panel
        }
        let panel = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 220, height: 40),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.level = .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient, .ignoresCycle]
        panel.hidesOnDeactivate = false
        panel.ignoresMouseEvents = true
        panel.isMovable = false
        panel.animationBehavior = .none

        let effect = NSVisualEffectView(frame: NSRect(x: 0, y: 0, width: 220, height: 40))
        effect.material = .hudWindow
        effect.blendingMode = .behindWindow
        effect.state = .active
        effect.appearance = NSAppearance(named: .darkAqua)
        effect.autoresizingMask = [.width, .height]
        effect.wantsLayer = true
        effect.layer?.cornerRadius = 13
        effect.layer?.masksToBounds = true

        let iconView = NSImageView()
        iconView.translatesAutoresizingMaskIntoConstraints = false
        iconView.contentTintColor = .white
        iconView.imageScaling = .scaleProportionallyUpOrDown
        iconView.widthAnchor.constraint(equalToConstant: 18).isActive = true
        iconView.heightAnchor.constraint(equalToConstant: 18).isActive = true

        let label = NSTextField(labelWithString: "")
        label.translatesAutoresizingMaskIntoConstraints = false
        label.font = .systemFont(ofSize: 13, weight: .medium)
        label.textColor = .white
        label.lineBreakMode = .byTruncatingTail
        label.maximumNumberOfLines = 1

        let stack = NSStackView(views: [iconView, label])
        stack.translatesAutoresizingMaskIntoConstraints = false
        stack.orientation = .horizontal
        stack.alignment = .centerY
        stack.spacing = 8
        effect.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: effect.leadingAnchor, constant: 15),
            stack.trailingAnchor.constraint(equalTo: effect.trailingAnchor, constant: -15),
            stack.centerYAnchor.constraint(equalTo: effect.centerYAnchor),
        ])

        panel.contentView = effect
        self.panel = panel
        self.label = label
        self.iconView = iconView
        return panel
    }
}
