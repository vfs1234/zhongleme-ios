import SwiftUI

struct ResultView: View {
    let entries: [[[Int]]]      // 多注号码 [[[reds], [blues]], ...]
    let results: [PrizeResult]  // 每注结果
    let draw: LotteryDraw

    private var wonCount: Int {
        results.filter(\.won).count
    }

    private var bestPrize: PrizeTier? {
        results.compactMap(\.prizeTier).min { $0.level < $1.level }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                // 总结
                summaryHeader

                // 开奖号码
                winningNumbersCard

                // 每注详情
                ForEach(Array(zip(entries, results).enumerated()), id: \.offset) { index, pair in
                    let (entry, result) = pair
                    entryCard(index: index, entry: entry, result: result)
                }
            }
            .padding()
        }
        .navigationTitle("验奖结果")
        .navigationBarTitleDisplayMode(.inline)
    }

    // MARK: - 总结头部

    private var summaryHeader: some View {
        VStack(spacing: 12) {
            if wonCount > 0 {
                Image(systemName: "party.popper.fill")
                    .font(.system(size: 50))
                    .foregroundStyle(.yellow)

                Text("恭喜中奖！")
                    .font(.title.bold())
                    .foregroundStyle(.red)

                if let best = bestPrize {
                    Text("共 \(entries.count) 注，\(wonCount) 注中奖，最高 \(best.displayName)")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            } else {
                Image(systemName: "xmark.circle")
                    .font(.system(size: 50))
                    .foregroundStyle(.gray)

                Text("未中奖")
                    .font(.title.bold())
                    .foregroundStyle(.secondary)

                Text("共 \(entries.count) 注，继续加油！")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.top, 12)
    }

    // MARK: - 开奖号码

    private var winningNumbersCard: some View {
        VStack(spacing: 8) {
            Text("开奖号码（第 \(draw.issueNumber) 期）")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            HStack(spacing: 5) {
                ForEach(draw.redBalls, id: \.self) { num in
                    BallView(number: num, color: .red, size: 34)
                }
                ForEach(draw.blueBalls, id: \.self) { num in
                    BallView(number: num, color: .blue, size: 34)
                }
            }
        }
        .padding()
        .background(.regularMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    // MARK: - 每注卡片

    private func entryCard(index: Int, entry: [[Int]], result: PrizeResult) -> some View {
        VStack(spacing: 10) {
            // 标题行
            HStack {
                Text("第 \(index + 1) 注")
                    .font(.subheadline.bold())

                Spacer()

                if result.won, let tier = result.prizeTier {
                    Text(tier.displayName)
                        .font(.caption.bold())
                        .padding(.horizontal, 10)
                        .padding(.vertical, 3)
                        .background(.red.opacity(0.15))
                        .foregroundStyle(.red)
                        .clipShape(Capsule())
                } else {
                    Text("未中奖")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            // 号码（命中的高亮）
            HStack(spacing: 5) {
                ForEach(entry[0], id: \.self) { num in
                    let matched = draw.redBalls.contains(num)
                    BallView(number: num, color: .red, isSelected: matched, size: 34)
                }
                ForEach(entry[1], id: \.self) { num in
                    let matched = draw.blueBalls.contains(num)
                    BallView(number: num, color: .blue, isSelected: matched, size: 34)
                }
            }

            // 命中统计
            HStack(spacing: 16) {
                Text("红球命中 \(result.redMatched)")
                    .font(.caption)
                    .foregroundStyle(.red.opacity(0.8))
                Text("蓝球命中 \(result.blueMatched)")
                    .font(.caption)
                    .foregroundStyle(.blue.opacity(0.8))
            }
        }
        .padding()
        .background(result.won ? Color.red.opacity(0.05) : Color.clear)
        .background(.regularMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }
}
