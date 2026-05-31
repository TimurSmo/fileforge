import Foundation
import AppKit
import CoreImage
import CoreGraphics
import PDFKit

// MARK: - Image Service
class ImageService {

    // MARK: Convert
    static func convertImage(file: FileItem, outputURL: URL, format: SupportedImageFormat, quality: Double) throws {
        guard let image = loadImage(from: file.url) else {
            throw ConversionError.unreadableFile(file.filename)
        }
        try saveImage(image, to: outputURL, format: format, quality: quality)
    }

    // MARK: Resize
    static func resizeImage(
        file: FileItem,
        outputURL: URL,
        targetWidth: Int?,
        targetHeight: Int?,
        maintainAspectRatio: Bool,
        format: SupportedImageFormat,
        quality: Double
    ) throws {
        guard let image = loadImage(from: file.url) else {
            throw ConversionError.unreadableFile(file.filename)
        }

        let originalSize = image.size
        let newSize: CGSize

        if let w = targetWidth, let h = targetHeight {
            if maintainAspectRatio {
                let wRatio = CGFloat(w) / originalSize.width
                let hRatio = CGFloat(h) / originalSize.height
                let ratio = min(wRatio, hRatio)
                newSize = CGSize(width: originalSize.width * ratio, height: originalSize.height * ratio)
            } else {
                newSize = CGSize(width: w, height: h)
            }
        } else if let w = targetWidth {
            let ratio = CGFloat(w) / originalSize.width
            newSize = CGSize(width: CGFloat(w), height: originalSize.height * ratio)
        } else if let h = targetHeight {
            let ratio = CGFloat(h) / originalSize.height
            newSize = CGSize(width: originalSize.width * ratio, height: CGFloat(h))
        } else {
            throw ConversionError.invalidOptions("No dimensions specified")
        }

        let resized = resizeImage(image, to: newSize)
        try saveImage(resized, to: outputURL, format: format, quality: quality)
    }

    // MARK: Compress
    static func compressImage(file: FileItem, outputURL: URL, quality: Double) throws {
        guard let image = loadImage(from: file.url) else {
            throw ConversionError.unreadableFile(file.filename)
        }

        // Determine output format based on input
        let ext = file.fileExtension
        let format: SupportedImageFormat
        switch ext {
        case "png": format = .png
        case "tiff", "tif": format = .tiff
        case "webp": format = .webp
        case "bmp": format = .bmp
        case "gif": format = .gif
        default: format = .jpeg
        }

        try saveImage(image, to: outputURL, format: format, quality: quality)
    }

    // MARK: Merge to PDF
    static func mergeImagesToPDF(files: [FileItem], outputURL: URL, progress: ((Double) -> Void)? = nil) throws {
        try PDFService.imagesToPDF(files: files, outputURL: outputURL, progress: progress)
    }

    // MARK: Internal Helpers
    static func loadImage(from url: URL) -> NSImage? {
        // Try NSImage directly first
        if let image = NSImage(contentsOf: url) {
            return image
        }

        // Try CIImage for HEIC and other formats
        if let ciImage = CIImage(contentsOf: url) {
            let rep = NSCIImageRep(ciImage: ciImage)
            let image = NSImage(size: rep.size)
            image.addRepresentation(rep)
            return image
        }

        return nil
    }

    static func resizeImage(_ image: NSImage, to newSize: CGSize) -> NSImage {
        let newImage = NSImage(size: newSize)
        newImage.lockFocus()
        NSGraphicsContext.current?.imageInterpolation = .high
        image.draw(in: CGRect(origin: .zero, size: newSize),
                   from: CGRect(origin: .zero, size: image.size),
                   operation: .copy,
                   fraction: 1.0)
        newImage.unlockFocus()
        return newImage
    }

    static func saveImage(_ image: NSImage, to url: URL, format: SupportedImageFormat, quality: Double) throws {
        guard let tiff = image.tiffRepresentation,
              let bitmap = NSBitmapImageRep(data: tiff) else {
            throw ConversionError.conversionFailed(url.lastPathComponent)
        }

        let props: [NSBitmapImageRep.PropertyKey: Any]
        let fileType: NSBitmapImageRep.FileType

        switch format {
        case .jpeg:
            fileType = .jpeg
            props = [.compressionFactor: max(0.01, min(1.0, quality))]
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
            // macOS doesn't natively write WebP; save as PNG and rename
            fileType = .png
            props = [:]
        }

        guard let data = bitmap.representation(using: fileType, properties: props) else {
            throw ConversionError.conversionFailed(url.lastPathComponent)
        }
        try data.write(to: url)
    }

    static func imageDimensions(at url: URL) -> CGSize? {
        guard let image = NSImage(contentsOf: url) else { return nil }
        return image.size
    }
}
