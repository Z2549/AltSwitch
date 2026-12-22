import AppKit
import SwiftUI
import AltSwitchCore

/// Hosts the SwiftUI switcher card inside the non-activating panel.
struct SwitcherView: View {
    @ObservedObject var model: SwitcherViewModel
    var onHover: (Int) -> Void
    var onSelect: (Int) -> Void

    var body: some View {
        VStack(spacing: 0) {
            ScrollViewReader { proxy in
                ScrollView(.vertical, showsIndicators: false) {
                    Group {
                        switch model.layout {
                        case .grid:
                            gridContent
                        case .list:
                            listContent
                        }
                    }
                    .padding(.horizontal, model.horizontalPadding)
                    .padding(.vertical, model.verticalPadding)
                }
                .frame(width: model.cardSize.width, height: scrollHeight)
                .onChange(of: model.selectedIndex) { _, newIndex in
                    guard model.items.indices.contains(newIndex) else { return }
                    withAnimation(.easeOut(duration: min(model.appearance.animationSpeed, 0.2))) {
                        proxy.scrollTo(model.items[newIndex].id, anchor: .center)
                    }
                }
            }

            if model.appearance.showHints {
                hintBar
                    .frame(height: model.hintHeight)
            }
        }
        .frame(width: model.cardSize.width, height: model.cardSize.height, alignment: .top)
        .background(cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: model.appearance.cornerRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: model.appearance.cornerRadius, style: .continuous)
                .strokeBorder(borderColor, lineWidth: 1)
        )
        .shadow(color: Color.black.opacity(model.colorScheme == .dark ? 0.45 : 0.25), radius: 22, x: 0, y: 10)
        .padding(model.cardPadding)
        .environment(\.colorScheme, model.colorScheme)
    }

    private var scrollHeight: CGFloat {
        model.cardSize.height - (model.appearance.showHints ? model.hintHeight : 0)
    }

    private var borderColor: Color {
        model.colorScheme == .dark ? Color.white.opacity(0.14) : Color.black.opacity(0.10)
    }

    private var cardBackground: some View {
        ZStack {
            VisualEffectBackground(colorScheme: model.colorScheme, opacity: model.appearance.backgroundOpacity)
            if model.colorScheme == .dark {
                Color.black.opacity(0.18)
            } else {
                Color.white.opacity(0.20)
            }
        }
    }

    private var gridContent: some View {
        let cell = model.gridCellSize
        let columns = Array(
            repeating: GridItem(.fixed(cell.width), spacing: model.gridGap, alignment: .top),
            count: model.columns
        )
        return LazyVGrid(columns: columns, alignment: .center, spacing: model.gridGap) {
            ForEach(Array(model.items.enumerated()), id: \.element.id) { index, item in
                gridItem(item, index: index, cellSize: cell, isSelected: model.selectedIndex == index)
                    .id(item.id)
                    .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .onHover { hovering in
                        if hovering { onHover(index) }
                    }
                    .onTapGesture {
                        onSelect(index)
                    }
            }
        }
    }

    private func gridItem(_ item: SwitcherItem, index: Int, cellSize: CGSize, isSelected: Bool) -> some View {
        let iconSize = CGFloat(model.appearance.iconSize)
        let selectedShape = RoundedRectangle(cornerRadius: 12, style: .continuous)
        return VStack(spacing: 6) {
            if model.isThumbnailMode {
                thumbnailView(item: item, size: model.gridThumbnailSize, isSelected: isSelected)
            } else {
                Image(nsImage: item.icon)
                    .resizable()
                    .interpolation(.high)
                    .aspectRatio(contentMode: .fit)
                    .frame(width: iconSize, height: iconSize)
                    .shadow(color: .black.opacity(0.22), radius: 3, x: 0, y: 2)
                    .opacity(item.isMinimized ? 0.72 : 1)
            }

            if model.appearance.showTitles {
                Text(item.title)
                    .font(.system(size: 11.5, weight: isSelected ? .semibold : .regular))
                    .foregroundStyle(isSelected ? Color.white : Color.primary)
                    .lineLimit(2)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: cellSize.width - 10, minHeight: 30, alignment: .top)
                    .fixedSize(horizontal: false, vertical: true)

                if model.appearance.showAppNames {
                    Text(item.appName)
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(isSelected ? Color.white.opacity(0.82) : Color.secondary)
                        .lineLimit(1)
                        .frame(maxWidth: cellSize.width - 10)
                }
            }
        }
        .padding(.top, 7)
        .padding(.bottom, 5)
        .frame(width: cellSize.width, height: cellSize.height, alignment: .top)
        .background(
            Group {
                if isSelected {
                    selectedShape.fill(Color.accentColor)
                } else {
                    selectedShape.fill(Color.clear)
                }
            }
        )
    }

    private var listContent: some View {
        VStack(spacing: 2) {
            ForEach(Array(model.items.enumerated()), id: \.element.id) { index, item in
                listItem(item, isSelected: model.selectedIndex == index)
                    .id(item.id)
                    .contentShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                    .onHover { hovering in
                        if hovering { onHover(index) }
                    }
                    .onTapGesture {
                        onSelect(index)
                    }
            }
        }
    }

    private func listItem(_ item: SwitcherItem, isSelected: Bool) -> some View {
        HStack(spacing: 10) {
            if model.isThumbnailMode {
                thumbnailView(item: item, size: model.listThumbnailSize, isSelected: isSelected, cornerRadius: 7)
            } else {
                Image(nsImage: item.icon)
                    .resizable()
                    .interpolation(.high)
                    .aspectRatio(contentMode: .fit)
                    .frame(width: model.listIconSize, height: model.listIconSize)
                    .opacity(item.isMinimized ? 0.72 : 1)
            }

            VStack(alignment: .leading, spacing: 1) {
                Text(item.title)
                    .font(.system(size: 13, weight: isSelected ? .semibold : .regular))
                    .foregroundStyle(isSelected ? Color.white : Color.primary)
                    .lineLimit(1)
                if model.appearance.showAppNames {
                    Text(item.appName)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(isSelected ? Color.white.opacity(0.82) : Color.secondary)
                        .lineLimit(1)
                }
            }
            Spacer(minLength: 0)
            if item.isMinimized {
                Image(systemName: "minus.square")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(isSelected ? Color.white.opacity(0.85) : Color.secondary)
            }
        }
        .padding(.horizontal, 10)
        .frame(width: model.cardSize.width - model.horizontalPadding * 2, height: model.listRowHeight - 2, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .fill(isSelected ? Color.accentColor : Color.clear)
        )
    }

    /// Live window preview, falling back to the app icon while the capture is in flight
    /// or when a minimized/offscreen window cannot be captured.
    private func thumbnailView(item: SwitcherItem, size: CGSize, isSelected: Bool, cornerRadius: CGFloat = 9) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .fill(model.colorScheme == .dark ? Color.black.opacity(0.30) : Color.black.opacity(0.08))

            if let image = model.thumbnail(for: item.id) {
                Image(nsImage: image)
                    .resizable()
                    .interpolation(.high)
                    .aspectRatio(contentMode: .fill)
                    .frame(width: size.width, height: size.height)
                    .clipped()
            } else {
                let fallback = min(size.height * 0.46, size.width * 0.34)
                Image(nsImage: item.icon)
                    .resizable()
                    .interpolation(.high)
                    .aspectRatio(contentMode: .fit)
                    .frame(width: fallback, height: fallback)
            }
        }
        .frame(width: size.width, height: size.height)
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .strokeBorder(
                    isSelected ? Color.white.opacity(0.85) : Color.white.opacity(0.18),
                    lineWidth: isSelected ? 1.5 : 1
                )
        )
        .shadow(color: .black.opacity(0.25), radius: 4, x: 0, y: 2)
        .opacity(item.isMinimized ? 0.72 : 1)
    }

    private var hintBar: some View {
        VStack(spacing: 0) {
            Divider()
                .overlay(borderColor)
            Text(model.hintText)
                .font(.system(size: 10.5, weight: .medium))
                .foregroundStyle(Color.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .allowsTightening(true)
                .padding(.horizontal, 12)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}

/// NSVisualEffectView bridge so the card can blur the desktop behind it with a forced light/dark appearance.
private struct VisualEffectBackground: NSViewRepresentable {
    let colorScheme: ColorScheme
    let opacity: Double

    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = .hudWindow
        view.blendingMode = .behindWindow
        view.state = .active
        return view
    }

    func updateNSView(_ view: NSVisualEffectView, context: Context) {
        view.appearance = NSAppearance(named: colorScheme == .dark ? .darkAqua : .aqua)
        view.alphaValue = CGFloat(min(max(opacity, 0.35), 1.0))
    }
}
