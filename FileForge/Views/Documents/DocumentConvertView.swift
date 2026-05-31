import SwiftUI
import UniformTypeIdentifiers

struct DocumentConvertView: View {
    @EnvironmentObject var appState: AppState
    @EnvironmentObject var recentFilesManager: RecentFilesManager
    @State private var files: [FileItem] = []
    @State private var outputFolder: URL?
    @State private var outputFilename = ""
    @State private var targetFormat: SupportedDocumentFormat = .pdf
    @StateObject private var engine = ConversionEngine()
    @State private var showCompletion = false

    private let docTypes: [UTType] = [
        .pdf, .rtf, .html, .plainText,
        UTType(filenameExtension: "docx") ?? .data,
        UTType(filenameExtension: "doc") ?? .data,
        UTType(filenameExtension: "md") ?? .plainText
    ]

    var body: some View {
        BaseToolView(
            title: "Convert Documents",
            subtitle: "Convert between document formats",
            icon: "doc.badge.arrow.up",
            accentColor: .green,
            acceptedTypes: docTypes,
            allowsMultiple: true,
            toolDestination: .documentConvert,
            files: $files,
            outputFolder: $outputFolder,
            outputFilename: $outputFilename,
            isRunning: engine.isRunning,
            progress: engine.overallProgress,
            completedCount: engine.completedCount,
            totalCount: engine.totalCount,
            onConvert: start,
            onClear: { files.removeAll(); engine.cancel() }
        ) {
            VStack(alignment: .leading, spacing: 16) {
                OptionSectionHeader(title: "Convert To")
                Picker("Format", selection: $targetFormat) {
                    ForEach(SupportedDocumentFormat.allCases) { f in
                        Text(f.rawValue).tag(f)
                    }
                }
                .pickerStyle(.radioGroup)

                Divider()

                OptionSectionHeader(title: "Supported Input Formats")
                VStack(alignment: .leading, spacing: 4) {
                    ForEach([
                        ("TXT / MD", "Plain text and Markdown"),
                        ("RTF", "Rich text with basic formatting"),
                        ("HTML", "Web pages (text extracted)"),
                        ("DOCX", "Word documents (text extracted)"),
                        ("PDF", "PDF text extraction")
                    ], id: \.0) { name, desc in
                        HStack(alignment: .top, spacing: 8) {
                            Text("•").foregroundStyle(.secondary)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(name).font(.caption).fontWeight(.semibold)
                                Text(desc).font(.caption2).foregroundStyle(.secondary)
                            }
                        }
                    }
                }

                Divider()
                TipView(text: "Complex formatting may not fully transfer between all formats.")
            }
        }
        .alert("Conversion Complete", isPresented: $showCompletion) {
            Button("Show in Finder") { revealOutput() }
            Button("OK") {}
        } message: {
            Text("Documents converted successfully.")
        }
        .onAppear {
            outputFolder = appState.defaultOutputFolder
        }
    }

    func start() {
        var opts = TaskOptions()
        opts.targetDocumentFormat = targetFormat
        let folder = outputFolder ?? files.first?.url.deletingLastPathComponent() ?? FileManager.default.homeDirectoryForCurrentUser
        engine.run(files: files, tool: .documentConvert, options: opts, outputFolder: folder) { _ in
            recentFilesManager.add(toolName: "Convert Documents", toolIcon: "doc.badge.arrow.up", filesCount: files.count, outputFolder: folder.abbreviatedPath)
            showCompletion = true
        }
    }

    func revealOutput() {
        if let f = outputFolder ?? files.first?.url.deletingLastPathComponent() {
            NSWorkspace.shared.open(f)
        }
    }
}
