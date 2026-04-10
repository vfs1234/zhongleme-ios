import SwiftUI

/// 在图片上叠加 OCR 识别框，按行号着色，方便调试
struct OCRDebugView: View {
    let image: UIImage
    let ocrResult: OCRResult

    // 每行一个颜色
    private let rowColors: [Color] = [
        .red, .blue, .green, .orange, .purple,
        .cyan, .yellow, .pink, .mint, .indigo,
        .brown, .teal,
    ]

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                Text("OCR 识别详情")
                    .font(.headline)

                Text("行阈值: \(String(format: "%.4f", ocrResult.rowThreshold))  |  共 \(ocrResult.lines.count) 行  |  \(ocrResult.items.count) 个文本块")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                // 图片 + 叠加框
                GeometryReader { geo in
                    let imageSize = image.size
                    let scale = geo.size.width / imageSize.width
                    let displayHeight = imageSize.height * scale

                    ZStack(alignment: .topLeading) {
                        Image(uiImage: image)
                            .resizable()
                            .aspectRatio(contentMode: .fit)

                        // 叠加每个识别框
                        ForEach(Array(ocrResult.items.enumerated()), id: \.offset) { _, item in
                            let rect = visionRectToView(
                                item.boundingBox,
                                imageSize: imageSize,
                                displaySize: CGSize(width: geo.size.width, height: displayHeight)
                            )
                            let color = rowColors[item.rowIndex % rowColors.count]

                            Rectangle()
                                .stroke(color, lineWidth: 2)
                                .background(color.opacity(0.15))
                                .frame(width: rect.width, height: rect.height)
                                .position(x: rect.midX, y: rect.midY)

                            // 行号标签
                            Text("\(item.rowIndex)")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundColor(.white)
                                .padding(2)
                                .background(color)
                                .clipShape(Circle())
                                .position(x: rect.minX, y: rect.minY - 6)
                        }
                    }
                    .frame(width: geo.size.width, height: displayHeight)
                }
                .aspectRatio(image.size.width / image.size.height, contentMode: .fit)

                // 分行文本列表
                VStack(alignment: .leading, spacing: 8) {
                    Text("分行结果")
                        .font(.headline)

                    ForEach(Array(ocrResult.lines.enumerated()), id: \.offset) { idx, line in
                        HStack(alignment: .top, spacing: 8) {
                            Circle()
                                .fill(rowColors[idx % rowColors.count])
                                .frame(width: 20, height: 20)
                                .overlay(
                                    Text("\(idx)")
                                        .font(.system(size: 11, weight: .bold))
                                        .foregroundColor(.white)
                                )

                            Text(line)
                                .font(.system(.caption, design: .monospaced))
                                .textSelection(.enabled)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding()
                .background(.regularMaterial)
                .clipShape(RoundedRectangle(cornerRadius: 12))
            }
            .padding()
        }
        .navigationTitle("OCR 调试")
        .navigationBarTitleDisplayMode(.inline)
    }

    /// Vision 坐标 (左下原点, 归一化) → SwiftUI 视图坐标 (左上原点, 像素)
    private func visionRectToView(
        _ visionRect: CGRect,
        imageSize: CGSize,
        displaySize: CGSize
    ) -> CGRect {
        let x = visionRect.origin.x * displaySize.width
        // Vision Y 从下往上，SwiftUI 从上往下
        let y = (1 - visionRect.origin.y - visionRect.height) * displaySize.height
        let w = visionRect.width * displaySize.width
        let h = visionRect.height * displaySize.height
        return CGRect(x: x, y: y, width: w, height: h)
    }
}
