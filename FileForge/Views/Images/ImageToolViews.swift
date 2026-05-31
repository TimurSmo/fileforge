import SwiftUI
import UniformTypeIdentifiers

private let imageUTTypes: [UTType] = [.jpeg, .png, .tiff, .bmp, .gif, .heic, UTType("public.webp")].compactMap { $0 }

// MARK: - Image Convert
struct ImageConvertView: View {
    @EnvironmentObject var appState: AppState
    @EnvironmentObject var recentFilesManager: RecentFilesManager
    @State private var files: [FileItem] = []
    @State private var outputFolder: URL?
    @State private var outputFilename = ""
    @State private var targetFormat: SupportedImageFormat = .jpeg
    @State private var quality: Double = 0.85
    @StateObject private var engine = ConversionEngine()
    @State private var showCompletion = false

    var body: some View {
        BaseToolView(
            title: "Convert Images", subtitle: "Convert between image formats",
            icon: "arrow.2.squarepath", accentColor: .blue, acceptedTypes: imageUTTypes, allowsMultiple: true,
            toolDestination: .imageConvert, files: $files, outputFolder: $outputFolder,
            outputFilename: $outputFilename, isRunning: engine.isRunning, progress: engine.overallProgress,
            completedCount: engine.completedCount, totalCount: engine.totalCount,
            onConvert: start, onClear: { files.removeAll(); engine.cancel() }
        ) {
            VStack(alignment: .leading, spacing: 16) {
                OptionSectionHeader(title: "Output Format")
                Picker("Format", selection: $targetFormat) {
                    ForEach(SupportedImageFormat.allCases) { f in Text(f.rawValue).tag(f) }
                }
                .pickerStyle(.menu)
                .frame(maxWidth: .infinity, alignment: .leading)

                if targetFormat == .jpeg {
                    QualitySlider(quality: $quality)
                }

                Divider()
                TipView(text: "HEIC files will be read natively on macOS 10.13+.")
                if targetFormat == .webp {
                    TipView(text: "WebP output is saved as PNG (macOS does not support native WebP encoding).")
                }
            }
        }
        .alert("Conversion Complete", isPresented: $showCompletion) {
            Button("Show in Finder") { revealOutput() }; Button("OK") {}
        } message: { Text("Images converted successfully.") }
        .onAppear { outputFolder = appState.defaultOutputFolder; quality = appState.defaultImageQuality }
    }

    func start() {
        var opts = TaskOptions(); opts.targetImageFormat = targetFormat; opts.imageQuality = quality
        let folder = outputFolder ?? files.first?.url.deletingLastPathComponent() ?? FileManager.default.homeDirectoryForCurrentUser
        engine.run(files: files, tool: .imageConvert, options: opts, outputFolder: folder) { _ in
            recentFilesManager.add(toolName: "Convert Images", toolIcon: "arrow.2.squarepath", filesCount: files.count, outputFolder: folder.abbreviatedPath)
            showCompletion = true
        }
    }
    func revealOutput() { if let f = outputFolder ?? files.first?.url.deletingLastPathComponent() { NSWorkspace.shared.open(f) } }
}

// MARK: - Image Resize
struct ImageResizeView: View {
    @EnvironmentObject var appState: AppState
    @EnvironmentObject var recentFilesManager: RecentFilesManager
    @State private var files: [FileItem] = []
    @State private var outputFolder: URL?
    @State private var outputFilename = ""
    @State private var targetFormat: SupportedImageFormat = .jpeg
    @State private var quality: Double = 0.85
    @State private var widthStr: String = ""
    @State private var heightStr: String = ""
    @State private var maintainAspectRatio = true
    @State private var resizeMode: ResizeMode = .dimensions
    @StateObject private var engine = ConversionEngine()
    @State private var showCompletion = false

    enum ResizeMode: String, CaseIterable { case dimensions = "By Dimensions", percentage = "By Percentage" }
    @State private var percentage: Double = 50

    var body: some View {
        BaseToolView(
            title: "Resize Images", subtitle: "Scale images to a specific size",
            icon: "aspectratio", accentColor: .indigo, acceptedTypes: imageUTTypes, allowsMultiple: true,
            toolDestination: .imageResize, files: $files, outputFolder: $outputFolder,
            outputFilename: $outputFilename, isRunning: engine.isRunning, progress: engine.overallProgress,
            completedCount: engine.completedCount, totalCount: engine.totalCount,
            onConvert: start, onClear: { files.removeAll(); engine.cancel() }
        ) {
            VStack(alignment: .leading, spacing: 16) {
                OptionSectionHeader(title: "Resize Mode")
                Picker("Mode", selection: $resizeMode) {
                    ForEach(ResizeMode.allCases, id: \.self) { m in Text(m.rawValue).tag(m) }
                }.pickerStyle(.segmented)

                if resizeMode == .dimensions {
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Width (px)").font(.caption).fontWeight(.medium).foregroundStyle(.secondary)
                            TextField("e.g. 1920", text: $widthStr).textFieldStyle(.roundedBorder)
                        }
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Height (px)").font(.caption).fontWeight(.medium).foregroundStyle(.secondary)
                            TextField("e.g. 1080", text: $heightStr).textFieldStyle(.roundedBorder)
                        }
                    }
                    Toggle("Maintain aspect ratio", isOn: $maintainAspectRatio)
                } else {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text("Scale").font(.caption).fontWeight(.medium).foregroundStyle(.secondary)
                            Spacer()
                            Text("\(Int(percentage))%").font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                        }
                        Slider(value: $percentage, in: 5...200, step: 5)
                    }
                }

                Divider()
                OptionSectionHeader(title: "Output Format")
                Picker("Format", selection: $targetFormat) {
                    ForEach(SupportedImageFormat.allCases) { f in Text(f.rawValue).tag(f) }
                }.pickerStyle(.menu).frame(maxWidth: .infinity, alignment: .leading)

                if targetFormat == .jpeg { QualitySlider(quality: $quality) }
            }
        }
        .alert("Resize Complete", isPresented: $showCompletion) {
            Button("Show in Finder") { revealOutput() }; Button("OK") {}
        } message: { Text("Images resized successfully.") }
        .onAppear { outputFolder = appState.defaultOutputFolder; quality = appState.defaultImageQuality }
    }

    func start() {
        var opts = TaskOptions()
        opts.targetImageFormat = targetFormat
        opts.imageQuality = quality
        opts.maintainAspectRatio = maintainAspectRatio

        if resizeMode == .dimensions {
            opts.imageWidth = Int(widthStr)
            opts.imageHeight = Int(heightStr)
        } else {
            // Percentage mode: we use nil as signal and handle in engine by passing percentage as both
            // We compute dimensions in engine based on source image
            opts.imageWidth = nil
            opts.imageHeight = nil
            // Store percentage as a sentinel: use imageMaxDimension to carry it
            opts.imageMaxDimension = Int(percentage)
        }

        let folder = outputFolder ?? files.first?.url.deletingLastPathComponent() ?? FileManager.default.homeDirectoryForCurrentUser
        engine.run(files: files, tool: .imageResize, options: opts, outputFolder: folder) { _ in
            recentFilesManager.add(toolName: "Resize Images", toolIcon: "aspectratio", filesCount: files.count, outputFolder: folder.abbreviatedPath)
            showCompletion = true
        }
    }
    func revealOutput() { if let f = outputFolder ?? files.first?.url.deletingLastPathComponent() { NSWorkspace.shared.open(f) } }
}

// MARK: - Image Compress
struct ImageCompressView: View {
    @EnvironmentObject var appState: AppState
    @EnvironmentObject var recentFilesManager: RecentFilesManager
    @State private var files: [FileItem] = []
    @State private var outputFolder: URL?
    @State private var outputFilename = ""
    @State private var quality: Double = 0.7
    @StateObject private var engine = ConversionEngine()
    @State private var showCompletion = false

    var body: some View {
        BaseToolView(
            title: "Compress Images", subtitle: "Reduce image file size",
            icon: "photo.badge.arrow.down", accentColor: .green, acceptedTypes: imageUTTypes, allowsMultiple: true,
            toolDestination: .imageCompress, files: $files, outputFolder: $outputFolder,
            outputFilename: $outputFilename, isRunning: engine.isRunning, progress: engine.overallProgress,
            completedCount: engine.completedCount, totalCount: engine.totalCount,
            onConvert: start, onClear: { files.removeAll(); engine.cancel() }
        ) {
            VStack(alignment: .leading, spacing: 16) {
                OptionSectionHeader(title: "Compression")
                QualitySlider(quality: $quality)
                Divider()
                TipView(text: "PNG files use lossless compression. JPEG quality directly controls file size.")
            }
        }
        .alert("Compression Complete", isPresented: $showCompletion) {
            Button("Show in Finder") { revealOutput() }; Button("OK") {}
        } message: { Text("Images compressed successfully.") }
        .onAppear { outputFolder = appState.defaultOutputFolder; quality = 0.7 }
    }

    func start() {
        var opts = TaskOptions(); opts.imageQuality = quality
        let folder = outputFolder ?? files.first?.url.deletingLastPathComponent() ?? FileManager.default.homeDirectoryForCurrentUser
        engine.run(files: files, tool: .imageCompress, options: opts, outputFolder: folder) { _ in
            recentFilesManager.add(toolName: "Compress Images", toolIcon: "photo.badge.arrow.down", filesCount: files.count, outputFolder: folder.abbreviatedPath)
            showCompletion = true
        }
    }
    func revealOutput() { if let f = outputFolder ?? files.first?.url.deletingLastPathComponent() { NSWorkspace.shared.open(f) } }
}
