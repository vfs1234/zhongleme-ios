import SwiftUI
import SwiftData

struct HistoryView: View {
    @Query(sort: \ScanRecord.checkedAt, order: .reverse) private var records: [ScanRecord]
    @Environment(\.modelContext) private var modelContext

    var body: some View {
        Group {
            if records.isEmpty {
                ContentUnavailableView(
                    "暂无记录",
                    systemImage: "clock.arrow.circlepath",
                    description: Text("验奖后的记录会显示在这里")
                )
            } else {
                List {
                    ForEach(records) { record in
                        recordRow(record)
                    }
                    .onDelete(perform: deleteRecords)
                }
            }
        }
        .navigationTitle("历史记录")
    }

    private func recordRow(_ record: ScanRecord) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                // 中奖标识
                if record.won, let level = record.prizeLevel {
                    Text(prizeName(level))
                        .font(.caption.bold())
                        .padding(.horizontal, 8)
                        .padding(.vertical, 2)
                        .background(.red.opacity(0.1))
                        .foregroundStyle(.red)
                        .clipShape(Capsule())
                } else {
                    Text("未中奖")
                        .font(.caption.bold())
                        .padding(.horizontal, 8)
                        .padding(.vertical, 2)
                        .background(.gray.opacity(0.1))
                        .foregroundStyle(.secondary)
                        .clipShape(Capsule())
                }

                Spacer()

                Text(record.inputMethod == "ocr" ? "扫描" : "手动")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            // 号码
            HStack(spacing: 4) {
                ForEach(record.userRedBalls, id: \.self) { num in
                    BallView(number: num, color: .red, size: 28)
                }
                ForEach(record.userBlueBalls, id: \.self) { num in
                    BallView(number: num, color: .blue, size: 28)
                }
            }

            HStack {
                Text("第 \(record.issueNumber) 期")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                Text(record.checkedAt, style: .relative)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 4)
    }

    private func prizeName(_ level: Int) -> String {
        switch level {
        case 1: "一等奖"
        case 2: "二等奖"
        case 3: "三等奖"
        case 4: "四等奖"
        case 5: "五等奖"
        case 6: "六等奖"
        default: "中奖"
        }
    }

    private func deleteRecords(offsets: IndexSet) {
        for index in offsets {
            modelContext.delete(records[index])
        }
    }
}

#Preview {
    NavigationStack {
        HistoryView()
    }
    .modelContainer(for: ScanRecord.self, inMemory: true)
}
