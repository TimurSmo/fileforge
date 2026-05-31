import SwiftUI
import UniformTypeIdentifiers

struct PDFMergeView: View {
    @EnvironmentObject var appState: AppState
    @EnvironmentObject var recentFilesManager: RecentFilesManager

    @State private var files: [FileItem] = []
    @State private var outputFolder: URL?
    @State private var outputFilename: String = "merged"
    @StateObject private var engine = ConversionEngine()
    @State private var showCompletion = false

    var body: some View {
        BaseToolView(
            title: "Merge PDF",
            subtitle: "Combine multiple PDFs into a single document",
            icon: "arrow.triangle.merge",
            accentColor: .red,
            acceptedTypes: [.pdf],
            allowsMultiple: true,
            toolDestination: .pdfMerge,
            files: $files,
            outputFolder: $outputFolder,
            outputFilename: $outputFilename,
            isRunning: engine.isRunning,
            progress: engine.overallProgress,
            completedCount: engine.completedCount,
            totalCount: engine.totalCount,
            onConvert: startMerge,
            onClear: clearFiles
        ) {
            VStack(alignment: .leading, spacing: 16) {
                OptionSectionHeader(title: "Output File")

                LabeledTextField(label: "Filename", placeholder: "merged", text: $outputFilename)

                Divider()

                OptionSectionHeader(title: "Tips")
                TipView(text: "Drag files in the list to change merge order.")
                TipView(text: "All pages from each PDF will be included in the order shown.")
            }
        }
        .alert("Merge Complete", isPresented: $showCompletion) {
            Button("Show in Finder") { revealOutput() }
            Button("OK") {}
        } message: {
            Text("Your PDFs have been merged successfully.")
        }
        .onAppear {
            outputFolder = appState.defaultOutputFolder
        }
    }

    func startMerge() {
        var opts = TaskOptions()
        opts.outputFilename = outputFilename.isEmpty ? "merged" : outputFilename

        let folder = outputFolder ?? files.first?.url.deletingLastPathComponent() ?? FileManager.default.homeDirectoryForCurrentUser

        engine.run(files: files, tool: .pdfMerge, options: opts, outputFolder: folder) { success in
            if success {
                recentFilesManager.add(toolName: "Merge PDF", toolIcon: "arrow.triangle.merge", filesCount: files.count, outputFolder: folder.abbreviatedPath)
                if appState.openOutputFolderAfterConversion {
                    NSWorkspace.shared.open(folder)
                }
                showCompletion = true
            }
        }
    }

    func clearFiles() {
        files.removeAll()
        engine.cancel()
    }

    func revealOutput() {
        guard let folder = outputFolder ?? files.first?.url.deletingLastPathComponent() else { return }
        NSWorkspace.shared.open(folder)
    }
}
