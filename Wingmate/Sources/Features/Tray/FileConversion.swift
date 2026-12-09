import AppKit
@preconcurrency import AVFoundation
import ImageIO
import PDFKit
import UniformTypeIdentifiers

/// Changing a file's extension and converting it to another format (spec FT-24…FT-26).
enum FileConversion {
    enum Target: String, CaseIterable, Sendable {
        case png, jpeg, heic, tiff
        case mp4, mov, audioOnly
        case m4a, wav
        case pdf, docx, rtf, txt
        case pages

        var title: String {
            switch self {
            case .png: "PNG"
            case .jpeg: "JPEG"
            case .heic: "HEIC"
            case .tiff: "TIFF"
            case .mp4: "MP4"
            case .mov: "MOV"
            case .audioOnly: "Audio Only (M4A)"
            case .m4a: "M4A"
            case .wav: "WAV"
            case .pdf: "PDF"
            case .docx: "Word (DOCX)"
            case .rtf: "RTF"
            case .txt: "Plain Text"
            case .pages: "PNG (each page)"
            }
        }

        var fileExtension: String {
            switch self {
            case .jpeg: "jpg"
            case .audioOnly: "m4a"
            case .pages: "png"
            default: rawValue
            }
        }
    }

    enum Kind: Equatable {
        case image, video, audio, document, pdf
    }

    enum Failure: LocalizedError {
        case unreadable, unwritable

        var errorDescription: String? {
            switch self {
            case .unreadable: "The file could not be read"
            case .unwritable: "The new file could not be written"
            }
        }
    }

    static func kind(of url: URL) -> Kind? {
        switch url.pathExtension.lowercased() {
        case "png", "jpg", "jpeg", "heic", "heif", "tif", "tiff", "gif", "bmp", "webp": .image
        case "mov", "mp4", "m4v": .video
        case "m4a", "mp3", "wav", "aif", "aiff", "caf": .audio
        case "rtf", "docx", "doc", "odt", "html", "htm", "txt": .document
        case "pdf": .pdf
        default: nil
        }
    }

    /// The formats a file can become, without its own (spec FT-25).
    static func targets(for url: URL) -> [Target] {
        let own = url.pathExtension.lowercased()
        let all: [Target] = switch kind(of: url) {
        case .image: [.png, .jpeg, .heic, .tiff]
        case .video: [.mp4, .mov, .audioOnly]
        case .audio: [.m4a, .wav]
        case .document: [.pdf, .docx, .rtf, .txt]
        case .pdf: [.pages]
        case nil: []
        }
        let same: Set<String> = own == "jpeg" ? ["jpg"] : own == "tif" ? ["tiff"] : [own]
        return all.filter { !same.contains($0.fileExtension) || $0 == .audioOnly && kind(of: url) == .video }
    }

    /// Whether a new extension makes it another kind of file, so the change is asked first (spec FT-24).
    static func changesType(from old: String, to new: String) -> Bool {
        guard old.lowercased() != new.lowercased() else { return false }
        let oldType = UTType(filenameExtension: old.lowercased())
        let newType = UTType(filenameExtension: new.lowercased())
        guard let oldType, let newType, !oldType.isDynamic, !newType.isDynamic else { return true }
        return oldType != newType
    }

    /// Converts `url` into `folder`; returns the new files (several for a PDF's pages).
    @MainActor
    static func convert(_ url: URL, to target: Target, into folder: URL) async throws -> [URL] {
        let base = url.deletingPathExtension().lastPathComponent
        let output = TrayStore.freeName(for: base + "." + target.fileExtension, in: folder)
        switch target {
        case .png, .jpeg, .heic, .tiff:
            try await Task.detached { try convertImage(url, to: target, at: output) }.value
        case .mp4, .mov, .audioOnly, .m4a:
            try await export(url, to: target, at: output)
        case .wav:
            try await Task.detached { try writeWAV(url, at: output) }.value
        case .pdf, .docx, .rtf, .txt:
            try convertDocument(url, to: target, at: output)
        case .pages:
            return try await Task.detached { try renderPages(url, base: base, into: folder) }.value
        }
        return [output]
    }

    // MARK: - Images

    private static func convertImage(_ url: URL, to target: Target, at output: URL) throws {
        let type: UTType = switch target {
        case .jpeg: .jpeg
        case .heic: .heic
        case .tiff: .tiff
        default: .png
        }
        // An animated GIF gives its first frame.
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil), CGImageSourceGetCount(source) > 0
        else { throw Failure.unreadable }
        guard let destination = CGImageDestinationCreateWithURL(output as CFURL, type.identifier as CFString, 1, nil)
        else { throw Failure.unwritable }
        var properties = (CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any]) ?? [:]
        properties[kCGImageDestinationLossyCompressionQuality] = 0.85
        CGImageDestinationAddImageFromSource(destination, source, 0, properties as CFDictionary)
        guard CGImageDestinationFinalize(destination) else {
            try? FileManager.default.removeItem(at: output)
            throw Failure.unwritable
        }
    }

    // MARK: - Video and audio

    private static func export(_ url: URL, to target: Target, at output: URL) async throws {
        let asset = AVURLAsset(url: url)
        let audio = target == .audioOnly || target == .m4a
        let compatible = await AVAssetExportSession.compatibility(ofExportPreset: AVAssetExportPresetPassthrough, with: asset,
                                                                  outputFileType: target == .mp4 ? .mp4 : .mov)
        let preset = audio ? AVAssetExportPresetAppleM4A : compatible ? AVAssetExportPresetPassthrough
            : AVAssetExportPresetHighestQuality
        guard let session = AVAssetExportSession(asset: asset, presetName: preset) else { throw Failure.unreadable }
        session.outputURL = output
        session.outputFileType = audio ? .m4a : target == .mp4 ? .mp4 : .mov
        let box = ExportBox(session)
        await withTaskCancellationHandler {
            await withCheckedContinuation { (done: CheckedContinuation<Void, Never>) in
                box.session.exportAsynchronously { done.resume() }
            }
        } onCancel: {
            box.session.cancelExport()
        }
        guard box.session.status == .completed else {
            // A cancelled or failed export leaves no half file (spec FT-26).
            try? FileManager.default.removeItem(at: output)
            if Task.isCancelled { throw CancellationError() }
            throw Failure.unwritable
        }
    }

    private final class ExportBox: @unchecked Sendable {
        let session: AVAssetExportSession
        init(_ session: AVAssetExportSession) { self.session = session }
    }

    private static func writeWAV(_ url: URL, at output: URL) throws {
        guard let input = try? AVAudioFile(forReading: url) else { throw Failure.unreadable }
        let format = input.processingFormat
        let settings: [String: Any] = [
            AVFormatIDKey: kAudioFormatLinearPCM, AVSampleRateKey: format.sampleRate,
            AVNumberOfChannelsKey: format.channelCount, AVLinearPCMBitDepthKey: 16,
            AVLinearPCMIsFloatKey: false, AVLinearPCMIsBigEndianKey: false
        ]
        do {
            let file = try AVAudioFile(forWriting: output, settings: settings, commonFormat: format.commonFormat,
                                       interleaved: format.isInterleaved)
            guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 65_536) else { throw Failure.unwritable }
            while input.framePosition < input.length {
                try input.read(into: buffer)
                guard buffer.frameLength > 0 else { break }
                try file.write(from: buffer)
            }
        } catch {
            try? FileManager.default.removeItem(at: output)
            throw Failure.unwritable
        }
    }

    // MARK: - Documents

    @MainActor
    private static func convertDocument(_ url: URL, to target: Target, at output: URL) throws {
        guard let text = try? NSAttributedString(url: url, options: [:], documentAttributes: nil) else {
            throw Failure.unreadable
        }
        let data: Data?
        switch target {
        case .docx:
            data = try? text.data(from: NSRange(location: 0, length: text.length),
                                  documentAttributes: [.documentType: NSAttributedString.DocumentType.officeOpenXML])
        case .rtf:
            data = try? text.data(from: NSRange(location: 0, length: text.length),
                                  documentAttributes: [.documentType: NSAttributedString.DocumentType.rtf])
        case .txt:
            data = text.string.data(using: .utf8)
        default:
            data = pdfData(of: text)
        }
        guard let data, (try? data.write(to: output)) != nil else { throw Failure.unwritable }
    }

    /// The text on A4 pages.
    @MainActor
    private static func pdfData(of text: NSAttributedString) -> Data? {
        let info = NSPrintInfo()
        info.paperSize = NSSize(width: 595, height: 842)
        info.topMargin = 56
        info.bottomMargin = 56
        info.leftMargin = 56
        info.rightMargin = 56
        info.horizontalPagination = .fit
        info.verticalPagination = .automatic
        let view = NSTextView(frame: NSRect(x: 0, y: 0, width: 595 - 112, height: 842 - 112))
        view.textStorage?.setAttributedString(text)
        view.sizeToFit()
        let data = NSMutableData()
        let operation = NSPrintOperation.pdfOperation(with: view, inside: view.bounds, to: data, printInfo: info)
        operation.showsPrintPanel = false
        operation.showsProgressPanel = false
        return operation.run() ? data as Data : nil
    }

    private static func renderPages(_ url: URL, base: String, into folder: URL) throws -> [URL] {
        guard let document = PDFDocument(url: url), document.pageCount > 0 else { throw Failure.unreadable }
        var written: [URL] = []
        for index in 0..<min(document.pageCount, 200) {
            guard let page = document.page(at: index) else { continue }
            let bounds = page.bounds(for: .mediaBox)
            let image = page.thumbnail(of: NSSize(width: bounds.width * 2, height: bounds.height * 2), for: .mediaBox)
            guard let tiff = image.tiffRepresentation, let png = NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:])
            else { continue }
            let target = TrayStore.freeName(for: "\(base) – \(index + 1).png", in: folder)
            guard (try? png.write(to: target)) != nil else { continue }
            written.append(target)
        }
        guard !written.isEmpty else { throw Failure.unwritable }
        return written
    }
}
