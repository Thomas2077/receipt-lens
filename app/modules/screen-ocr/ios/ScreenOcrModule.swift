import ExpoModulesCore
import UIKit
import Vision

public class ScreenOcrModule: Module {
  public func definition() -> ModuleDefinition {
    Name("ScreenOcr")

    // 本机识别图片里的文字，按从上到下、从左到右拼成多行。图片不会离开手机。
    AsyncFunction("recognize") { (url: URL, languages: [String]) -> String in
      guard let data = try? Data(contentsOf: url), let image = UIImage(data: data), let cgImage = image.cgImage else {
        throw Exception(name: "ScreenOcrImage", description: "图片读取失败")
      }
      let request = VNRecognizeTextRequest()
      request.recognitionLevel = .accurate
      request.recognitionLanguages = languages
      request.automaticallyDetectsLanguage = true
      let orientation = CGImagePropertyOrientation(image.imageOrientation)
      try VNImageRequestHandler(cgImage: cgImage, orientation: orientation).perform([request])

      // Vision 的坐标原点在左下角。高度差不多的文字块算同一行，商品名和价格才能配上。
      let blocks = (request.results ?? []).sorted { $0.boundingBox.midY > $1.boundingBox.midY }
      var rows: [[VNRecognizedTextObservation]] = []
      for block in blocks {
        if let first = rows.last?.first, abs(first.boundingBox.midY - block.boundingBox.midY) < first.boundingBox.height * 0.5 {
          rows[rows.count - 1].append(block)
        } else {
          rows.append([block])
        }
      }
      return rows.map { row in
        row.sorted { $0.boundingBox.minX < $1.boundingBox.minX }
          .compactMap { $0.topCandidates(1).first?.string }
          .joined(separator: "  ")
      }.joined(separator: "\n")
    }
  }
}

private extension CGImagePropertyOrientation {
  init(_ orientation: UIImage.Orientation) {
    switch orientation {
    case .up: self = .up
    case .down: self = .down
    case .left: self = .left
    case .right: self = .right
    case .upMirrored: self = .upMirrored
    case .downMirrored: self = .downMirrored
    case .leftMirrored: self = .leftMirrored
    case .rightMirrored: self = .rightMirrored
    @unknown default: self = .up
    }
  }
}
