import SwiftUI
import SwiftData

struct HomeView: View {
    @Environment(\.modelContext) private var modelContext
    @State private var latestDraw: LotteryDraw?
    @State private var isLoading = false
    @State private var errorMessage: String?

    private let lottery = ShuangSeQiu()

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {
                    // 最新开奖
                    latestDrawCard

                    // 功能入口
                    actionButtons
                }
                .padding()
            }
            .navigationTitle("中了吗")
            .task {
                await loadLatestDraw()
            }
            .refreshable {
                await loadLatestDraw()
            }
        }
    }

    // MARK: - 最新开奖卡片

    @ViewBuilder
    private var latestDrawCard: some View {
        VStack(spacing: 16) {
            if isLoading && latestDraw == nil {
                ProgressView("正在获取最新开奖号码...")
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 40)
            } else if let draw = latestDraw {
                VStack(spacing: 12) {
                    HStack {
                        Text("双色球")
                            .font(.headline)
                        Spacer()
                        Text("第 \(draw.issueNumber) 期")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }

                    Text(draw.drawDateString)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)

                    // 号码展示
                    HStack(spacing: 6) {
                        ForEach(draw.redBalls, id: \.self) { num in
                            BallView(number: num, color: .red, size: 38)
                        }
                        ForEach(draw.blueBalls, id: \.self) { num in
                            BallView(number: num, color: .blue, size: 38)
                        }
                    }
                }
            } else if let error = errorMessage {
                VStack(spacing: 8) {
                    Image(systemName: "wifi.slash")
                        .font(.largeTitle)
                        .foregroundStyle(.secondary)
                    Text(error)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    Button("重试") {
                        Task { await loadLatestDraw() }
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 20)
            }
        }
        .padding()
        .background(.regularMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    // MARK: - 功能按钮

    private var actionButtons: some View {
        VStack(spacing: 12) {
            NavigationLink {
                ScanView(latestDraw: latestDraw)
            } label: {
                Label("扫描验奖", systemImage: "camera.fill")
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(.blue)
                    .foregroundColor(.white)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
            }
            .disabled(latestDraw == nil)

            NavigationLink {
                ManualInputView(latestDraw: latestDraw)
            } label: {
                Label("手动输入", systemImage: "pencil.line")
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(.green)
                    .foregroundColor(.white)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
            }
            .disabled(latestDraw == nil)

            NavigationLink {
                HistoryView()
            } label: {
                Label("历史记录", systemImage: "clock.arrow.circlepath")
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(.orange)
                    .foregroundColor(.white)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
            }
        }
        .font(.headline)
    }

    // MARK: - 数据加载

    private func loadLatestDraw() async {
        isLoading = true
        errorMessage = nil

        do {
            let draws = try await LotteryAPIService.shared.fetchLatestDraws(for: lottery, count: 1)
            if let first = draws.first {
                let draw = LotteryDraw(from: first)
                modelContext.insert(draw)
                latestDraw = draw
            }
        } catch {
            errorMessage = error.localizedDescription
            // 尝试从本地缓存读取
            let descriptor = FetchDescriptor<LotteryDraw>(
                predicate: #Predicate { $0.lotteryCode == "ssq" },
                sortBy: [SortDescriptor(\.fetchedAt, order: .reverse)]
            )
            latestDraw = try? modelContext.fetch(descriptor).first
        }

        isLoading = false
    }
}

#Preview {
    HomeView()
        .modelContainer(for: [LotteryDraw.self, ScanRecord.self], inMemory: true)
}
