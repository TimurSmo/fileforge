import SwiftUI

struct DashboardView: View {
    @EnvironmentObject var appState: AppState
    @EnvironmentObject var recentFilesManager: RecentFilesManager

    private let columns = [
        GridItem(.adaptive(minimum: 160, maximum: 200), spacing: 16)
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 32) {
                // Header
                VStack(alignment: .leading, spacing: 4) {
                    Text("FileForge")
                        .font(.largeTitle)
                        .fontWeight(.bold)
                    Text("All your file tools, offline and private.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .padding(.horizontal, 24)
                .padding(.top, 24)

                // PDF Tools
                toolSection(
                    title: "PDF Tools",
                    icon: "doc.richtext",
                    color: .red,
                    tools: [
                        .pdfMerge, .pdfSplit, .pdfCompress, .pdfRotate,
                        .pdfRearrange, .pdfExtract, .pdfWatermark,
                        .pdfProtect, .pdfUnlock, .imagesToPDF, .pdfToImages
                    ]
                )

                // Image Tools
                toolSection(
                    title: "Image Tools",
                    icon: "photo",
                    color: .blue,
                    tools: [.imageConvert, .imageResize, .imageCompress, .imageMerge]
                )

                // Document Tools
                toolSection(
                    title: "Document Tools",
                    icon: "doc.text",
                    color: .green,
                    tools: [.documentConvert]
                )

                // Recent Activity
                if !recentFilesManager.recentActions.isEmpty {
                    recentSection
                }

                Spacer(minLength: 24)
            }
        }
        .background(Color(NSColor.windowBackgroundColor))
    }

    @ViewBuilder
    func toolSection(title: String, icon: String, color: Color, tools: [NavigationDestination]) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Image(systemName: icon)
                    .foregroundStyle(color)
                Text(title)
                    .font(.headline)
            }
            .padding(.horizontal, 24)

            LazyVGrid(columns: columns, spacing: 12) {
                ForEach(tools) { tool in
                    ToolTileView(destination: tool, accentColor: color) {
                        appState.navigate(to: tool)
                    }
                }
            }
            .padding(.horizontal, 24)
        }
    }

    var recentSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: "clock")
                    .foregroundStyle(.secondary)
                Text("Recent Activity")
                    .font(.headline)
                Spacer()
                Button("Clear") {
                    recentFilesManager.clear()
                }
                .buttonStyle(.plain)
                .font(.caption)
                .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 24)

            VStack(spacing: 1) {
                ForEach(recentFilesManager.recentActions.prefix(8)) { action in
                    RecentActionRow(action: action)
                }
            }
            .background(Color(NSColor.controlBackgroundColor))
            .clipShape(RoundedRectangle(cornerRadius: 10))
            .padding(.horizontal, 24)
        }
    }
}

// MARK: - Tool Tile
struct ToolTileView: View {
    let destination: NavigationDestination
    let accentColor: Color
    let action: () -> Void

    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    ZStack {
                        RoundedRectangle(cornerRadius: 8)
                            .fill(accentColor.opacity(0.12))
                            .frame(width: 36, height: 36)
                        Image(systemName: destination.icon)
                            .font(.system(size: 16, weight: .medium))
                            .foregroundStyle(accentColor)
                    }
                    Spacer()
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text(destination.rawValue)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.primary)
                        .lineLimit(2)
                    Text(destination.description)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }
            }
            .padding(14)
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(Color(NSColor.controlBackgroundColor))
                    .shadow(color: .black.opacity(isHovered ? 0.08 : 0.04), radius: isHovered ? 8 : 4, y: 2)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .strokeBorder(isHovered ? accentColor.opacity(0.3) : .clear, lineWidth: 1.5)
            )
            .scaleEffect(isHovered ? 1.02 : 1.0)
            .animation(.easeInOut(duration: 0.15), value: isHovered)
        }
        .buttonStyle(.plain)
        .onHover { hovered in isHovered = hovered }
    }
}

// MARK: - Recent Action Row
struct RecentActionRow: View {
    let action: RecentAction

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: action.toolIcon)
                .foregroundStyle(.secondary)
                .frame(width: 20)

            VStack(alignment: .leading, spacing: 1) {
                Text(action.toolName)
                    .font(.system(size: 13, weight: .medium))
                Text("\(action.filesCount) file\(action.filesCount == 1 ? "" : "s") • \(action.outputFolder)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer()

            Text(action.formattedDate)
                .font(.caption)
                .foregroundStyle(.tertiary)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(Color(NSColor.controlBackgroundColor))
    }
}
