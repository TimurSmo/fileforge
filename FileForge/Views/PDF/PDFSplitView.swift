import SwiftUI
import UniformTypeIdentifiers

struct PDFSplitView: View {
    @EnvironmentObject var appState: AppState
    @EnvironmentObject var recentFilesManager: RecentFilesManager

    @State private var files: [FileItem] = []
    @State private var outputFolder: URL?
    @State private var outputFilename: String = ""
    @State private var splitMode: SplitMode = .allPages
    @State private var pageRanges: String = ""
    @StateObject private var engine = ConversionEngine()
    @State private var showCompletion = false

    enum SplitMode: String, CaseIterable {
        case allPages = "Every Page"
        case ranges = "Custom Ranges"
    }

    var body: some View {
        BaseToolView(
            title: "Split PDF",
            subtitle: "Split a PDF into separate files",
            icon: "arrow.triangle.branch",
            accentColor: .orange,
            acceptedTypes: [.pdf],
            allowsMultiple: false,
            toolDestination: .pdfSplit,
            files: $files,
            outputFolder: $outputFolder,
            outputFilename: $outputFilename,
            isRunning: engine.isRunning,
            progress: engine.overallProgress,
            completedCount: engine.completedCount,
            totalCount: engine.totalCount,
            onConvert: startSplit,
            onClear: clearFiles
        ) {
            VStack(alignment: .leading, spacing: 16) {
                OptionSectionHeader(title: "Split Mode")

                Picker("Mode", selection: $splitMode) {
                    ForEach(SplitMode.allCases, id: \.self) { mode in
                        Text(mode.rawValue).tag(mode)
                    }
                }
                .pickerStyle(.radioGroup)

                if splitMode == .ranges {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Page Ranges")
                            .font(.caption)
                            .fontWeight(.medium)
                            .foregroundStyle(.secondary)
                        TextField("e.g. 1-3, 5, 7-9", text: $pageRanges)
                            .textFieldStyle(.roundedBorder)
                        Text("Separate ranges with commas. Each range becomes a separate file.")
                            .font(.caption2)
                            .foregroundStyle(.tertiary)
                    }
                }

                Divider()
                TipView(text: "Each output file will be named with the page number(s) it contains.")
            }
        }
        .alert("Split Complete", isPresented: $showCompletion) {
            Button("Show in Finder") { revealOutput() }
            Button("OK") {}
        } message: {
            Text("Your PDF has been split into separate files.")
        }
        .onAppear { outputFolder = appState.defaultOutputFolder }
    }

    func startSplit() {
        guard let file = files.first else { return }

        var opts = TaskOptions()
        opts.pdfPageRanges = splitMode == .ranges ? pageRanges : ""

        let folder = outputFolder ?? file.url.deletingLastPathComponent()

        engine.run(files: files, tool: .pdfSplit, options: opts, outputFolder: folder) { success in
            if success {
                recentFilesManager.add(toolName: "Split PDF", toolIcon: "arrow.triangle.branch", filesCount: 1, outputFolder: folder.abbreviatedPath)
                showCompletion = true
            }
        }
    }

    func clearFiles() { files.removeAll(); engine.cancel() }
    func revealOutput() {
        if let folder = outputFolder ?? files.first?.url.deletingLastPathComponent() {
            NSWorkspace.shared.open(folder)
        }
    }
}
