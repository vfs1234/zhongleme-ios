import SwiftUI
import SwiftData
import PhotosUI

struct ScanView: View {
    let latestDraw: LotteryDraw?

    @Environment(\.modelContext) private var modelContext
    @State private var photoSelection: PhotosPickerItem?
    @State private var capturedImage: UIImage?
    @State private var showCamera = false
    @State private var isProcessing = false
    @State private var detectedEntries: [ParsedOCREntry] = []  // 多注（含来源行号）
    @State private var errorMessage: String?
    @State private var results: [PrizeResult] = []
    @State private var showResult = false
    @State private var ocrResult: OCRResult?
    @State private var processedImage: UIImage?
    @State private var showDebug = false
    // 按行号缓存的原图裁剪，用于在每注下方对照显示
    @State private var rowCroppedImages: [Int: UIImage] = [:]
    // 编辑号码：点击任意球弹出球选择器进行修正
    @State private var ballEditTarget: BallEditTarget?

    private let lottery = ShuangSeQiu()

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                if !detectedEntries.isEmpty {
                    recognizedView
                } else if isProcessing {
                    ProgressView("正在识别号码...")
                        .padding(.vertical, 60)
                } else {
                    imageSourceView
                }

                if let error = errorMessage {
                    Text(error)
                        .foregroundStyle(.red)
                        .font(.subheadline)
                        .multilineTextAlignment(.center)

                    // 识别失败时也可以查看 OCR 详情
                    if ocrResult != nil {
                        Button {
                            showDebug = true
                        } label: {
                            Label("查看识别详情", systemImage: "rectangle.dashed")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
            .padding()
        }
        .navigationTitle("扫描验奖")
        .sheet(item: $ballEditTarget) { target in
            ballPickerSheet(for: target)
        }
        .sheet(isPresented: $showCamera) {
            CameraPicker(image: $capturedImage)
        }
        .onChange(of: photoSelection) {
            Task { await loadFromPhotoPicker() }
        }
        .onChange(of: capturedImage) {
            if let image = capturedImage {
                Task { await processImage(image) }
            }
        }
        .navigationDestination(isPresented: $showResult) {
            if let draw = latestDraw {
                ResultView(
                    entries: detectedEntries.map(\.numbers),
                    results: results,
                    draw: draw
                )
            }
        }
        .navigationDestination(isPresented: $showDebug) {
            if let img = processedImage, let result = ocrResult {
                OCRDebugView(image: img, ocrResult: result)
            }
        }
    }

    // MARK: - 图片来源选择

    private var imageSourceView: some View {
        VStack(spacing: 16) {
            Image(systemName: "doc.text.viewfinder")
                .font(.system(size: 60))
                .foregroundStyle(.secondary)
                .padding(.vertical, 20)

            Text("拍照或选择彩票图片")
                .font(.headline)
                .foregroundStyle(.secondary)

            Button {
                showCamera = true
            } label: {
                Label("拍照", systemImage: "camera.fill")
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(.blue)
                    .foregroundColor(.white)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
            }

            PhotosPicker(
                selection: $photoSelection,
                matching: .images
            ) {
                Label("从相册选择", systemImage: "photo.on.rectangle")
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(.green)
                    .foregroundColor(.white)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
            }
        }
        .font(.headline)
    }

    // MARK: - 识别结果确认（多注）

    private var recognizedView: some View {
        VStack(spacing: 20) {
            HStack {
                Text("识别到 \(detectedEntries.count) 注号码")
                    .font(.headline)
                Spacer()
                if hasInvalidNumbers {
                    Text("点击修正异常号码")
                        .font(.caption)
                        .foregroundStyle(.orange)
                }
            }

            ForEach(Array(detectedEntries.enumerated()), id: \.offset) { entryIndex, entry in
                VStack(spacing: 8) {
                    HStack {
                        Text("第 \(entryIndex + 1) 注")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Spacer()
                        Button {
                            detectedEntries.remove(at: entryIndex)
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .font(.system(size: 18))
                                .foregroundStyle(.secondary.opacity(0.7))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("删除此注")
                    }

                    HStack(spacing: 5) {
                        ForEach(Array(entry.numbers[0].enumerated()), id: \.offset) { ballIdx, num in
                            let isInvalid = !(1...33).contains(num)
                            BallView(number: num, color: .red, size: 36)
                                .overlay {
                                    if isInvalid {
                                        Circle()
                                            .stroke(.orange, lineWidth: 3)
                                            .frame(width: 38, height: 38)
                                    }
                                }
                                .onTapGesture {
                                    ballEditTarget = BallEditTarget(entryIndex: entryIndex, ballIndex: ballIdx)
                                }
                        }
                        ForEach(Array(entry.numbers[1].enumerated()), id: \.offset) { ballIdx, num in
                            let isInvalid = !(1...16).contains(num)
                            BallView(number: num, color: .blue, size: 36)
                                .overlay {
                                    if isInvalid {
                                        Circle()
                                            .stroke(.orange, lineWidth: 3)
                                            .frame(width: 38, height: 38)
                                    }
                                }
                                .onTapGesture {
                                    ballEditTarget = BallEditTarget(entryIndex: entryIndex, ballIndex: 6 + ballIdx)
                                }
                        }
                    }

                    // 对应原图行的裁剪，方便用户对照修正
                    if let row = entry.rowIndex, let crop = rowCroppedImages[row] {
                        Image(uiImage: crop)
                            .resizable()
                            .scaledToFit()
                            .frame(maxWidth: .infinity)
                            .frame(maxHeight: 60)
                            .clipShape(RoundedRectangle(cornerRadius: 6))
                            .overlay(
                                RoundedRectangle(cornerRadius: 6)
                                    .stroke(.quaternary, lineWidth: 1)
                            )
                    }
                }
                .padding(10)
                .background(.regularMaterial)
                .clipShape(RoundedRectangle(cornerRadius: 10))
            }

            HStack(spacing: 16) {
                Button {
                    confirmAndCheck()
                } label: {
                    Text("确认验奖")
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(hasInvalidNumbers ? .gray : .blue)
                        .foregroundColor(.white)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                }
                .disabled(hasInvalidNumbers)

                Button {
                    reset()
                } label: {
                    Text("重新扫描")
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(.gray.opacity(0.2))
                        .foregroundColor(.primary)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                }
            }
            .font(.headline)

            if ocrResult != nil {
                Button {
                    showDebug = true
                } label: {
                    Label("查看识别详情", systemImage: "rectangle.dashed")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    private var hasInvalidNumbers: Bool {
        detectedEntries.contains { entry in
            entry.numbers[0].contains { !(1...33).contains($0) }
            || entry.numbers[1].contains { !(1...16).contains($0) }
        }
    }

    @ViewBuilder
    private func ballPickerSheet(for target: BallEditTarget) -> some View {
        let entry = detectedEntries[target.entryIndex]
        if target.ballIndex < 6 {
            // 红球：排除本注其他 5 个红球号码，避免重复
            let otherReds = Set(entry.numbers[0].enumerated().compactMap { idx, value in
                idx == target.ballIndex ? nil : value
            })
            BallPickerSheet(
                title: "修改红球",
                range: 1...33,
                color: .red,
                columns: 7,
                currentValue: entry.numbers[0][target.ballIndex],
                excludedNumbers: otherReds,
                onSelect: { num in
                    detectedEntries[target.entryIndex].numbers[0][target.ballIndex] = num
                }
            )
        } else {
            BallPickerSheet(
                title: "修改蓝球",
                range: 1...16,
                color: .blue,
                columns: 8,
                currentValue: entry.numbers[1][target.ballIndex - 6],
                excludedNumbers: [],
                onSelect: { num in
                    detectedEntries[target.entryIndex].numbers[1][target.ballIndex - 6] = num
                }
            )
        }
    }

    // MARK: - 逻辑

    private func loadFromPhotoPicker() async {
        guard let item = photoSelection else { return }

        do {
            if let data = try await item.loadTransferable(type: Data.self),
               let image = UIImage(data: data) {
                await processImage(image)
            }
        } catch {
            errorMessage = "无法加载图片"
        }
    }

    private func processImage(_ image: UIImage) async {
        isProcessing = true
        errorMessage = nil
        detectedEntries = []
        rowCroppedImages = [:]
        ocrResult = nil
        processedImage = image

        do {
            let result = try await OCRService.shared.recognizeTextDetailed(in: image)
            ocrResult = result
            let entries = lottery.parseOCR(result)

            if entries.isEmpty {
                errorMessage = "未能识别到有效号码，请确保图片清晰或尝试手动输入"
            } else {
                detectedEntries = entries
                rowCroppedImages = computeRowCrops(entries: entries, image: image, result: result)
            }
        } catch {
            errorMessage = error.localizedDescription
        }

        isProcessing = false
    }

    /// 为每个有 rowIndex 的条目预生成裁剪图，避免视图重绘时重复裁剪
    private func computeRowCrops(
        entries: [ParsedOCREntry], image: UIImage, result: OCRResult
    ) -> [Int: UIImage] {
        var crops: [Int: UIImage] = [:]
        for entry in entries {
            guard let row = entry.rowIndex, crops[row] == nil else { continue }
            guard let box = rowBoundingBox(rowIndex: row, in: result) else { continue }
            if let cropped = image.cropped(visionBox: box) {
                crops[row] = cropped
            }
        }
        return crops
    }

    /// 取该行所有 OCR item 的 bounding box 并集，并加一点上下/左右 padding 让裁剪不至于贴边
    private func rowBoundingBox(rowIndex: Int, in result: OCRResult) -> CGRect? {
        let items = result.items.filter { $0.rowIndex == rowIndex }
        guard let first = items.first else { return nil }
        var box = first.boundingBox
        for item in items.dropFirst() {
            box = box.union(item.boundingBox)
        }
        let padY = box.height * 0.4
        let padX: CGFloat = 0.01
        let newX = max(0, box.origin.x - padX)
        let newY = max(0, box.origin.y - padY)
        let newW = min(1 - newX, box.width + padX * 2)
        let newH = min(1 - newY, box.height + padY * 2)
        return CGRect(x: newX, y: newY, width: newW, height: newH)
    }

    private func confirmAndCheck() {
        guard let draw = latestDraw else { return }

        let winningNumbers = [draw.redBalls, draw.blueBalls]

        results = detectedEntries.map { entry in
            let result = lottery.checkPrize(userNumbers: entry.numbers, winningNumbers: winningNumbers)

            // 每注保存一条记录
            let record = ScanRecord(
                lotteryCode: lottery.code,
                issueNumber: draw.issueNumber,
                userRedBalls: entry.numbers[0],
                userBlueBalls: entry.numbers[1],
                result: result,
                inputMethod: "ocr"
            )
            modelContext.insert(record)

            return result
        }

        showResult = true
    }

    private func reset() {
        detectedEntries = []
        rowCroppedImages = [:]
        capturedImage = nil
        photoSelection = nil
        errorMessage = nil
        results = []
        ocrResult = nil
        processedImage = nil
    }
}

// MARK: - UIImage 裁剪辅助

private extension UIImage {
    /// 用 Vision 归一化坐标（左下原点）裁剪原图，结果保留原 imageOrientation
    func cropped(visionBox: CGRect) -> UIImage? {
        guard let cgImage = self.cgImage else { return nil }
        let width = CGFloat(cgImage.width)
        let height = CGFloat(cgImage.height)
        // Vision 的 y 是从下往上，cgImage 像素坐标是从上往下
        let pixelRect = CGRect(
            x: visionBox.origin.x * width,
            y: (1 - visionBox.origin.y - visionBox.height) * height,
            width: visionBox.width * width,
            height: visionBox.height * height
        ).integral
        guard pixelRect.width > 0, pixelRect.height > 0,
              let cropped = cgImage.cropping(to: pixelRect) else { return nil }
        return UIImage(cgImage: cropped, scale: self.scale, orientation: self.imageOrientation)
    }
}

private struct BallEditTarget: Identifiable {
    let entryIndex: Int
    let ballIndex: Int  // 0-5 红球, 6 蓝球
    var id: String { "\(entryIndex)-\(ballIndex)" }
}
