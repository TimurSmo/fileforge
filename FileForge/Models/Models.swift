import Foundation
import UniformTypeIdentifiers
import AppKit

// MARK: - File Item Model
class FileItem: ObservableObject, Identifiable, Equatable {
    let id = UUID()
    let url: URL
    let originalURL: URL

    @Published var status: FileStatus = .pending
    @Published var progress: Double = 0
    @Published var errorMessage: String?
    @Published var outputURL: URL?

    var filename: String { url.lastPathComponent }
    var fileExtension: String { url.pathExtension.lowercased() }
    var displayName: String { url.deletingPathExtension().lastPathComponent }

    var fileSize: Int64 {
        (try? FileManager.default.attributesOfItem(atPath: url.path)[.size] as? Int64) ?? 0
    }

    var formattedSize: String {
        ByteCountFormatter.string(fromByteCount: fileSize, countStyle: .file)
    }

    var icon: NSImage {
        NSWorkspace.shared.icon(forFile: url.path)
    }

    var isImage: Bool {
        let imageExts = ["jpg", "jpeg", "png", "gif", "tiff", "tif", "bmp", "webp", "heic", "heif", "svg"]
        return imageExts.contains(fileExtension)
    }

    var isPDF: Bool { fileExtension == "pdf" }

    var isDocument: Bool {
        let docExts = ["docx", "doc", "txt", "rtf", "html", "htm", "odt", "pages", "md"]
        return docExts.contains(fileExtension)
    }

    init(url: URL) {
        self.url = url
        self.originalURL = url
    }

    static func == (lhs: FileItem, rhs: FileItem) -> Bool {
        lhs.id == rhs.id
    }
}

// MARK: - File Status
enum FileStatus: Equatable {
    case pending
    case processing
    case completed
    case failed(String)
    case skipped(String)

    var label: String {
        switch self {
        case .pending: return "Pending"
        case .processing: return "Processing…"
        case .completed: return "Done"
        case .failed(let msg): return "Failed: \(msg)"
        case .skipped(let msg): return "Skipped: \(msg)"
        }
    }

    var color: String {
        switch self {
        case .pending: return "secondary"
        case .processing: return "blue"
        case .completed: return "green"
        case .failed: return "red"
        case .skipped: return "orange"
        }
    }

    var isTerminal: Bool {
        switch self {
        case .completed, .failed, .skipped: return true
        default: return false
        }
    }

    static func == (lhs: FileStatus, rhs: FileStatus) -> Bool {
        switch (lhs, rhs) {
        case (.pending, .pending): return true
        case (.processing, .processing): return true
        case (.completed, .completed): return true
        case (.failed(let a), .failed(let b)): return a == b
        case (.skipped(let a), .skipped(let b)): return a == b
        default: return false
        }
    }
}

// MARK: - Conversion Task
struct ConversionTask: Identifiable {
    let id = UUID()
    let toolType: NavigationDestination
    var files: [FileItem]
    var outputFolder: URL
    var options: TaskOptions
    var startedAt: Date = Date()
    var completedAt: Date?

    var totalFiles: Int { files.count }
    var completedFiles: Int { files.filter { $0.status == .completed }.count }
    var failedFiles: Int { files.filter {
        if case .failed = $0.status { return true }
        return false
    }.count }
    var overallProgress: Double {
        guard totalFiles > 0 else { return 0 }
        return Double(completedFiles) / Double(totalFiles)
    }
}

// MARK: - Task Options
struct TaskOptions {
    // Image options
    var targetImageFormat: SupportedImageFormat = .jpeg
    var imageQuality: Double = 0.85
    var imageMaxDimension: Int? = nil
    var imageWidth: Int? = nil
    var imageHeight: Int? = nil
    var maintainAspectRatio: Bool = true

    // PDF options
    var pdfCompression: PDFCompressionLevel = .medium
    var pdfPageRanges: String = ""
    var pdfWatermarkText: String = ""
    var pdfWatermarkImageURL: URL? = nil
    var pdfWatermarkOpacity: Double = 0.3
    var pdfPassword: String = ""
    var pdfRotationAngle: Int = 90
    var pdfOutputFormat: SupportedImageFormat = .jpeg // for PDF to image

    // Document options
    var targetDocumentFormat: SupportedDocumentFormat = .txt
    var documentPreservesFormatting: Bool = true

    // Merge options
    var outputFilename: String = "output"
}

// MARK: - Supported Formats
enum SupportedImageFormat: String, CaseIterable, Identifiable {
    case jpeg = "JPEG"
    case png = "PNG"
    case tiff = "TIFF"
    case webp = "WebP"
    case bmp = "BMP"
    case gif = "GIF"

    var id: String { rawValue }
    var fileExtension: String {
        switch self {
        case .jpeg: return "jpg"
        case .png: return "png"
        case .tiff: return "tiff"
        case .webp: return "webp"
        case .bmp: return "bmp"
        case .gif: return "gif"
        }
    }

    var uti: UTType? {
        switch self {
        case .jpeg: return .jpeg
        case .png: return .png
        case .tiff: return .tiff
        case .webp: return UTType("public.webp")
        case .bmp: return .bmp
        case .gif: return .gif
        }
    }

    static var allInputExtensions: [String] {
        ["jpg", "jpeg", "png", "tiff", "tif", "webp", "bmp", "gif", "heic", "heif"]
    }
}

enum SupportedDocumentFormat: String, CaseIterable, Identifiable {
    case txt = "Plain Text"
    case rtf = "Rich Text"
    case html = "HTML"
    case pdf = "PDF"

    var id: String { rawValue }
    var fileExtension: String {
        switch self {
        case .txt: return "txt"
        case .rtf: return "rtf"
        case .html: return "html"
        case .pdf: return "pdf"
        }
    }
}

// MARK: - Recent File
struct RecentAction: Identifiable, Codable {
    let id: UUID
    let toolName: String
    let toolIcon: String
    let filesCount: Int
    let timestamp: Date
    let outputFolder: String

    init(toolName: String, toolIcon: String, filesCount: Int, outputFolder: String) {
        self.id = UUID()
        self.toolName = toolName
        self.toolIcon = toolIcon
        self.filesCount = filesCount
        self.timestamp = Date()
        self.outputFolder = outputFolder
    }

    var formattedDate: String {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .abbreviated
        return formatter.localizedString(for: timestamp, relativeTo: Date())
    }
}
