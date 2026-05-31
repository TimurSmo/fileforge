import Foundation
import AppKit

// MARK: - Conversion Errors
enum ConversionError: LocalizedError {
    case unreadableFile(String)
    case unsupportedFormat(String)
    case conversionFailed(String)
    case writeFailed(String)
    case invalidPageRange(String)
    case noContent
    case wrongPassword
    case invalidOptions(String)
    case fileTooLarge(String)

    var errorDescription: String? {
        switch self {
        case .unreadableFile(let name): return "Cannot read file: \(name)"
        case .unsupportedFormat(let ext): return "Format not supported: .\(ext)"
        case .conversionFailed(let name): return "Conversion failed for: \(name)"
        case .writeFailed(let path): return "Cannot write output to: \(path)"
        case .invalidPageRange(let range): return "Invalid page range: \(range)"
        case .noContent: return "No content to process"
        case .wrongPassword: return "Incorrect password"
        case .invalidOptions(let msg): return "Invalid options: \(msg)"
        case .fileTooLarge(let name): return "File too large to process safely: \(name)"
        }
    }
}

// MARK: - Conversion Engine
class ConversionEngine: ObservableObject {
    @Published var isRunning = false
    @Published var overallProgress: Double = 0
    @Published var currentFileName: String = ""
    @Published var completedCount: Int = 0
    @Published var totalCount: Int = 0
    @Published var hasErrors: Bool = false

    private var task: Task<Void, Never>?

    func cancel() {
        task?.cancel()
        isRunning = false
    }

    // MARK: Run conversion for a set of files
    func run(
        files: [FileItem],
        tool: NavigationDestination,
        options: TaskOptions,
        outputFolder: URL,
        onComplete: ((Bool) -> Void)? = nil
    ) {
        guard !isRunning else { return }

        isRunning = true
        overallProgress = 0
        completedCount = 0
        totalCount = files.count
        hasErrors = false

        task = Task { @MainActor in
            var allSucceeded = true

            do {
                try FileManager.default.createDirectory(at: outputFolder, withIntermediateDirectories: true)
            } catch {
                for file in files {
                    file.status = .failed("Cannot create output folder")
                    file.progress = 1.0
                }
                isRunning = false
                onComplete?(false)
                return
            }

            // Special multi-file operations
            if tool == .pdfMerge || tool == .imagesToPDF || tool == .imageMerge {
                await handleMultiFileMerge(files: files, tool: tool, options: options, outputFolder: outputFolder)
                isRunning = false
                onComplete?(true)
                return
            }

            // Per-file processing
            for file in files {
                if Task.isCancelled { break }

                currentFileName = file.filename
                await MainActor.run { file.status = .processing }

                do {
                    let outputURL = buildOutputURL(for: file, tool: tool, options: options, outputFolder: outputFolder)

                    try await processFile(
                        file: file,
                        tool: tool,
                        options: options,
                        outputURL: outputURL,
                        progress: { p in
                            Task { @MainActor in file.progress = p }
                        }
                    )

                    await MainActor.run {
                        file.status = .completed
                        file.progress = 1.0
                        file.outputURL = outputURL
                        completedCount += 1
                    }
                } catch {
                    let errMsg = (error as? ConversionError)?.errorDescription ?? error.localizedDescription
                    await MainActor.run {
                        file.status = .failed(errMsg)
                        file.progress = 1.0
                        hasErrors = true
                        allSucceeded = false
                        completedCount += 1
                    }
                }

                await MainActor.run {
                    overallProgress = Double(completedCount) / Double(totalCount)
                }
            }

            await MainActor.run {
                isRunning = false
                overallProgress = 1.0
            }
            onComplete?(allSucceeded)
        }
    }

    // MARK: Build output URL
    private func buildOutputURL(for file: FileItem, tool: NavigationDestination, options: TaskOptions, outputFolder: URL) -> URL {
        let baseName = file.url.deletingPathExtension().lastPathComponent
        let ext: String

        switch tool {
        case .imageConvert: ext = options.targetImageFormat.fileExtension
        case .imageResize: ext = options.targetImageFormat.fileExtension
        case .imageCompress: ext = file.fileExtension
        case .pdfCompress, .pdfRotate, .pdfExtract, .pdfWatermark, .pdfProtect, .pdfUnlock, .pdfRearrange:
            ext = "pdf"
        case .documentConvert: ext = options.targetDocumentFormat.fileExtension
        case .pdfToImages: ext = options.pdfOutputFormat.fileExtension
        default: ext = "pdf"
        }

        let candidate = outputFolder.appendingPathComponent("\(baseName).\(ext)")
        return uniqueURL(candidate)
    }

    // MARK: Per-file processing
    private func processFile(
        file: FileItem,
        tool: NavigationDestination,
        options: TaskOptions,
        outputURL: URL,
        progress: @escaping (Double) -> Void
    ) async throws {
        try await withCheckedThrowingContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                do {
                    switch tool {
                    case .imageConvert:
                        try ImageService.convertImage(file: file, outputURL: outputURL, format: options.targetImageFormat, quality: options.imageQuality)

                    case .imageResize:
                        // If imageMaxDimension is set, it carries the percentage value
                        var w = options.imageWidth
                        var h = options.imageHeight
                        if w == nil && h == nil, let pct = options.imageMaxDimension,
                           let srcImage = ImageService.loadImage(from: file.url) {
                            let scale = Double(pct) / 100.0
                            w = Int(srcImage.size.width * scale)
                            h = Int(srcImage.size.height * scale)
                        }
                        try ImageService.resizeImage(
                            file: file,
                            outputURL: outputURL,
                            targetWidth: w,
                            targetHeight: h,
                            maintainAspectRatio: options.maintainAspectRatio,
                            format: options.targetImageFormat,
                            quality: options.imageQuality
                        )

                    case .imageCompress:
                        try ImageService.compressImage(file: file, outputURL: outputURL, quality: options.imageQuality)

                    case .pdfCompress:
                        try PDFService.compressPDF(file: file, outputURL: outputURL, level: options.pdfCompression, progress: progress)

                    case .pdfRotate:
                        try PDFService.rotatePDF(file: file, outputURL: outputURL, angle: options.pdfRotationAngle, progress: progress)

                    case .pdfExtract:
                        try PDFService.extractPages(file: file, outputURL: outputURL, pageRanges: options.pdfPageRanges, progress: progress)

                    case .pdfSplit:
                        let urls = try PDFService.splitPDF(file: file, outputFolder: outputURL.deletingLastPathComponent(), pageRanges: options.pdfPageRanges.isEmpty ? nil : options.pdfPageRanges, progress: progress)
                        DispatchQueue.main.async { file.outputURL = urls.first }

                    case .pdfWatermark:
                        try PDFService.addWatermark(file: file, outputURL: outputURL, text: options.pdfWatermarkText.isEmpty ? nil : options.pdfWatermarkText, imageURL: options.pdfWatermarkImageURL, opacity: options.pdfWatermarkOpacity, progress: progress)

                    case .pdfProtect:
                        guard !options.pdfPassword.isEmpty else {
                            throw ConversionError.invalidOptions("Password cannot be empty")
                        }
                        try PDFService.protectPDF(file: file, outputURL: outputURL, password: options.pdfPassword)

                    case .pdfUnlock:
                        try PDFService.unlockPDF(file: file, outputURL: outputURL, password: options.pdfPassword)

                    case .pdfToImages:
                        let urls = try PDFService.pdfToImages(file: file, outputFolder: outputURL.deletingLastPathComponent(), format: options.pdfOutputFormat, quality: options.imageQuality, progress: progress)
                        DispatchQueue.main.async { file.outputURL = urls.first }

                    case .documentConvert:
                        try DocumentService.convertDocument(file: file, outputURL: outputURL, targetFormat: options.targetDocumentFormat, progress: progress)

                    default:
                        throw ConversionError.unsupportedFormat("Unknown tool")
                    }
                    progress(1.0)
                    continuation.resume()
                } catch {
                    continuation.resume(throwing: error)
                }
            }
        }
    }

    // MARK: Multi-file merge
    private func handleMultiFileMerge(files: [FileItem], tool: NavigationDestination, options: TaskOptions, outputFolder: URL) async {
        let outputName = options.outputFilename.isEmpty ? "merged" : options.outputFilename
        let outputURL: URL

        switch tool {
        case .pdfMerge:
            outputURL = uniqueURL(outputFolder.appendingPathComponent("\(outputName).pdf"))
        case .imagesToPDF, .imageMerge:
            outputURL = uniqueURL(outputFolder.appendingPathComponent("\(outputName).pdf"))
        default:
            outputURL = outputFolder.appendingPathComponent("\(outputName).pdf")
        }

        for file in files {
            await MainActor.run { file.status = .processing }
        }

        await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                do {
                    switch tool {
                    case .pdfMerge:
                        try PDFService.mergePDFs(files: files, outputURL: outputURL) { p in
                            Task { @MainActor in self.overallProgress = p }
                        }
                    case .imagesToPDF, .imageMerge:
                        try PDFService.imagesToPDF(files: files, outputURL: outputURL) { p in
                            Task { @MainActor in self.overallProgress = p }
                        }
                    default: break
                    }

                    Task { @MainActor in
                        for file in files {
                            file.status = .completed
                            file.progress = 1.0
                            file.outputURL = outputURL
                        }
                        self.completedCount = files.count
                        self.overallProgress = 1.0
                    }
                } catch {
                    let msg = (error as? ConversionError)?.errorDescription ?? error.localizedDescription
                    Task { @MainActor in
                        for file in files {
                            file.status = .failed(msg)
                            file.progress = 1.0
                        }
                        self.hasErrors = true
                    }
                }
                continuation.resume()
            }
        }
    }

    // MARK: Utility
    private func uniqueURL(_ url: URL) -> URL {
        var candidate = url
        var counter = 1
        while FileManager.default.fileExists(atPath: candidate.path) {
            let base = url.deletingPathExtension().lastPathComponent
            let ext = url.pathExtension
            candidate = url.deletingLastPathComponent()
                .appendingPathComponent("\(base)_\(counter)")
                .appendingPathExtension(ext)
            counter += 1
        }
        return candidate
    }
}

// MARK: - Global Utility
func uniqueURL(_ url: URL) -> URL {
    var candidate = url
    var counter = 1
    while FileManager.default.fileExists(atPath: candidate.path) {
        let base = url.deletingPathExtension().lastPathComponent
        let ext = url.pathExtension
        candidate = url.deletingLastPathComponent()
            .appendingPathComponent("\(base)_\(counter)")
            .appendingPathExtension(ext)
        counter += 1
    }
    return candidate
}
