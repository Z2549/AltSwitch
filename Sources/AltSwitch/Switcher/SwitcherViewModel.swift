import AppKit
import Combine
import SwiftUI
import AltSwitchCore

struct SwitcherItem: Identifiable {
    let id: CGWindowID
    let title: String
    let appName: String
    let isMinimized: Bool
    let icon: NSImage
}

/// Presentation state and layout math for the switcher panel.
final class SwitcherViewModel: ObservableObject {
    @Published var items: [SwitcherItem] = []
    @Published var selectedIndex: Int = 0
    @Published var appearance: AppearanceConfig = AppearanceConfig()
    @Published var colorScheme: ColorScheme = .dark
    @Published var hintText: String = ""
    @Published var thumbnails: [CGWindowID: NSImage] = [:]

    let cardPadding: CGFloat = 24
    let gridGap: CGFloat = 8
    let horizontalPadding: CGFloat = 12
    let verticalPadding: CGFloat = 10
    let hintHeight: CGFloat = 28

    func update(
        windows: [ManagedWindow],
        selectedIndex: Int,
        appearance: AppearanceConfig,
        hintText: String,
        systemIsDark: Bool
    ) {
        self.appearance = appearance
        self.items = windows.map { window in
            SwitcherItem(
                id: window.id,
                title: window.title,
                appName: window.appName,
                isMinimized: window.isMinimized,
                icon: window.icon ?? NSImage(named: NSImage.applicationIconName) ?? NSImage()
            )
        }
        self.selectedIndex = selectedIndex
        self.hintText = hintText
        self.thumbnails = [:]
        switch appearance.theme {
        case .dark:
            colorScheme = .dark
        case .light:
            colorScheme = .light
        case .system:
            colorScheme = systemIsDark ? .dark : .light
        }
    }

    var layout: SwitcherLayout { appearance.layout }

    var isThumbnailMode: Bool { appearance.contentMode == .windowThumbnail }

    var gridThumbnailSize: CGSize {
        let width = min(max(CGFloat(appearance.thumbnailWidth), 100), 280)
        return CGSize(width: width, height: (width * 0.625).rounded())
    }

    let listThumbnailSize = CGSize(width: 104, height: 65)

    func thumbnail(for id: CGWindowID) -> NSImage? {
        thumbnails[id]
    }

    /// Merge fresh captures so a transient capture failure does not blank an already visible thumbnail.
    func applyThumbnails(_ images: [CGWindowID: NSImage]) {
        let validIDs = Set(items.map(\.id))
        for (id, image) in images where validIDs.contains(id) {
            thumbnails[id] = image
        }
    }

    /// Configured upper bound for columns per row (sanitized to 2...8).
    var maxColumns: Int {
        min(max(appearance.columns, 2), 8)
    }

    /// Effective columns: shrink to fit the actual number of windows so the panel width
    /// follows the content instead of reserving empty slots up to the configured maximum.
    var columns: Int {
        min(maxColumns, max(items.count, 1))
    }

    var visibleRows: Int {
        let count = max(items.count, 1)
        let needed = Int(ceil(Double(count) / Double(columns)))
        return min(max(needed, 1), max(min(appearance.maxRows, 5), 1))
    }

    var gridCellSize: CGSize {
        var height: CGFloat
        var width: CGFloat
        if isThumbnailMode {
            let thumb = gridThumbnailSize
            width = max(thumb.width + 16, 92)
            height = thumb.height + 14
        } else {
            let icon = CGFloat(appearance.iconSize)
            width = max(icon + 26, 92)
            height = icon + 14
        }
        if appearance.showTitles {
            height += 36
            if appearance.showAppNames {
                height += 15
            }
        }
        return CGSize(width: width, height: height)
    }

    var listIconSize: CGFloat {
        min(max(CGFloat(appearance.iconSize) * 0.5, 24), 44)
    }

    var listRowHeight: CGFloat {
        if isThumbnailMode {
            return listThumbnailSize.height + 13
        }
        return max(listIconSize + 18, 42)
    }

    var listVisibleRows: Int {
        min(max(items.count, 1), 8)
    }

    var cardSize: CGSize {
        let hints: CGFloat = appearance.showHints ? hintHeight : 0
        switch appearance.layout {
        case .grid:
            let cell = gridCellSize
            let width = CGFloat(columns) * cell.width + CGFloat(columns - 1) * gridGap + horizontalPadding * 2
            let scrollHeight = CGFloat(visibleRows) * cell.height + CGFloat(visibleRows - 1) * gridGap + verticalPadding * 2
            return CGSize(width: width, height: scrollHeight + hints)
        case .list:
            let width = CGFloat(min(max(appearance.listWidth, 320), 720))
            let scrollHeight = CGFloat(listVisibleRows) * listRowHeight + verticalPadding * 2
            return CGSize(width: width, height: scrollHeight + hints)
        }
    }

    var panelSize: CGSize {
        CGSize(width: cardSize.width + cardPadding * 2, height: cardSize.height + cardPadding * 2)
    }
}
