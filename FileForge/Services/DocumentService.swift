import Foundation
import AppKit
import PDFKit

// MARK: - Document Service
class DocumentService {

    // MARK: Convert Document
    static func convertDocument(file: FileItem, outputURL: URL, targetFormat: SupportedDocumentFormat, progress: ((Double) -> Void)? = nil) throws {
        let sourceExt = file.fileExtension.lowercased()

        switch targetFormat {
        case .txt:
            try convertToText(file: file, sourceExt: sourceExt, outputURL: outputURL)
        case .rtf:
            try convertToRTF(file: file, sourceExt: sourceExt, outputURL: outputURL)
        case .html:
            try convertToHTML(file: file, sourceExt: sourceExt, outputURL: outputURL)
        case .pdf:
            try convertToPDF(file: file, sourceExt: sourceExt, outputURL: outputURL)
        }
        progress?(1.0)
    }

    // MARK: To Text
    private static func convertToText(file: FileItem, sourceExt: String, outputURL: URL) throws {
        let text: String

        switch sourceExt {
        case "txt":
            text = try String(contentsOf: file.url, encoding: .utf8)

        case "rtf", "rtfd":
            guard let attrStr = try? NSAttributedString(url: file.url, options: [.documentType: NSAttributedString.DocumentType.rtf], documentAttributes: nil) else {
                throw ConversionError.conversionFailed(file.filename)
            }
            text = attrStr.string

        case "html", "htm":
            guard let data = try? Data(contentsOf: file.url),
                  let attrStr = try? NSAttributedString(data: data, options: [.documentType: NSAttributedString.DocumentType.html], documentAttributes: nil) else {
                throw ConversionError.conversionFailed(file.filename)
            }
            text = attrStr.string

        case "docx", "doc":
            text = try extractTextFromDOCX(file: file)

        case "pdf":
            text = try extractTextFromPDF(file: file)

        case "md":
            text = try String(contentsOf: file.url, encoding: .utf8)

        default:
            // Try reading as plain text
            text = (try? String(contentsOf: file.url, encoding: .utf8)) ?? (try? String(contentsOf: file.url, encoding: .isoLatin1)) ?? ""
            if text.isEmpty {
                throw ConversionError.unsupportedFormat(sourceExt)
            }
        }

        try text.write(to: outputURL, atomically: true, encoding: .utf8)
    }

    // MARK: To RTF
    private static func convertToRTF(file: FileItem, sourceExt: String, outputURL: URL) throws {
        let attrStr: NSAttributedString

        switch sourceExt {
        case "txt", "md":
            let text = try String(contentsOf: file.url, encoding: .utf8)
            attrStr = NSAttributedString(string: text, attributes: [
                .font: NSFont.systemFont(ofSize: 12)
            ])

        case "rtf", "rtfd":
            guard let a = try? NSAttributedString(url: file.url, options: [.documentType: NSAttributedString.DocumentType.rtf], documentAttributes: nil) else {
                throw ConversionError.conversionFailed(file.filename)
            }
            attrStr = a

        case "html", "htm":
            guard let data = try? Data(contentsOf: file.url),
                  let a = try? NSAttributedString(data: data, options: [.documentType: NSAttributedString.DocumentType.html], documentAttributes: nil) else {
                throw ConversionError.conversionFailed(file.filename)
            }
            attrStr = a

        case "docx":
            let text = try extractTextFromDOCX(file: file)
            attrStr = NSAttributedString(string: text)

        default:
            throw ConversionError.unsupportedFormat(sourceExt)
        }

        let rtfData = try attrStr.data(from: NSRange(location: 0, length: attrStr.length),
                                        documentAttributes: [.documentType: NSAttributedString.DocumentType.rtf])
        try rtfData.write(to: outputURL)
    }

    // MARK: To HTML
    private static func convertToHTML(file: FileItem, sourceExt: String, outputURL: URL) throws {
        let htmlString: String

        switch sourceExt {
        case "txt", "md":
            let text = try String(contentsOf: file.url, encoding: .utf8)
            let escaped = text
                .replacingOccurrences(of: "&", with: "&amp;")
                .replacingOccurrences(of: "<", with: "&lt;")
                .replacingOccurrences(of: ">", with: "&gt;")
                .replacingOccurrences(of: "\n", with: "<br>\n")
            htmlString = """
            <!DOCTYPE html>
            <html><head><meta charset="UTF-8"><title>\(file.displayName)</title>
            <style>body{font-family:system-ui;line-height:1.6;max-width:800px;margin:auto;padding:2rem}</style>
            </head><body><p>\(escaped)</p></body></html>
            """

        case "rtf", "rtfd":
            guard let attrStr = try? NSAttributedString(url: file.url, options: [.documentType: NSAttributedString.DocumentType.rtf], documentAttributes: nil) else {
                throw ConversionError.conversionFailed(file.filename)
            }
            let data = try attrStr.data(from: NSRange(location: 0, length: attrStr.length),
                                         documentAttributes: [.documentType: NSAttributedString.DocumentType.html])
            htmlString = String(data: data, encoding: .utf8) ?? ""

        case "html", "htm":
            htmlString = try String(contentsOf: file.url, encoding: .utf8)

        case "docx":
            let text = try extractTextFromDOCX(file: file)
            let escaped = text
                .replacingOccurrences(of: "&", with: "&amp;")
                .replacingOccurrences(of: "<", with: "&lt;")
                .replacingOccurrences(of: ">", with: "&gt;")
                .replacingOccurrences(of: "\n", with: "<br>\n")
            htmlString = """
            <!DOCTYPE html>
            <html><head><meta charset="UTF-8"><title>\(file.displayName)</title>
            <style>body{font-family:system-ui;line-height:1.6;max-width:800px;margin:auto;padding:2rem}</style>
            </head><body><p>\(escaped)</p></body></html>
            """

        default:
            throw ConversionError.unsupportedFormat(sourceExt)
        }

        try htmlString.write(to: outputURL, atomically: true, encoding: .utf8)
    }

    // MARK: To PDF
    private static func convertToPDF(file: FileItem, sourceExt: String, outputURL: URL) throws {
        switch sourceExt {
        case "pdf":
            try FileManager.default.copyItem(at: file.url, to: outputURL)

        case "txt", "md":
            let text = try String(contentsOf: file.url, encoding: .utf8)
            try textToPDF(text: text, outputURL: outputURL, title: file.displayName)

        case "rtf", "rtfd":
            guard let attrStr = try? NSAttributedString(url: file.url, options: [.documentType: NSAttributedString.DocumentType.rtf], documentAttributes: nil) else {
                throw ConversionError.conversionFailed(file.filename)
            }
            try attributedStringToPDF(attrStr, outputURL: outputURL)

        case "html", "htm":
            guard let data = try? Data(contentsOf: file.url),
                  let attrStr = try? NSAttributedString(data: data, options: [.documentType: NSAttributedString.DocumentType.html, .characterEncoding: String.Encoding.utf8.rawValue], documentAttributes: nil) else {
                throw ConversionError.conversionFailed(file.filename)
            }
            try attributedStringToPDF(attrStr, outputURL: outputURL)

        case "docx":
            let text = try extractTextFromDOCX(file: file)
            try textToPDF(text: text, outputURL: outputURL, title: file.displayName)

        default:
            throw ConversionError.unsupportedFormat(sourceExt)
        }
    }

    // MARK: DOCX Text Extraction
    static func extractTextFromDOCX(file: FileItem) throws -> String {
        // Unzip the DOCX and extract word/document.xml
        let fm = FileManager.default
        let tempDir = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? fm.removeItem(at: tempDir) }

        try fm.createDirectory(at: tempDir, withIntermediateDirectories: true)

        // Use unzip command-line tool
        let task = Process()
        task.executableURL = URL(fileURLWithPath: "/usr/bin/unzip")
        task.arguments = ["-o", file.url.path, "word/document.xml", "-d", tempDir.path]
        task.standardOutput = FileHandle.nullDevice
        task.standardError = FileHandle.nullDevice
        try task.run()
        task.waitUntilExit()

        let xmlURL = tempDir.appendingPathComponent("word/document.xml")
        guard fm.fileExists(atPath: xmlURL.path) else {
            // If not a valid DOCX, try reading as text
            return (try? String(contentsOf: file.url, encoding: .utf8)) ?? ""
        }

        let xmlData = try Data(contentsOf: xmlURL)
        return extractTextFromWordXML(xmlData)
    }

    private static func extractTextFromWordXML(_ data: Data) -> String {
        guard let xmlString = String(data: data, encoding: .utf8) else { return "" }

        var result = ""
        var inText = false
        var i = xmlString.startIndex

        while i < xmlString.endIndex {
            if xmlString[i...].hasPrefix("<w:t") {
                // Skip to content
                if let closeAngle = xmlString[i...].firstIndex(of: ">") {
                    i = xmlString.index(after: closeAngle)
                    inText = true
                    continue
                }
            } else if xmlString[i...].hasPrefix("</w:t>") {
                inText = false
                i = xmlString.index(i, offsetBy: 6, limitedBy: xmlString.endIndex) ?? xmlString.endIndex
                continue
            } else if xmlString[i...].hasPrefix("<w:p>") || xmlString[i...].hasPrefix("<w:p ") {
                if !result.isEmpty { result += "\n" }
            } else if xmlString[i...].hasPrefix("<") {
                inText = false
                if let closeAngle = xmlString[i...].firstIndex(of: ">") {
                    i = xmlString.index(after: closeAngle)
                    continue
                }
            }

            if inText {
                result.append(xmlString[i])
            }
            i = xmlString.index(after: i)
        }
        return result
    }

    private static func extractTextFromPDF(file: FileItem) throws -> String {
        guard let doc = PDFDocument(url: file.url) else {
            throw ConversionError.unreadableFile(file.filename)
        }
        var text = ""
        for i in 0..<doc.pageCount {
            if let page = doc.page(at: i), let pageText = page.string {
                text += pageText + "\n\n"
            }
        }
        return text
    }

    // MARK: Text to PDF
    private static func textToPDF(text: String, outputURL: URL, title: String) throws {
        let pageRect = CGRect(x: 0, y: 0, width: 612, height: 792) // Letter size
        let margin: CGFloat = 72.0

        guard let context = CGContext(outputURL as CFURL, mediaBox: nil, nil) else {
            throw ConversionError.writeFailed(outputURL.path)
        }

        let paragraphStyle = NSMutableParagraphStyle()
        paragraphStyle.lineSpacing = 4

        let attrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 12),
            .paragraphStyle: paragraphStyle,
            .foregroundColor: NSColor.black
        ]

        let attrString = NSAttributedString(string: text, attributes: attrs)
        let framesetter = CTFramesetterCreateWithAttributedString(attrString)
        let textRect = CGRect(x: margin, y: margin, width: pageRect.width - 2 * margin, height: pageRect.height - 2 * margin)

        var currentRange = CFRange(location: 0, length: 0)
        var done = false

        while !done {
            context.beginPDFPage(nil)
            context.setFillColor(NSColor.white.cgColor)
            context.fill(pageRect)

            let path = CGMutablePath()
            path.addRect(textRect)
            let frame = CTFramesetterCreateFrame(framesetter, currentRange, path, nil)

            context.saveGState()
            context.translateBy(x: 0, y: pageRect.height)
            context.scaleBy(x: 1, y: -1)
            CTFrameDraw(frame, context)
            context.restoreGState()

            let frameRange = CTFrameGetVisibleStringRange(frame)
            let nextStart = frameRange.location + frameRange.length

            if nextStart >= CFAttributedStringGetLength(attrString) {
                done = true
            } else {
                currentRange = CFRange(location: nextStart, length: 0)
            }

            context.endPDFPage()
        }

        context.closePDF()
    }

    private static func attributedStringToPDF(_ attrStr: NSAttributedString, outputURL: URL) throws {
        let pageRect = CGRect(x: 0, y: 0, width: 612, height: 792)
        let margin: CGFloat = 72.0

        guard let context = CGContext(outputURL as CFURL, mediaBox: nil, nil) else {
            throw ConversionError.writeFailed(outputURL.path)
        }

        let framesetter = CTFramesetterCreateWithAttributedString(attrStr)
        let textRect = CGRect(x: margin, y: margin, width: pageRect.width - 2 * margin, height: pageRect.height - 2 * margin)

        var currentRange = CFRange(location: 0, length: 0)
        var done = false

        while !done {
            context.beginPDFPage(nil)
            context.setFillColor(NSColor.white.cgColor)
            context.fill(pageRect)

            let path = CGMutablePath()
            path.addRect(textRect)
            let frame = CTFramesetterCreateFrame(framesetter, currentRange, path, nil)

            context.saveGState()
            context.translateBy(x: 0, y: pageRect.height)
            context.scaleBy(x: 1, y: -1)
            CTFrameDraw(frame, context)
            context.restoreGState()

            let frameRange = CTFrameGetVisibleStringRange(frame)
            let nextStart = frameRange.location + frameRange.length

            if nextStart >= CFAttributedStringGetLength(attrStr) {
                done = true
            } else {
                currentRange = CFRange(location: nextStart, length: 0)
            }

            context.endPDFPage()
        }

        context.closePDF()
    }
}
