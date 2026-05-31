import SwiftUI
import Combine

// MARK: - Navigation Destination
enum NavigationDestination: String, CaseIterable, Identifiable {
    case dashboard = "Dashboard"
    case pdfMerge = "Merge PDF"
    case pdfSplit = "Split PDF"
    case pdfCompress = "Compress PDF"
    case pdfRotate = "Rotate PDF"
    case pdfRearrange = "Rearrange PDF"
    case pdfExtract = "Extract Pages"
    case pdfWatermark = "Watermark PDF"
    case pdfProtect = "Protect PDF"
    case pdfUnlock = "Unlock PDF"
    case imagesToPDF = "Images to PDF"
    case pdfToImages = "PDF to Images"
    case imageConvert = "Convert Images"
    case imageResize = "Resize Images"
    case imageCompress = "Compress Images"
    case imageMerge = "Merge to PDF"
    case documentConvert = "Convert Documents"
    case settings = "Settings"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .dashboard: return "square.grid.2x2"
        case .pdfMerge: return "arrow.triangle.merge"
        case .pdfSplit: return "arrow.triangle.branch"
        case .pdfCompress: return "archivebox"
        case .pdfRotate: return "rotate.right"
        case .pdfRearrange: return "rectangle.on.rectangle"
        case .pdfExtract: return "doc.on.doc"
        case .pdfWatermark: return "drop.halffull"
        case .pdfProtect: return "lock.doc"
        case .pdfUnlock: return "lock.open.doc"
        case .imagesToPDF: return "photo.on.rectangle"
        case .pdfToImages: return "rectangle.on.rectangle.slash"
        case .imageConvert: return "arrow.2.squarepath"
        case .imageResize: return "aspectratio"
        case .imageCompress: return "photo.badge.arrow.down"
        case .imageMerge: return "photo.stack"
        case .documentConvert: return "doc.badge.arrow.up"
        case .settings: return "gearshape"
        }
    }

    var category: ToolCategory {
        switch self {
        case .dashboard: return .none
        case .pdfMerge, .pdfSplit, .pdfCompress, .pdfRotate, .pdfRearrange,
             .pdfExtract, .pdfWatermark, .pdfProtect, .pdfUnlock,
             .imagesToPDF, .pdfToImages: return .pdf
        case .imageConvert, .imageResize, .imageCompress, .imageMerge: return .images
        case .documentConvert: return .documents
        case .settings: return .none
        }
    }

    var description: String {
        switch self {
        case .dashboard: return "Home"
        case .pdfMerge: return "Combine multiple PDFs into one"
        case .pdfSplit: return "Split PDF into separate files"
        case .pdfCompress: return "Reduce PDF file size"
        case .pdfRotate: return "Rotate pages in a PDF"
        case .pdfRearrange: return "Drag to reorder PDF pages"
        case .pdfExtract: return "Pull out specific pages"
        case .pdfWatermark: return "Add text or image watermark"
        case .pdfProtect: return "Password protect a PDF"
        case .pdfUnlock: return "Remove PDF password"
        case .imagesToPDF: return "Pack images into a PDF"
        case .pdfToImages: return "Export PDF pages as images"
        case .imageConvert: return "JPG, PNG, WEBP, TIFF, HEIC"
        case .imageResize: return "Scale images to any size"
        case .imageCompress: return "Reduce image file size"
        case .imageMerge: return "Combine images into PDF"
        case .documentConvert: return "DOCX, TXT, RTF, HTML"
        case .settings: return "Preferences"
        }
    }
}

enum ToolCategory {
    case pdf, images, documents, none
}

// MARK: - App State
class AppState: ObservableObject {
    @Published var currentDestination: NavigationDestination = .dashboard
    @Published var sidebarVisible: Bool = true
    @Published var defaultOutputFolder: URL?
    @Published var theme: AppTheme = .system
    @Published var defaultImageQuality: Double = 0.85
    @Published var defaultPDFCompression: PDFCompressionLevel = .medium
    @Published var openOutputFolderAfterConversion: Bool = true
    @Published var showNotificationOnComplete: Bool = true

    init() {
        loadSettings()
    }

    func navigate(to destination: NavigationDestination) {
        withAnimation(.easeInOut(duration: 0.2)) {
            currentDestination = destination
        }
    }

    private func loadSettings() {
        let defaults = UserDefaults.standard
        if let path = defaults.string(forKey: "defaultOutputFolder") {
            defaultOutputFolder = URL(fileURLWithPath: path)
        }
        if let themeRaw = defaults.string(forKey: "theme"),
           let t = AppTheme(rawValue: themeRaw) {
            theme = t
        }
        defaultImageQuality = defaults.double(forKey: "imageQuality").clamped(to: 0.1...1.0, default: 0.85)
        if let compRaw = defaults.string(forKey: "pdfCompression"),
           let c = PDFCompressionLevel(rawValue: compRaw) {
            defaultPDFCompression = c
        }
        openOutputFolderAfterConversion = defaults.bool(forKey: "openOutputFolder", default: true)
        showNotificationOnComplete = defaults.bool(forKey: "showNotification", default: true)
    }

    func saveSettings() {
        let defaults = UserDefaults.standard
        defaults.set(defaultOutputFolder?.path, forKey: "defaultOutputFolder")
        defaults.set(theme.rawValue, forKey: "theme")
        defaults.set(defaultImageQuality, forKey: "imageQuality")
        defaults.set(defaultPDFCompression.rawValue, forKey: "pdfCompression")
        defaults.set(openOutputFolderAfterConversion, forKey: "openOutputFolder")
        defaults.set(showNotificationOnComplete, forKey: "showNotification")
    }
}

enum AppTheme: String, CaseIterable {
    case light = "Light"
    case dark = "Dark"
    case system = "System"
}

enum PDFCompressionLevel: String, CaseIterable {
    case low = "Low"
    case medium = "Medium"
    case high = "High"
    case maximum = "Maximum"

    var displayName: String { rawValue }
    var quality: Double {
        switch self {
        case .low: return 0.9
        case .medium: return 0.7
        case .high: return 0.5
        case .maximum: return 0.3
        }
    }
}

// MARK: - Commands
struct FileForgeCommands: Commands {
    let appState: AppState

    var body: some Commands {
        CommandGroup(replacing: .newItem) {}

        CommandMenu("Tools") {
            Button("Merge PDF") { appState.navigate(to: .pdfMerge) }
                .keyboardShortcut("m", modifiers: [.command, .shift])
            Button("Split PDF") { appState.navigate(to: .pdfSplit) }
                .keyboardShortcut("s", modifiers: [.command, .shift])
            Divider()
            Button("Convert Images") { appState.navigate(to: .imageConvert) }
                .keyboardShortcut("i", modifiers: [.command, .shift])
            Button("Convert Documents") { appState.navigate(to: .documentConvert) }
                .keyboardShortcut("d", modifiers: [.command, .shift])
        }
    }
}

// MARK: - Extensions
extension Double {
    func clamped(to range: ClosedRange<Double>, default defaultValue: Double) -> Double {
        if self == 0 { return defaultValue }
        return Swift.max(range.lowerBound, Swift.min(range.upperBound, self))
    }
}

extension UserDefaults {
    func bool(forKey key: String, default defaultValue: Bool) -> Bool {
        if object(forKey: key) == nil { return defaultValue }
        return bool(forKey: key)
    }
}
