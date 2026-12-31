import UIKit
import AVFoundation
import Vision
import CoreImage

extension PhotoStore {
    /// Stored photo or demo stand-in, as a UIImage (for video rendering and AI).
    static func uiImage(_ name: String) -> UIImage? {
        switch name {
        case "demo-before": UIImage(named: "svc_interieur")
        case "demo-after": UIImage(named: "svc_detailing")
        default: image(name)
        }
    }
}

/// Builds a 9:16 before/after reel (720×1280, 30 fps, 6 s) with licence plates blurred by Vision.
enum ReelMaker {
    enum ReelError: LocalizedError {
        case writer
        var errorDescription: String? { "Impossible de créer la vidéo. Réessayez." }
    }

    private nonisolated static let width = 720
    private nonisolated static let height = 1280
    private nonisolated static let fps: Int32 = 30

    nonisolated static func make(before: UIImage, after: UIImage, caption: String) async throws -> URL {
        try await Task.detached(priority: .userInitiated) {
            try render(before: before, after: after, caption: caption)
        }.value
    }

    // MARK: Rendering

    private nonisolated static func render(before: UIImage, after: UIImage, caption: String) throws -> URL {
        let size = CGSize(width: width, height: height)
        guard let b = prepare(before, size: size), let a = prepare(after, size: size) else { throw ReelError.writer }
        let beforeImg = blurPlates(in: b)
        let afterImg = blurPlates(in: a)
        let beforeLabel = overlay(title: "AVANT", subtitle: nil, size: size, end: false)
        let afterLabel = overlay(title: "APRÈS", subtitle: nil, size: size, end: false)
        let endCard = overlay(title: "GLOZZ", subtitle: caption, size: size, end: true)

        let url = FileManager.default.temporaryDirectory.appending(path: "glozz-reel-\(UUID().uuidString).mp4")
        let writer = try AVAssetWriter(outputURL: url, fileType: .mp4)
        let input = AVAssetWriterInput(mediaType: .video, outputSettings: [
            AVVideoCodecKey: AVVideoCodecType.h264,
            AVVideoWidthKey: width,
            AVVideoHeightKey: height
        ])
        input.expectsMediaDataInRealTime = false
        let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32ARGB,
            kCVPixelBufferWidthKey as String: width,
            kCVPixelBufferHeightKey as String: height
        ])
        guard writer.canAdd(input) else { throw ReelError.writer }
        writer.add(input)
        guard writer.startWriting() else { throw ReelError.writer }
        writer.startSession(atSourceTime: .zero)

        let total = Int(fps) * 6
        for f in 0..<total {
            while !input.isReadyForMoreMediaData { Thread.sleep(forTimeInterval: 0.004) }
            guard let pool = adaptor.pixelBufferPool else { throw ReelError.writer }
            var buffer: CVPixelBuffer?
            CVPixelBufferPoolCreatePixelBuffer(nil, pool, &buffer)
            guard let pb = buffer else { throw ReelError.writer }
            CVPixelBufferLockBaseAddress(pb, [])
            if let ctx = CGContext(data: CVPixelBufferGetBaseAddress(pb), width: width, height: height, bitsPerComponent: 8,
                                   bytesPerRow: CVPixelBufferGetBytesPerRow(pb), space: CGColorSpaceCreateDeviceRGB(),
                                   bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue) {
                drawFrame(f, ctx: ctx, before: beforeImg, after: afterImg, beforeLabel: beforeLabel, afterLabel: afterLabel, endCard: endCard)
            }
            CVPixelBufferUnlockBaseAddress(pb, [])
            adaptor.append(pb, withPresentationTime: CMTime(value: Int64(f), timescale: fps))
        }
        input.markAsFinished()
        let done = DispatchSemaphore(value: 0)
        writer.finishWriting { done.signal() }
        done.wait()
        guard writer.status == .completed else { throw ReelError.writer }
        return url
    }

    private nonisolated static func drawFrame(_ f: Int, ctx: CGContext, before: CGImage, after: CGImage,
                                              beforeLabel: CGImage?, afterLabel: CGImage?, endCard: CGImage?) {
        let full = CGRect(x: 0, y: 0, width: width, height: height)
        func zoomed(_ t: Double) -> CGRect { full.insetBy(dx: -CGFloat(t) * 36, dy: -CGFloat(t) * 64) }
        ctx.setFillColor(UIColor(red: 7 / 255, green: 10 / 255, blue: 20 / 255, alpha: 1).cgColor)
        ctx.fill(full)
        switch f {
        case 0..<60:
            ctx.draw(before, in: zoomed(Double(f) / 60))
            if let beforeLabel { ctx.draw(beforeLabel, in: full) }
        case 60..<95:
            let p = Double(f - 60) / 35
            let eased = p * p * (3 - 2 * p)
            ctx.draw(before, in: zoomed(1))
            let x = CGFloat(eased) * full.width
            ctx.saveGState()
            ctx.clip(to: CGRect(x: 0, y: 0, width: x, height: full.height))
            ctx.draw(after, in: full)
            ctx.restoreGState()
            ctx.setFillColor(UIColor(red: 46 / 255, green: 230 / 255, blue: 246 / 255, alpha: 1).cgColor)
            ctx.fill(CGRect(x: x - 3, y: 0, width: 6, height: full.height))
        case 95..<150:
            ctx.draw(after, in: zoomed(Double(f - 95) / 55 * 0.8))
            if let afterLabel { ctx.draw(afterLabel, in: full) }
        default:
            ctx.setAlpha(0.35)
            ctx.draw(after, in: zoomed(0.8))
            ctx.setAlpha(1)
            if let endCard { ctx.draw(endCard, in: full) }
        }
    }

    /// Upright, aspect-filled CGImage at the reel size.
    private nonisolated static func prepare(_ image: UIImage, size: CGSize) -> CGImage? {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let img = UIGraphicsImageRenderer(size: size, format: format).image { _ in
            let s = max(size.width / image.size.width, size.height / image.size.height)
            let w = image.size.width * s, h = image.size.height * s
            image.draw(in: CGRect(x: (size.width - w) / 2, y: (size.height - h) / 2, width: w, height: h))
        }
        return img.cgImage
    }

    private nonisolated static func overlay(title: String, subtitle: String?, size: CGSize, end: Bool) -> CGImage? {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = false
        let img = UIGraphicsImageRenderer(size: size, format: format).image { r in
            let cg = r.cgContext
            let cyan = UIColor(red: 46 / 255, green: 230 / 255, blue: 246 / 255, alpha: 1)
            let pink = UIColor(red: 1, green: 79 / 255, blue: 176 / 255, alpha: 1)
            let ink = UIColor(red: 244 / 255, green: 246 / 255, blue: 251 / 255, alpha: 1)
            let titleFont = UIFont(name: "BarlowCondensed-ExtraBoldItalic", size: end ? 150 : 110) ?? .boldSystemFont(ofSize: 100)
            let shadow = NSShadow()
            shadow.shadowColor = (end ? cyan : pink).withAlphaComponent(0.8)
            shadow.shadowBlurRadius = 24
            let attrs: [NSAttributedString.Key: Any] = [.font: titleFont, .foregroundColor: ink, .shadow: shadow]
            let t = NSAttributedString(string: title, attributes: attrs)
            let ts = t.size()
            if end {
                t.draw(at: CGPoint(x: (size.width - ts.width) / 2, y: size.height * 0.36))
                if let subtitle, !subtitle.isEmpty {
                    let p = NSMutableParagraphStyle()
                    p.alignment = .center
                    let sub = NSAttributedString(string: subtitle, attributes: [
                        .font: UIFont(name: "Barlow-SemiBold", size: 36) ?? .systemFont(ofSize: 36, weight: .semibold),
                        .foregroundColor: ink, .paragraphStyle: p])
                    sub.draw(in: CGRect(x: 60, y: size.height * 0.36 + ts.height + 10, width: size.width - 120, height: 200))
                }
                let tag = NSAttributedString(string: "Lavage à domicile · Paris", attributes: [
                    .font: UIFont(name: "Yellowtail-Regular", size: 54) ?? .italicSystemFont(ofSize: 50), .foregroundColor: pink])
                let gs = tag.size()
                tag.draw(at: CGPoint(x: (size.width - gs.width) / 2, y: size.height * 0.75))
            } else {
                cg.setFillColor(UIColor.black.withAlphaComponent(0.35).cgColor)
                cg.fill(CGRect(x: 0, y: size.height - 300, width: size.width, height: 300))
                t.draw(at: CGPoint(x: 48, y: size.height - 80 - ts.height))
                cg.setFillColor(title == "AVANT" ? pink.cgColor : cyan.cgColor)
                cg.fill(CGRect(x: 52, y: size.height - 74, width: 120, height: 8))
            }
        }
        return img.cgImage
    }

    // MARK: Plates

    /// Finds licence-plate-like text with Vision and blurs it.
    nonisolated static func blurPlates(in image: CGImage) -> CGImage {
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = false
        try? VNImageRequestHandler(cgImage: image, options: [:]).perform([request])
        let w = CGFloat(image.width), h = CGFloat(image.height)
        let boxes: [CGRect] = (request.results ?? []).compactMap { obs in
            guard let text = obs.topCandidates(1).first?.string else { return nil }
            guard looksLikePlate(text) else { return nil }
            let r = obs.boundingBox
            return CGRect(x: r.minX * w, y: r.minY * h, width: r.width * w, height: r.height * h)
                .insetBy(dx: -r.width * w * 0.25, dy: -r.height * h * 0.6)
        }
        guard !boxes.isEmpty else { return image }
        let base = CIImage(cgImage: image)
        let blurred = base.clampedToExtent().applyingGaussianBlur(sigma: 22).cropped(to: base.extent)
        var out = base
        for box in boxes {
            out = blurred.cropped(to: box).composited(over: out)
        }
        return CIContext().createCGImage(out, from: base.extent) ?? image
    }

    private nonisolated static func looksLikePlate(_ raw: String) -> Bool {
        let s = raw.uppercased().filter { $0.isLetter || $0.isNumber }
        guard (5...9).contains(s.count) else { return false }
        let letters = s.filter(\.isLetter).count, digits = s.filter(\.isNumber).count
        return letters >= 2 && digits >= 2
    }
}
