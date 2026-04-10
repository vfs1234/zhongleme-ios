import Vision
import UIKit

/// OCR 识别项（带位置信息，用于调试可视化）
struct OCRItem: Sendable {
    let text: String
    let candidates: [String] // Vision top-N 候选，candidates[0] == text
    let boundingBox: CGRect  // 归一化坐标，origin 在左下
    let rowIndex: Int        // 所属行号
}

/// OCR 识别结果
struct OCRResult: Sendable {
    let lines: [String]      // 分行后的文本
    let items: [OCRItem]     // 所有识别项（带位置和行号）
    let rowThreshold: CGFloat
}

actor OCRService {
    static let shared = OCRService()

    /// 识别图片中的文字，返回详细结果（含位置信息）
    func recognizeTextDetailed(in image: UIImage) async throws -> OCRResult {
        guard let cgImage = image.cgImage else {
            throw LotteryError.invalidImage
        }

        var request = RecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.recognitionLanguages = [
            Locale.Language(identifier: "zh-Hans"),
            Locale.Language(identifier: "en"),
        ]
        request.usesLanguageCorrection = false

        let observations = try await request.perform(on: cgImage)
        return groupIntoLinesDetailed(observations)
    }

    /// 简便方法：只返回分行文本
    func recognizeText(in image: UIImage) async throws -> [String] {
        try await recognizeTextDetailed(in: image).lines
    }

    /// 分组并返回详细结果
    private func groupIntoLinesDetailed(_ observations: [RecognizedTextObservation]) -> OCRResult {
        struct TextItem {
            let text: String
            let candidates: [String]
            let midY: CGFloat
            let minX: CGFloat
            let height: CGFloat
            let boundingBox: CGRect
        }

        let items: [TextItem] = observations.compactMap { obs in
            let candidates = obs.topCandidates(3).map(\.string)
            guard let text = candidates.first else { return nil }
            let box = obs.boundingBox
            let midY = box.origin.y + box.height / 2
            return TextItem(
                text: text, candidates: candidates,
                midY: midY, minX: box.origin.x,
                height: box.height, boundingBox: box.cgRect
            )
        }

        guard !items.isEmpty else {
            return OCRResult(lines: [], items: [], rowThreshold: 0)
        }

        let sorted = items.sorted { $0.midY > $1.midY }

        let heights = items.map { $0.height }
        let medianHeight = heights.sorted()[heights.count / 2]
        let rowThreshold = max(medianHeight * 0.6, 0.012)

        // 分行
        var rowGroups: [[TextItem]] = []
        var currentRow: [TextItem] = [sorted[0]]
        var currentAvgY = sorted[0].midY

        for item in sorted.dropFirst() {
            if abs(item.midY - currentAvgY) < rowThreshold {
                currentRow.append(item)
                currentAvgY = currentRow.map(\.midY).reduce(0, +) / CGFloat(currentRow.count)
            } else {
                rowGroups.append(currentRow)
                currentRow = [item]
                currentAvgY = item.midY
            }
        }
        rowGroups.append(currentRow)

        // 构建结果
        var ocrItems: [OCRItem] = []
        var lines: [String] = []

        for (rowIdx, group) in rowGroups.enumerated() {
            let sortedRow = group.sorted { $0.minX < $1.minX }
            lines.append(sortedRow.map(\.text).joined(separator: " "))

            for item in sortedRow {
                ocrItems.append(OCRItem(
                    text: item.text,
                    candidates: item.candidates,
                    boundingBox: item.boundingBox,
                    rowIndex: rowIdx
                ))
            }
        }

        return OCRResult(lines: lines, items: ocrItems, rowThreshold: rowThreshold)
    }
}
