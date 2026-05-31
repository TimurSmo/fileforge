import Foundation
import PDFKit
import AppKit
import CoreGraphics

// MARK: - PDF Service
class PDFService {

    // MARK: Merge
    static func mergePDFs(files: [FileItem], outputURL: URL, progress: ((Double) -> Void)? = nil) throws {
        let merged = PDFDocument()
        var pageIndex = 0

        for (i, file) in files.enumerated() {
            guard let doc = PDFDocument(url: file.url) else {
                throw ConversionError.unreadableFile(file.filename)
            }
            for p in 0..<doc.pageCount {
                guard let page = doc.page(at: p) else { continue }
                merged.insert(page, at: merged.pageCount)
                pageIndex += 1
            }
            progress?(Double(i + 1) / Double(files.count))
        }

        guard merged.pageCount > 0 else {
            throw ConversionError.noContent
        }

        if !merged.write(to: outputURL) {
            throw ConversionError.writeFailed(outputURL.path)
        }
    }

    // MARK: Split
    static func splitPDF(file: FileItem, outputFolder: URL, pageRanges: String?, progress: ((Double) -> Void)? = nil) throws -> [URL] {
        guard let doc = PDFDocument(url: file.url) else {
            throw ConversionError.unreadableFile(file.filename)
        }
        let baseName = file.url.deletingPathExtension().lastPathComponent
        var outputURLs: [URL] = []

        let ranges: [ClosedRange<Int>]
        if let rangesStr = pageRanges, !rangesStr.trimmingCharacters(in: .whitespaces).isEmpty {
            ranges = try parsePageRanges(rangesStr, totalPages: doc.pageCount)
        } else {
            // Split each page individually
            ranges = (0..<doc.pageCount).map { $0...$0 }
        }

        for (i, range) in ranges.enumerated() {
            let newDoc = PDFDocument()
            for pageNum in range {
                guard pageNum < doc.pageCount, let page = doc.page(at: pageNum) else { continue }
                newDoc.insert(page, at: newDoc.pageCount)
            }
            let suffix = ranges.count == doc.pageCount ? "\(range.lowerBound + 1)" : "\(range.lowerBound + 1)-\(range.upperBound + 1)"
            let outURL = outputFolder.appendingPathComponent("\(baseName)_page\(suffix).pdf")
            if !newDoc.write(to: outURL) {
                throw ConversionError.writeFailed(outURL.path)
            }
            outputURLs.append(outURL)
            progress?(Double(i + 1) / Double(ranges.count))
        }
        return outputURLs
    }

    // MARK: Compress
    static func compressPDF(file: FileItem, outputURL: URL, level: PDFCompressionLevel, progress: ((Double) -> Void)? = nil) throws {
        guard let doc = PDFDocument(url: file.url) else {
            throw ConversionError.unreadableFile(file.filename)
        }

        let newDoc = PDFDocument()
        let quality = level.quality
        let total = doc.pageCount

        for i in 0..<total {
            guard let page = doc.page(at: i) else { continue }
            let compressedPage = compressPage(page, quality: quality)
            newDoc.insert(compressedPage ?? page, at: newDoc.pageCount)
            progress?(Double(i + 1) / Double(total))
        }

        if !newDoc.write(to: outputURL) {
            throw ConversionError.writeFailed(outputURL.path)
        }
    }

    private static func compressPage(_ page: PDFPage, quality: Double) -> PDFPage? {
        let bounds = page.bounds(for: .mediaBox)
        let scale: CGFloat = quality > 0.7 ? 1.0 : (quality > 0.4 ? 0.85 : 0.7)
        let newSize = CGSize(width: bounds.width * scale, height: bounds.height * scale)

        let image = NSImage(size: newSize)
        image.lockFocus()
        if let ctx = NSGraphicsContext.current?.cgContext {
            ctx.setFillColor(NSColor.white.cgColor)
            ctx.fill(CGRect(origin: .zero, size: newSize))
            ctx.scaleBy(x: scale, y: scale)
            page.draw(with: .mediaBox, to: ctx)
        }
        image.unlockFocus()

        guard let tiffData = image.tiffRepresentation,
              let bitmap = NSBitmapImageRep(data: tiffData),
              let jpegData = bitmap.representation(using: .jpeg, properties: [.compressionFactor: quality]) else {
            return nil
        }

        guard let jpegImage = NSImage(data: jpegData) else { return nil }
        return PDFPage(image: jpegImage)
    }

    // MARK: Rotate
    static func rotatePDF(file: FileItem, outputURL: URL, angle: Int, pageIndices: Set<Int>? = nil, progress: ((Double) -> Void)? = nil) throws {
        guard let doc = PDFDocument(url: file.url) else {
            throw ConversionError.unreadableFile(file.filename)
        }

        for i in 0..<doc.pageCount {
            guard let page = doc.page(at: i) else { continue }
            if pageIndices == nil || pageIndices!.contains(i) {
                page.rotation = (page.rotation + angle) % 360
            }
            progress?(Double(i + 1) / Double(doc.pageCount))
        }

        if !doc.write(to: outputURL) {
            throw ConversionError.writeFailed(outputURL.path)
        }
    }

    // MARK: Extract Pages
    static func extractPages(file: FileItem, outputURL: URL, pageRanges: String, progress: ((Double) -> Void)? = nil) throws {
        guard let doc = PDFDocument(url: file.url) else {
            throw ConversionError.unreadableFile(file.filename)
        }

        let ranges = try parsePageRanges(pageRanges, totalPages: doc.pageCount)
        let newDoc = PDFDocument()
        var added = 0

        for range in ranges {
            for pageNum in range {
                guard pageNum < doc.pageCount, let page = doc.page(at: pageNum) else { continue }
                newDoc.insert(page, at: newDoc.pageCount)
                added += 1
            }
        }

        guard added > 0 else { throw ConversionError.noContent }

        progress?(1.0)
        if !newDoc.write(to: outputURL) {
            throw ConversionError.writeFailed(outputURL.path)
        }
    }

    // MARK: Rearrange
    static func rearrangePDF(file: FileItem, outputURL: URL, newOrder: [Int], progress: ((Double) -> Void)? = nil) throws {
        guard let doc = PDFDocument(url: file.url) else {
            throw ConversionError.unreadableFile(file.filename)
        }

        let newDoc = PDFDocument()
        for (i, pageIndex) in newOrder.enumerated() {
            guard pageIndex < doc.pageCount, let page = doc.page(at: pageIndex) else { continue }
            newDoc.insert(page, at: newDoc.pageCount)
            progress?(Double(i + 1) / Double(newOrder.count))
        }

        if !newDoc.write(to: outputURL) {
            throw ConversionError.writeFailed(outputURL.path)
        }
    }

    // MARK: Watermark
    static func addWatermark(file: FileItem, outputURL: URL, text: String?, imageURL: URL?, opacity: Double, progress: ((Double) -> Void)? = nil) throws {
        guard let doc = PDFDocument(url: file.url) else {
            throw ConversionError.unreadableFile(file.filename)
        }

        for i in 0..<doc.pageCount {
            guard let page = doc.page(at: i) else { continue }
            let bounds = page.bounds(for: .mediaBox)

            if let text = text, !text.isEmpty {
                addTextWatermark(to: page, text: text, bounds: bounds, opacity: opacity)
            } else if let imageURL = imageURL, let wImage = NSImage(contentsOf: imageURL) {
                addImageWatermark(to: page, image: wImage, bounds: bounds, opacity: opacity)
            }

            progress?(Double(i + 1) / Double(doc.pageCount))
        }

        if !doc.write(to: outputURL) {
            throw ConversionError.writeFailed(outputURL.path)
        }
    }

    private static func addTextWatermark(to page: PDFPage, text: String, bounds: CGRect, opacity: Double) {
        let annotation = PDFAnnotation(bounds: bounds, forType: .freeText, withProperties: nil)
        let fontSize: CGFloat = min(bounds.width, bounds.height) * 0.12
        let attrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.boldSystemFont(ofSize: fontSize),
            .foregroundColor: NSColor.red.withAlphaComponent(opacity)
        ]
        annotation.contents = text
        annotation.font = NSFont.boldSystemFont(ofSize: fontSize)
        annotation.fontColor = NSColor.red.withAlphaComponent(opacity)
        annotation.color = NSColor.clear
        annotation.alignment = .center
        page.addAnnotation(annotation)
    }

    private static func addImageWatermark(to page: PDFPage, image: NSImage, bounds: CGRect, opacity: Double) {
        let size = CGSize(width: bounds.width * 0.4, height: bounds.width * 0.4 * (image.size.height / max(image.size.width, 1)))
        let origin = CGPoint(x: (bounds.width - size.width) / 2, y: (bounds.height - size.height) / 2)
        let annotBounds = CGRect(origin: origin, size: size)
        let annotation = PDFAnnotation(bounds: annotBounds, forType: .stamp, withProperties: nil)
        page.addAnnotation(annotation)
    }

    // MARK: Protect
    static func protectPDF(file: FileItem, outputURL: URL, password: String) throws {
        guard let doc = PDFDocument(url: file.url) else {
            throw ConversionError.unreadableFile(file.filename)
        }

        let options: [PDFDocumentWriteOption: Any] = [
            .ownerPasswordOption: password,
            .userPasswordOption: password
        ]

        if !doc.write(to: outputURL, withOptions: options) {
            throw ConversionError.writeFailed(outputURL.path)
        }
    }

    // MARK: Unlock
    static func unlockPDF(file: FileItem, outputURL: URL, password: String) throws {
        guard let doc = PDFDocument(url: file.url) else {
            throw ConversionError.unreadableFile(file.filename)
        }

        if doc.isLocked {
            guard doc.unlock(withPassword: password) else {
                throw ConversionError.wrongPassword
            }
        }

        if !doc.write(to: outputURL) {
            throw ConversionError.writeFailed(outputURL.path)
        }
    }

    // MARK: Images to PDF
    static func imagesToPDF(files: [FileItem], outputURL: URL, progress: ((Double) -> Void)? = nil) throws {
        let doc = PDFDocument()

        for (i, file) in files.enumerated() {
            guard let image = NSImage(contentsOf: file.url) else {
                throw ConversionError.unreadableFile(file.filename)
            }
            guard let page = PDFPage(image: image) else {
                throw ConversionError.conversionFailed(file.filename)
            }
            doc.insert(page, at: doc.pageCount)
            progress?(Double(i + 1) / Double(files.count))
        }

        guard doc.pageCount > 0 else { throw ConversionError.noContent }

        if !doc.write(to: outputURL) {
            throw ConversionError.writeFailed(outputURL.path)
        }
    }

    // MARK: PDF to Images
    static func pdfToImages(file: FileItem, outputFolder: URL, format: SupportedImageFormat, quality: Double, progress: ((Double) -> Void)? = nil) throws -> [URL] {
        guard let doc = PDFDocument(url: file.url) else {
            throw ConversionError.unreadableFile(file.filename)
        }
        let baseName = file.url.deletingPathExtension().lastPathComponent
        var outputURLs: [URL] = []

        for i in 0..<doc.pageCount {
            guard let page = doc.page(at: i) else { continue }
            let bounds = page.bounds(for: .mediaBox)
            let scale: CGFloat = 2.0 // 2x for quality
            let size = CGSize(width: bounds.width * scale, height: bounds.height * scale)

            let image = NSImage(size: size)
            image.lockFocus()
            if let ctx = NSGraphicsContext.current?.cgContext {
                ctx.setFillColor(NSColor.white.cgColor)
                ctx.fill(CGRect(origin: .zero, size: size))
                ctx.scaleBy(x: scale, y: scale)
                page.draw(with: .mediaBox, to: ctx)
            }
            image.unlockFocus()

            let pageNumStr = String(format: "%04d", i + 1)
            let outURL = outputFolder.appendingPathComponent("\(baseName)_page\(pageNumStr).\(format.fileExtension)")
            try saveImage(image, to: outURL, format: format, quality: quality)
            outputURLs.append(outURL)
            progress?(Double(i + 1) / Double(doc.pageCount))
        }
        return outputURLs
    }

    // MARK: Helpers
    static func parsePageRanges(_ rangeString: String, totalPages: Int) throws -> [ClosedRange<Int>] {
        var ranges: [ClosedRange<Int>] = []
        let parts = rangeString.components(separatedBy: ",")

        for part in parts {
            let trimmed = part.trimmingCharacters(in: .whitespaces)
            if trimmed.contains("-") {
                let bounds = trimmed.components(separatedBy: "-")
                guard bounds.count == 2,
                      let start = Int(bounds[0].trimmingCharacters(in: .whitespaces)),
                      let end = Int(bounds[1].trimmingCharacters(in: .whitespaces)),
                      start >= 1, end >= start, end <= totalPages else {
                    throw ConversionError.invalidPageRange(trimmed)
                }
                ranges.append((start - 1)...(end - 1))
            } else {
                guard let page = Int(trimmed), page >= 1, page <= totalPages else {
                    throw ConversionError.invalidPageRange(trimmed)
                }
                ranges.append((page - 1)...(page - 1))
            }
        }
        return ranges
    }

    private static func saveImage(_ image: NSImage, to url: URL, format: SupportedImageFormat, quality: Double) throws {
        guard let tiff = image.tiffRepresentation,
              let bitmap = NSBitmapImageRep(data: tiff) else {
            throw ConversionError.conversionFailed(url.lastPathComponent)
        }

        let props: [NSBitmapImageRep.PropertyKey: Any]
        let fileType: NSBitmapImageRep.FileType

        switch format {
        case .jpeg:
            fileType = .jpeg
            props = [.compressionFactor: quality]
        case .png:
            fileType = .png
            props = [:]
        case .tiff:
            fileType = .tiff
            props = [:]
        case .bmp:
            fileType = .bmp
            props = [:]
        case .gif:
            fileType = .gif
            props = [:]
        case .webp:
            // WebP fallback to PNG (WebP requires additional library)
            fileType = .png
            props = [:]
        }

        guard let data = bitmap.representation(using: fileType, properties: props) else {
            throw ConversionError.conversionFailed(url.lastPathComponent)
        }
        try data.write(to: url)
    }
}
