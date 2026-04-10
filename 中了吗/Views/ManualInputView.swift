import SwiftUI
import SwiftData

struct ManualInputView: View {
    let latestDraw: LotteryDraw?

    @Environment(\.modelContext) private var modelContext
    @State private var selectedRed: Set<Int> = []
    @State private var selectedBlue: Set<Int> = []
    @State private var result: PrizeResult?
    @State private var showResult = false

    private let lottery = ShuangSeQiu()

    private var isComplete: Bool {
        selectedRed.count == 6 && selectedBlue.count == 1
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                // 红球选择
                VStack(alignment: .leading, spacing: 12) {
                    Text("选择 6 个红球（已选 \(selectedRed.count)/6）")
                        .font(.headline)
                        .foregroundStyle(.red)

                    NumberGridView(
                        range: 1...33,
                        columns: 7,
                        selected: $selectedRed,
                        maxSelection: 6,
                        ballColor: .red
                    )
                }

                Divider()

                // 蓝球选择
                VStack(alignment: .leading, spacing: 12) {
                    Text("选择 1 个蓝球（已选 \(selectedBlue.count)/1）")
                        .font(.headline)
                        .foregroundStyle(.blue)

                    NumberGridView(
                        range: 1...16,
                        columns: 8,
                        selected: $selectedBlue,
                        maxSelection: 1,
                        ballColor: .blue
                    )
                }

                // 已选号码预览
                if !selectedRed.isEmpty || !selectedBlue.isEmpty {
                    VStack(spacing: 8) {
                        Text("已选号码")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        HStack(spacing: 6) {
                            ForEach(selectedRed.sorted(), id: \.self) { num in
                                BallView(number: num, color: .red, size: 36)
                            }
                            ForEach(Array(selectedBlue).sorted(), id: \.self) { num in
                                BallView(number: num, color: .blue, size: 36)
                            }
                        }
                    }
                    .padding()
                    .background(.regularMaterial)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                }

                // 验奖按钮
                Button {
                    checkPrize()
                } label: {
                    Text("开始验奖")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(isComplete ? .blue : .gray)
                        .foregroundColor(.white)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                }
                .disabled(!isComplete)

                // 清空按钮
                if !selectedRed.isEmpty || !selectedBlue.isEmpty {
                    Button("清空选择") {
                        withAnimation {
                            selectedRed.removeAll()
                            selectedBlue.removeAll()
                        }
                    }
                    .foregroundStyle(.secondary)
                }
            }
            .padding()
        }
        .navigationTitle("手动输入")
        .navigationDestination(isPresented: $showResult) {
            if let result, let draw = latestDraw {
                ResultView(
                    entries: [[selectedRed.sorted(), Array(selectedBlue)]],
                    results: [result],
                    draw: draw
                )
            }
        }
    }

    private func checkPrize() {
        guard let draw = latestDraw else { return }

        let userNumbers = [selectedRed.sorted(), Array(selectedBlue)]
        let winningNumbers = [draw.redBalls, draw.blueBalls]
        let prizeResult = lottery.checkPrize(userNumbers: userNumbers, winningNumbers: winningNumbers)

        // 保存记录
        let record = ScanRecord(
            lotteryCode: lottery.code,
            issueNumber: draw.issueNumber,
            userRedBalls: selectedRed.sorted(),
            userBlueBalls: Array(selectedBlue),
            result: prizeResult,
            inputMethod: "manual"
        )
        modelContext.insert(record)

        result = prizeResult
        showResult = true
    }
}
