import SwiftUI
import UniformTypeIdentifiers
import PDFKit

// MARK: - PDF Compress
struct PDFCompressView: View {
    @EnvironmentObject var appState: AppState
    @EnvironmentObject var recentFilesManager: RecentFilesManager
    @State private var files: [FileItem] = []
    @State private var outputFolder: URL?
    @State private var outputFilename = ""
    @State private var compressionLevel: PDFCompressionLevel = .medium
    @StateObject private var engine = ConversionEngine()
    @State private var showCompletion = false

    var body: some View {
        BaseToolView(
            title: "Compress PDF", subtitle: "Reduce PDF file size",
            icon: "archivebox", accentColor: .purple, acceptedTypes: [.pdf], allowsMultiple: true,
            toolDestination: .pdfCompress, files: $files, outputFolder: $outputFolder,
            outputFilename: $outputFilename, isRunning: engine.isRunning, progress: engine.overallProgress,
            completedCount: engine.completedCount, totalCount: engine.totalCount,
            onConvert: start, onClear: { files.removeAll(); engine.cancel() }
        ) {
            VStack(alignment: .leading, spacing: 16) {
                OptionSectionHeader(title: "Compression Level")
                Picker("Level", selection: $compressionLevel) {
                    ForEach(PDFCompressionLevel.allCases, id: \.self) { l in
                        Text(l.displayName).tag(l)
                    }
                }
                .pickerStyle(.radioGroup)
                Divider()
                TipView(text: "Higher compression may reduce image quality in your PDF.")
            }
        }
        .alert("Compression Complete", isPresented: $showCompletion) {
            Button("Show in Finder") { revealOutput() }
            Button("OK") {}
        } message: { Text("Files compressed successfully.") }
        .onAppear { outputFolder = appState.defaultOutputFolder; compressionLevel = appState.defaultPDFCompression }
    }

    func start() {
        var opts = TaskOptions(); opts.pdfCompression = compressionLevel
        let folder = outputFolder ?? files.first?.url.deletingLastPathComponent() ?? FileManager.default.homeDirectoryForCurrentUser
        engine.run(files: files, tool: .pdfCompress, options: opts, outputFolder: folder) { success in
            if success { recentFilesManager.add(toolName: "Compress PDF", toolIcon: "archivebox", filesCount: files.count, outputFolder: folder.abbreviatedPath); showCompletion = true }
        }
    }
    func revealOutput() { if let f = outputFolder ?? files.first?.url.deletingLastPathComponent() { NSWorkspace.shared.open(f) } }
}

// MARK: - PDF Rotate
struct PDFRotateView: View {
    @EnvironmentObject var appState: AppState
    @EnvironmentObject var recentFilesManager: RecentFilesManager
    @State private var files: [FileItem] = []
    @State private var outputFolder: URL?
    @State private var outputFilename = ""
    @State private var rotationAngle: Int = 90
    @StateObject private var engine = ConversionEngine()
    @State private var showCompletion = false

    var body: some View {
        BaseToolView(
            title: "Rotate PDF", subtitle: "Rotate all pages in a PDF",
            icon: "rotate.right", accentColor: .teal, acceptedTypes: [.pdf], allowsMultiple: true,
            toolDestination: .pdfRotate, files: $files, outputFolder: $outputFolder,
            outputFilename: $outputFilename, isRunning: engine.isRunning, progress: engine.overallProgress,
            completedCount: engine.completedCount, totalCount: engine.totalCount,
            onConvert: start, onClear: { files.removeAll(); engine.cancel() }
        ) {
            VStack(alignment: .leading, spacing: 16) {
                OptionSectionHeader(title: "Rotation")
                Picker("Rotate by", selection: $rotationAngle) {
                    Text("90° Clockwise").tag(90)
                    Text("90° Counter-clockwise").tag(270)
                    Text("180°").tag(180)
                }
                .pickerStyle(.radioGroup)
                Divider()
                TipView(text: "All pages in each PDF will be rotated by the selected angle.")
            }
        }
        .alert("Rotation Complete", isPresented: $showCompletion) {
            Button("Show in Finder") { revealOutput() }
            Button("OK") {}
        } message: { Text("Files rotated successfully.") }
        .onAppear { outputFolder = appState.defaultOutputFolder }
    }

    func start() {
        var opts = TaskOptions(); opts.pdfRotationAngle = rotationAngle
        let folder = outputFolder ?? files.first?.url.deletingLastPathComponent() ?? FileManager.default.homeDirectoryForCurrentUser
        engine.run(files: files, tool: .pdfRotate, options: opts, outputFolder: folder) { _ in
            recentFilesManager.add(toolName: "Rotate PDF", toolIcon: "rotate.right", filesCount: files.count, outputFolder: folder.abbreviatedPath)
            showCompletion = true
        }
    }
    func revealOutput() { if let f = outputFolder ?? files.first?.url.deletingLastPathComponent() { NSWorkspace.shared.open(f) } }
}

// MARK: - PDF Rearrange
struct PDFRearrangeView: View {
    @EnvironmentObject var appState: AppState
    @EnvironmentObject var recentFilesManager: RecentFilesManager
    @State private var files: [FileItem] = []
    @State private var outputFolder: URL?
    @State private var outputFilename = ""
    @State private var pages: [PDFPageItem] = []
    @State private var loadingPages = false
    @StateObject private var engine = ConversionEngine()
    @State private var showCompletion = false

    struct PDFPageItem: Identifiable {
        let id = UUID()
        var pageIndex: Int
        var label: String
    }

    var body: some View {
        BaseToolView(
            title: "Rearrange Pages", subtitle: "Drag to reorder PDF pages",
            icon: "rectangle.on.rectangle", accentColor: .indigo, acceptedTypes: [.pdf], allowsMultiple: false,
            toolDestination: .pdfRearrange, files: $files, outputFolder: $outputFolder,
            outputFilename: $outputFilename, isRunning: engine.isRunning, progress: engine.overallProgress,
            completedCount: engine.completedCount, totalCount: engine.totalCount,
            onConvert: start, onClear: { files.removeAll(); pages.removeAll(); engine.cancel() }
        ) {
            VStack(alignment: .leading, spacing: 12) {
                OptionSectionHeader(title: "Page Order")
                if loadingPages {
                    ProgressView("Loading pages…").padding()
                } else if pages.isEmpty && !files.isEmpty {
                    Button("Load Page List") { loadPages() }.buttonStyle(.bordered)
                } else {
                    List {
                        ForEach(pages) { page in
                            Label(page.label, systemImage: "doc").padding(.vertical, 2)
                        }
                        .onMove { from, to in pages.move(fromOffsets: from, toOffset: to) }
                    }
                    .frame(height: min(CGFloat(pages.count * 32 + 20), 300))
                    .listStyle(.plain)
                    .background(Color(NSColor.controlBackgroundColor))
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                }
                Divider()
                TipView(text: "Drag pages in the list above to set the new order.")
            }
        }
        .alert("Rearrangement Complete", isPresented: $showCompletion) {
            Button("Show in Finder") { revealOutput() }
            Button("OK") {}
        } message: { Text("Pages rearranged successfully.") }
        .onAppear { outputFolder = appState.defaultOutputFolder }
        .onChange(of: files) { _ in pages.removeAll() }
    }

    func loadPages() {
        guard let file = files.first, let doc = PDFDocument(url: file.url) else { return }
        loadingPages = true
        DispatchQueue.global().async {
            var items: [PDFPageItem] = []
            for i in 0..<doc.pageCount {
                items.append(PDFPageItem(pageIndex: i, label: "Page \(i + 1)"))
            }
            DispatchQueue.main.async { pages = items; loadingPages = false }
        }
    }

    func start() {
        guard let file = files.first else { return }
        let newOrder = pages.map { $0.pageIndex }
        let folder = outputFolder ?? file.url.deletingLastPathComponent()
        let outURL = uniqueURL(folder.appendingPathComponent("\(file.displayName)_rearranged.pdf"))

        engine.isRunning = true
        DispatchQueue.global().async {
            do {
                try PDFService.rearrangePDF(file: file, outputURL: outURL, newOrder: newOrder) { p in
                    DispatchQueue.main.async { self.engine.overallProgress = p }
                }
                DispatchQueue.main.async {
                    self.engine.isRunning = false
                    self.engine.overallProgress = 1
                    self.recentFilesManager.add(toolName: "Rearrange PDF", toolIcon: "rectangle.on.rectangle", filesCount: 1, outputFolder: folder.abbreviatedPath)
                    self.showCompletion = true
                }
            } catch {
                DispatchQueue.main.async { self.engine.isRunning = false }
            }
        }
    }
    func revealOutput() { if let f = outputFolder ?? files.first?.url.deletingLastPathComponent() { NSWorkspace.shared.open(f) } }
}

// MARK: - PDF Extract
struct PDFExtractView: View {
    @EnvironmentObject var appState: AppState
    @EnvironmentObject var recentFilesManager: RecentFilesManager
    @State private var files: [FileItem] = []
    @State private var outputFolder: URL?
    @State private var outputFilename = "extracted"
    @State private var pageRanges = ""
    @StateObject private var engine = ConversionEngine()
    @State private var showCompletion = false

    var body: some View {
        BaseToolView(
            title: "Extract Pages", subtitle: "Pull specific pages into a new PDF",
            icon: "doc.on.doc", accentColor: .cyan, acceptedTypes: [.pdf], allowsMultiple: false,
            toolDestination: .pdfExtract, files: $files, outputFolder: $outputFolder,
            outputFilename: $outputFilename, isRunning: engine.isRunning, progress: engine.overallProgress,
            completedCount: engine.completedCount, totalCount: engine.totalCount,
            onConvert: start, onClear: { files.removeAll(); engine.cancel() }
        ) {
            VStack(alignment: .leading, spacing: 16) {
                OptionSectionHeader(title: "Pages to Extract")
                VStack(alignment: .leading, spacing: 6) {
                    Text("Page Ranges").font(.caption).fontWeight(.medium).foregroundStyle(.secondary)
                    TextField("e.g. 1, 3-5, 8", text: $pageRanges).textFieldStyle(.roundedBorder)
                    Text("Separate multiple ranges with commas.").font(.caption2).foregroundStyle(.tertiary)
                }
                LabeledTextField(label: "Output Filename", placeholder: "extracted", text: $outputFilename)
            }
        }
        .alert("Extraction Complete", isPresented: $showCompletion) {
            Button("Show in Finder") { revealOutput() }
            Button("OK") {}
        } message: { Text("Pages extracted to new PDF.") }
        .onAppear { outputFolder = appState.defaultOutputFolder }
    }

    func start() {
        guard !pageRanges.isEmpty else { return }
        var opts = TaskOptions(); opts.pdfPageRanges = pageRanges; opts.outputFilename = outputFilename
        let folder = outputFolder ?? files.first?.url.deletingLastPathComponent() ?? FileManager.default.homeDirectoryForCurrentUser
        engine.run(files: files, tool: .pdfExtract, options: opts, outputFolder: folder) { _ in
            recentFilesManager.add(toolName: "Extract Pages", toolIcon: "doc.on.doc", filesCount: 1, outputFolder: folder.abbreviatedPath)
            showCompletion = true
        }
    }
    func revealOutput() { if let f = outputFolder ?? files.first?.url.deletingLastPathComponent() { NSWorkspace.shared.open(f) } }
}

// MARK: - PDF Watermark
struct PDFWatermarkView: View {
    @EnvironmentObject var appState: AppState
    @EnvironmentObject var recentFilesManager: RecentFilesManager
    @State private var files: [FileItem] = []
    @State private var outputFolder: URL?
    @State private var outputFilename = ""
    @State private var watermarkMode: WatermarkMode = .text
    @State private var watermarkText = "CONFIDENTIAL"
    @State private var watermarkImageURL: URL?
    @State private var opacity: Double = 0.3
    @StateObject private var engine = ConversionEngine()
    @State private var showCompletion = false

    enum WatermarkMode: String, CaseIterable { case text = "Text", image = "Image" }

    var body: some View {
        BaseToolView(
            title: "Watermark PDF", subtitle: "Add text or image watermarks",
            icon: "drop.halffull", accentColor: .mint, acceptedTypes: [.pdf], allowsMultiple: true,
            toolDestination: .pdfWatermark, files: $files, outputFolder: $outputFolder,
            outputFilename: $outputFilename, isRunning: engine.isRunning, progress: engine.overallProgress,
            completedCount: engine.completedCount, totalCount: engine.totalCount,
            onConvert: start, onClear: { files.removeAll(); engine.cancel() }
        ) {
            VStack(alignment: .leading, spacing: 16) {
                OptionSectionHeader(title: "Watermark Type")
                Picker("Type", selection: $watermarkMode) {
                    ForEach(WatermarkMode.allCases, id: \.self) { m in Text(m.rawValue).tag(m) }
                }.pickerStyle(.segmented)

                if watermarkMode == .text {
                    LabeledTextField(label: "Watermark Text", placeholder: "CONFIDENTIAL", text: $watermarkText)
                } else {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Image File").font(.caption).fontWeight(.medium).foregroundStyle(.secondary)
                        HStack {
                            Text(watermarkImageURL?.lastPathComponent ?? "No image selected").font(.caption).foregroundStyle(.secondary).lineLimit(1)
                            Spacer()
                            Button("Choose…") { selectWatermarkImage() }.buttonStyle(.bordered).controlSize(.small)
                        }
                    }
                }

                VStack(alignment: .leading, spacing: 6) {
                    HStack { Text("Opacity").font(.caption).fontWeight(.medium).foregroundStyle(.secondary); Spacer(); Text("\(Int(opacity * 100))%").font(.caption.monospacedDigit()).foregroundStyle(.secondary) }
                    Slider(value: $opacity, in: 0.05...0.8)
                }
            }
        }
        .alert("Watermark Applied", isPresented: $showCompletion) {
            Button("Show in Finder") { revealOutput() }
            Button("OK") {}
        } message: { Text("Watermarks added to all files.") }
        .onAppear { outputFolder = appState.defaultOutputFolder }
    }

    func selectWatermarkImage() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.jpeg, .png, .tiff]
        if panel.runModal() == .OK { watermarkImageURL = panel.url }
    }

    func start() {
        var opts = TaskOptions()
        opts.pdfWatermarkText = watermarkMode == .text ? watermarkText : ""
        opts.pdfWatermarkImageURL = watermarkMode == .image ? watermarkImageURL : nil
        opts.pdfWatermarkOpacity = opacity
        let folder = outputFolder ?? files.first?.url.deletingLastPathComponent() ?? FileManager.default.homeDirectoryForCurrentUser
        engine.run(files: files, tool: .pdfWatermark, options: opts, outputFolder: folder) { _ in
            recentFilesManager.add(toolName: "Watermark PDF", toolIcon: "drop.halffull", filesCount: files.count, outputFolder: folder.abbreviatedPath)
            showCompletion = true
        }
    }
    func revealOutput() { if let f = outputFolder ?? files.first?.url.deletingLastPathComponent() { NSWorkspace.shared.open(f) } }
}

// MARK: - PDF Protect
struct PDFProtectView: View {
    @EnvironmentObject var appState: AppState
    @EnvironmentObject var recentFilesManager: RecentFilesManager
    @State private var files: [FileItem] = []
    @State private var outputFolder: URL?
    @State private var outputFilename = ""
    @State private var password = ""
    @State private var confirmPassword = ""
    @StateObject private var engine = ConversionEngine()
    @State private var showCompletion = false
    @State private var passwordMismatch = false

    var body: some View {
        BaseToolView(
            title: "Protect PDF", subtitle: "Password protect your PDF files",
            icon: "lock.doc", accentColor: .red, acceptedTypes: [.pdf], allowsMultiple: true,
            toolDestination: .pdfProtect, files: $files, outputFolder: $outputFolder,
            outputFilename: $outputFilename, isRunning: engine.isRunning, progress: engine.overallProgress,
            completedCount: engine.completedCount, totalCount: engine.totalCount,
            onConvert: start, onClear: { files.removeAll(); engine.cancel() }
        ) {
            VStack(alignment: .leading, spacing: 16) {
                OptionSectionHeader(title: "Password")
                VStack(alignment: .leading, spacing: 8) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Password").font(.caption).fontWeight(.medium).foregroundStyle(.secondary)
                        SecureField("Enter password", text: $password).textFieldStyle(.roundedBorder)
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Confirm Password").font(.caption).fontWeight(.medium).foregroundStyle(.secondary)
                        SecureField("Confirm password", text: $confirmPassword).textFieldStyle(.roundedBorder)
                    }
                    if passwordMismatch { Text("Passwords do not match.").font(.caption).foregroundStyle(.red) }
                }
                Divider()
                TipView(text: "The same password will be used to open and edit the PDF.")
            }
        }
        .alert("Protection Applied", isPresented: $showCompletion) {
            Button("Show in Finder") { revealOutput() }; Button("OK") {}
        } message: { Text("Files have been password protected.") }
        .onAppear { outputFolder = appState.defaultOutputFolder }
    }

    func start() {
        guard password == confirmPassword else { passwordMismatch = true; return }
        guard !password.isEmpty else { return }
        passwordMismatch = false
        var opts = TaskOptions(); opts.pdfPassword = password
        let folder = outputFolder ?? files.first?.url.deletingLastPathComponent() ?? FileManager.default.homeDirectoryForCurrentUser
        engine.run(files: files, tool: .pdfProtect, options: opts, outputFolder: folder) { _ in
            recentFilesManager.add(toolName: "Protect PDF", toolIcon: "lock.doc", filesCount: files.count, outputFolder: folder.abbreviatedPath)
            showCompletion = true
        }
    }
    func revealOutput() { if let f = outputFolder ?? files.first?.url.deletingLastPathComponent() { NSWorkspace.shared.open(f) } }
}

// MARK: - PDF Unlock
struct PDFUnlockView: View {
    @EnvironmentObject var appState: AppState
    @EnvironmentObject var recentFilesManager: RecentFilesManager
    @State private var files: [FileItem] = []
    @State private var outputFolder: URL?
    @State private var outputFilename = ""
    @State private var password = ""
    @StateObject private var engine = ConversionEngine()
    @State private var showCompletion = false

    var body: some View {
        BaseToolView(
            title: "Unlock PDF", subtitle: "Remove password protection from PDFs",
            icon: "lock.open.doc", accentColor: .green, acceptedTypes: [.pdf], allowsMultiple: true,
            toolDestination: .pdfUnlock, files: $files, outputFolder: $outputFolder,
            outputFilename: $outputFilename, isRunning: engine.isRunning, progress: engine.overallProgress,
            completedCount: engine.completedCount, totalCount: engine.totalCount,
            onConvert: start, onClear: { files.removeAll(); engine.cancel() }
        ) {
            VStack(alignment: .leading, spacing: 16) {
                OptionSectionHeader(title: "Password")
                VStack(alignment: .leading, spacing: 4) {
                    Text("Current Password").font(.caption).fontWeight(.medium).foregroundStyle(.secondary)
                    SecureField("Enter current password", text: $password).textFieldStyle(.roundedBorder)
                    Text("Leave blank if the PDF has no open password.").font(.caption2).foregroundStyle(.tertiary)
                }
            }
        }
        .alert("Unlock Complete", isPresented: $showCompletion) {
            Button("Show in Finder") { revealOutput() }; Button("OK") {}
        } message: { Text("Password removed from files.") }
        .onAppear { outputFolder = appState.defaultOutputFolder }
    }

    func start() {
        var opts = TaskOptions(); opts.pdfPassword = password
        let folder = outputFolder ?? files.first?.url.deletingLastPathComponent() ?? FileManager.default.homeDirectoryForCurrentUser
        engine.run(files: files, tool: .pdfUnlock, options: opts, outputFolder: folder) { _ in
            recentFilesManager.add(toolName: "Unlock PDF", toolIcon: "lock.open.doc", filesCount: files.count, outputFolder: folder.abbreviatedPath)
            showCompletion = true
        }
    }
    func revealOutput() { if let f = outputFolder ?? files.first?.url.deletingLastPathComponent() { NSWorkspace.shared.open(f) } }
}

// MARK: - Images to PDF
struct ImagesToPDFView: View {
    @EnvironmentObject var appState: AppState
    @EnvironmentObject var recentFilesManager: RecentFilesManager
    @State private var files: [FileItem] = []
    @State private var outputFolder: URL?
    @State private var outputFilename = "images"
    @StateObject private var engine = ConversionEngine()
    @State private var showCompletion = false

    private let imageTypes: [UTType] = [.jpeg, .png, .tiff, .bmp, .gif, .heic, UTType("public.webp")].compactMap { $0 }

    var body: some View {
        BaseToolView(
            title: "Images to PDF", subtitle: "Pack images into a single PDF",
            icon: "photo.on.rectangle", accentColor: .blue, acceptedTypes: imageTypes, allowsMultiple: true,
            toolDestination: .imagesToPDF, files: $files, outputFolder: $outputFolder,
            outputFilename: $outputFilename, isRunning: engine.isRunning, progress: engine.overallProgress,
            completedCount: engine.completedCount, totalCount: engine.totalCount,
            onConvert: start, onClear: { files.removeAll(); engine.cancel() }
        ) {
            VStack(alignment: .leading, spacing: 16) {
                OptionSectionHeader(title: "Output File")
                LabeledTextField(label: "Filename", placeholder: "images", text: $outputFilename)
                Divider()
                TipView(text: "Each image becomes one page. Drag to reorder.")
            }
        }
        .alert("PDF Created", isPresented: $showCompletion) {
            Button("Show in Finder") { revealOutput() }; Button("OK") {}
        } message: { Text("Images packed into PDF successfully.") }
        .onAppear { outputFolder = appState.defaultOutputFolder }
    }

    func start() {
        var opts = TaskOptions(); opts.outputFilename = outputFilename.isEmpty ? "images" : outputFilename
        let folder = outputFolder ?? files.first?.url.deletingLastPathComponent() ?? FileManager.default.homeDirectoryForCurrentUser
        engine.run(files: files, tool: .imagesToPDF, options: opts, outputFolder: folder) { _ in
            recentFilesManager.add(toolName: "Images to PDF", toolIcon: "photo.on.rectangle", filesCount: files.count, outputFolder: folder.abbreviatedPath)
            showCompletion = true
        }
    }
    func revealOutput() { if let f = outputFolder ?? files.first?.url.deletingLastPathComponent() { NSWorkspace.shared.open(f) } }
}

// MARK: - PDF to Images
struct PDFToImagesView: View {
    @EnvironmentObject var appState: AppState
    @EnvironmentObject var recentFilesManager: RecentFilesManager
    @State private var files: [FileItem] = []
    @State private var outputFolder: URL?
    @State private var outputFilename = ""
    @State private var outputFormat: SupportedImageFormat = .jpeg
    @State private var quality: Double = 0.85
    @StateObject private var engine = ConversionEngine()
    @State private var showCompletion = false

    var body: some View {
        BaseToolView(
            title: "PDF to Images", subtitle: "Export each PDF page as an image",
            icon: "rectangle.on.rectangle.slash", accentColor: .orange, acceptedTypes: [.pdf], allowsMultiple: true,
            toolDestination: .pdfToImages, files: $files, outputFolder: $outputFolder,
            outputFilename: $outputFilename, isRunning: engine.isRunning, progress: engine.overallProgress,
            completedCount: engine.completedCount, totalCount: engine.totalCount,
            onConvert: start, onClear: { files.removeAll(); engine.cancel() }
        ) {
            VStack(alignment: .leading, spacing: 16) {
                OptionSectionHeader(title: "Output Format")
                Picker("Format", selection: $outputFormat) {
                    ForEach([SupportedImageFormat.jpeg, .png, .tiff], id: \.self) { f in Text(f.rawValue).tag(f) }
                }.pickerStyle(.radioGroup)

                if outputFormat == .jpeg {
                    QualitySlider(quality: $quality)
                }
                Divider()
                TipView(text: "Each page becomes a separate image file, numbered sequentially.")
            }
        }
        .alert("Export Complete", isPresented: $showCompletion) {
            Button("Show in Finder") { revealOutput() }; Button("OK") {}
        } message: { Text("PDF pages exported as images.") }
        .onAppear { outputFolder = appState.defaultOutputFolder; quality = appState.defaultImageQuality }
    }

    func start() {
        var opts = TaskOptions(); opts.pdfOutputFormat = outputFormat; opts.imageQuality = quality
        let folder = outputFolder ?? files.first?.url.deletingLastPathComponent() ?? FileManager.default.homeDirectoryForCurrentUser
        engine.run(files: files, tool: .pdfToImages, options: opts, outputFolder: folder) { _ in
            recentFilesManager.add(toolName: "PDF to Images", toolIcon: "rectangle.on.rectangle.slash", filesCount: files.count, outputFolder: folder.abbreviatedPath)
            showCompletion = true
        }
    }
    func revealOutput() { if let f = outputFolder ?? files.first?.url.deletingLastPathComponent() { NSWorkspace.shared.open(f) } }
}
