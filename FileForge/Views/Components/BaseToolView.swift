import SwiftUI
import AppKit
import UniformTypeIdentifiers

// MARK: - Base Tool View
struct BaseToolView<Options: View>: View {
    let title: String
    let subtitle: String
    let icon: String
    let accentColor: Color
    let acceptedTypes: [UTType]
    let allowsMultiple: Bool
    let toolDestination: NavigationDestination

    @Binding var files: [FileItem]
    @Binding var outputFolder: URL?
    @Binding var outputFilename: String

    let optionsContent: () -> Options
    let isRunning: Bool
    let progress: Double
    let completedCount: Int
    let totalCount: Int
    let onConvert: () -> Void
    let onClear: () -> Void

    @EnvironmentObject var appState: AppState
    @State private var isDragOver = false

    init(
        title: String,
        subtitle: String,
        icon: String,
        accentColor: Color = .accentColor,
        acceptedTypes: [UTType],
        allowsMultiple: Bool = true,
        toolDestination: NavigationDestination,
        files: Binding<[FileItem]>,
        outputFolder: Binding<URL?>,
        outputFilename: Binding<String>,
        isRunning: Bool,
        progress: Double,
        completedCount: Int,
        totalCount: Int,
        onConvert: @escaping () -> Void,
        onClear: @escaping () -> Void,
        @ViewBuilder optionsContent: @escaping () -> Options
    ) {
        self.title = title
        self.subtitle = subtitle
        self.icon = icon
        self.accentColor = accentColor
        self.acceptedTypes = acceptedTypes
        self.allowsMultiple = allowsMultiple
        self.toolDestination = toolDestination
        self._files = files
        self._outputFolder = outputFolder
        self._outputFilename = outputFilename
        self.isRunning = isRunning
        self.progress = progress
        self.completedCount = completedCount
        self.totalCount = totalCount
        self.onConvert = onConvert
        self.onClear = onClear
        self.optionsContent = optionsContent
    }

    var body: some View {
        VStack(spacing: 0) {
            // Toolbar header
            toolHeader

            Divider()

            HSplitView {
                // Left: File area
                VStack(spacing: 0) {
                    if files.isEmpty {
                        dropZone
                    } else {
                        fileListArea
                    }
                }
                .frame(minWidth: 340)

                // Right: Options panel
                VStack(spacing: 0) {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 20) {
                            optionsContent()
                                .padding(20)
                        }
                    }

                    Divider()
                    bottomBar
                }
                .frame(minWidth: 280, maxWidth: 340)
                .background(Color(NSColor.controlBackgroundColor))
            }
        }
        .navigationTitle(title)
    }

    // MARK: Header
    var toolHeader: some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 8)
                    .fill(accentColor.opacity(0.12))
                    .frame(width: 32, height: 32)
                Image(systemName: icon)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(accentColor)
            }

            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(.headline)
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            if !files.isEmpty {
                Button(action: openFiles) {
                    Label("Add Files", systemImage: "plus")
                }
                .buttonStyle(.bordered)
                .controlSize(.small)

                Button("Clear All", action: onClear)
                    .buttonStyle(.plain)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(Color(NSColor.windowBackgroundColor))
    }

    // MARK: Drop Zone
    var dropZone: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 16)
                .strokeBorder(
                    isDragOver ? accentColor : Color(NSColor.separatorColor),
                    style: StrokeStyle(lineWidth: 2, dash: isDragOver ? [] : [8, 4])
                )
                .background(
                    RoundedRectangle(cornerRadius: 16)
                        .fill(isDragOver ? accentColor.opacity(0.06) : Color.clear)
                )
                .animation(.easeInOut(duration: 0.2), value: isDragOver)

            VStack(spacing: 16) {
                ZStack {
                    Circle()
                        .fill(accentColor.opacity(0.1))
                        .frame(width: 72, height: 72)
                    Image(systemName: icon)
                        .font(.system(size: 28, weight: .light))
                        .foregroundStyle(accentColor)
                }

                VStack(spacing: 6) {
                    Text("Drop files here")
                        .font(.title3)
                        .fontWeight(.medium)
                    Text("or click to browse")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    Text(acceptedTypeDescription)
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                        .multilineTextAlignment(.center)
                }

                Button(action: openFiles) {
                    Label("Choose Files…", systemImage: "folder")
                }
                .buttonStyle(.borderedProminent)
                .tint(accentColor)
            }
            .padding(40)
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onDrop(of: [.fileURL], isTargeted: $isDragOver) { providers in
            handleDrop(providers: providers)
        }
        .onTapGesture { openFiles() }
    }

    // MARK: File List
    var fileListArea: some View {
        VStack(spacing: 0) {
            // Progress bar when running
            if isRunning {
                VStack(spacing: 0) {
                    ProgressView(value: progress)
                        .progressViewStyle(.linear)
                        .tint(accentColor)
                    Text("\(completedCount) of \(totalCount) files processed")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .padding(.vertical, 6)
                        .padding(.horizontal, 16)
                }
                .padding(.top, 4)

                Divider()
            }

            List {
                ForEach(files) { file in
                    FileRowView(file: file, accentColor: accentColor)
                }
                .onMove { from, to in
                    files.move(fromOffsets: from, toOffset: to)
                }
            }
            .listStyle(.plain)
            .onDrop(of: [.fileURL], isTargeted: $isDragOver) { providers in
                handleDrop(providers: providers)
            }
        }
    }

    // MARK: Bottom Bar
    var bottomBar: some View {
        VStack(spacing: 12) {
            // Output folder picker
            VStack(alignment: .leading, spacing: 6) {
                Text("Output Folder")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fontWeight(.medium)

                HStack {
                    Image(systemName: "folder")
                        .foregroundStyle(.secondary)
                        .font(.caption)

                    Text(outputFolder?.abbreviatedPath ?? "Same as source")
                        .font(.caption)
                        .foregroundStyle(outputFolder == nil ? .secondary : .primary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .frame(maxWidth: .infinity, alignment: .leading)

                    Button("Choose") {
                        selectOutputFolder()
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.mini)
                }
                .padding(8)
                .background(Color(NSColor.textBackgroundColor))
                .clipShape(RoundedRectangle(cornerRadius: 6))
                .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(Color(NSColor.separatorColor), lineWidth: 0.5))
            }

            // Convert button
            Button(action: onConvert) {
                if isRunning {
                    HStack(spacing: 8) {
                        ProgressView()
                            .progressViewStyle(.circular)
                            .controlSize(.small)
                        Text("Processing…")
                    }
                    .frame(maxWidth: .infinity)
                } else {
                    Label(convertButtonTitle, systemImage: "arrow.right.circle.fill")
                        .frame(maxWidth: .infinity)
                }
            }
            .buttonStyle(.borderedProminent)
            .tint(accentColor)
            .controlSize(.large)
            .disabled(files.isEmpty || isRunning)
        }
        .padding(16)
    }

    // MARK: Computed Properties
    var convertButtonTitle: String {
        if files.count == 0 { return "Convert" }
        return "Convert \(files.count) File\(files.count == 1 ? "" : "s")"
    }

    var acceptedTypeDescription: String {
        let names = acceptedTypes.compactMap { $0.localizedDescription }
        if names.isEmpty { return "All supported formats" }
        return "Accepts: " + names.prefix(4).joined(separator: ", ")
    }

    // MARK: Actions
    func openFiles() {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = allowsMultiple
        panel.canChooseDirectories = false
        panel.canChooseFiles = true
        panel.allowedContentTypes = acceptedTypes
        panel.message = "Choose files to process"
        panel.prompt = "Add"

        if panel.runModal() == .OK {
            addURLs(panel.urls)
        }
    }

    func selectOutputFolder() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.message = "Choose output folder"
        panel.prompt = "Select"

        if panel.runModal() == .OK {
            outputFolder = panel.url
        }
    }

    func handleDrop(providers: [NSItemProvider]) -> Bool {
        var added = false
        for provider in providers {
            if provider.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) {
                provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { item, _ in
                    guard let data = item as? Data,
                          let url = URL(dataRepresentation: data, relativeTo: nil) else { return }
                    DispatchQueue.main.async {
                        self.addURLs([url])
                    }
                }
                added = true
            }
        }
        return added
    }

    func addURLs(_ urls: [URL]) {
        let validURLs = urls.filter { url in
            if acceptedTypes.isEmpty { return true }
            guard let type = try? url.resourceValues(forKeys: [.typeIdentifierKey]).typeIdentifier,
                  let uti = UTType(type) else { return true }
            return acceptedTypes.contains { $0 == uti || uti.conforms(to: $0) }
        }
        let newItems = validURLs.map { FileItem(url: $0) }
        if allowsMultiple {
            files.append(contentsOf: newItems)
        } else {
            files = Array(newItems.prefix(1))
        }
    }
}

// MARK: - File Row View
struct FileRowView: View {
    @ObservedObject var file: FileItem
    let accentColor: Color

    var body: some View {
        HStack(spacing: 12) {
            // File icon
            Image(nsImage: file.icon)
                .resizable()
                .frame(width: 32, height: 32)

            VStack(alignment: .leading, spacing: 2) {
                Text(file.filename)
                    .font(.system(size: 13))
                    .lineLimit(1)
                Text(file.formattedSize + fileDimensions)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            // Status
            statusView
        }
        .padding(.vertical, 4)
        .contextMenu {
            if let outputURL = file.outputURL {
                Button("Show in Finder") {
                    NSWorkspace.shared.activateFileViewerSelecting([outputURL])
                }
            }
            Button("Remove") {
                // removal handled by parent
            }
        }
    }

    var fileDimensions: String {
        if file.isImage, let size = ImageService.imageDimensions(at: file.url) {
            return " · \(Int(size.width))×\(Int(size.height))"
        }
        return ""
    }

    @ViewBuilder
    var statusView: some View {
        switch file.status {
        case .pending:
            Text("Pending")
                .font(.caption)
                .foregroundStyle(.secondary)
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(Color(NSColor.controlBackgroundColor))
                .clipShape(Capsule())

        case .processing:
            HStack(spacing: 6) {
                ProgressView()
                    .progressViewStyle(.circular)
                    .controlSize(.mini)
                    .scaleEffect(0.7)
                Text("\(Int(file.progress * 100))%")
                    .font(.caption)
                    .monospacedDigit()
                    .foregroundStyle(.blue)
            }

        case .completed:
            HStack(spacing: 4) {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(.green)
                    .font(.caption)
                Text("Done")
                    .font(.caption)
                    .foregroundStyle(.green)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(Color.green.opacity(0.1))
            .clipShape(Capsule())

        case .failed(let msg):
            HStack(spacing: 4) {
                Image(systemName: "exclamationmark.circle.fill")
                    .foregroundStyle(.red)
                    .font(.caption)
                Text("Failed")
                    .font(.caption)
                    .foregroundStyle(.red)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(Color.red.opacity(0.1))
            .clipShape(Capsule())
            .help(msg)

        case .skipped(let msg):
            Text("Skipped")
                .font(.caption)
                .foregroundStyle(.orange)
                .help(msg)
        }
    }
}

// MARK: - URL Extension
extension URL {
    var abbreviatedPath: String {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        if path.hasPrefix(home) {
            return "~" + path.dropFirst(home.count)
        }
        return lastPathComponent
    }
}
