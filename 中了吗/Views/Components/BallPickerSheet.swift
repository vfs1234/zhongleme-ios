import SwiftUI

/// 从固定号码范围中选择一个球 —— 用于扫描识别后单个球的修正
struct BallPickerSheet: View {
    let title: String
    let range: ClosedRange<Int>
    let color: BallColor
    let columns: Int
    let currentValue: Int
    /// 本注中已被其他位置占用的号码，会置灰不可选（避免红球重复）
    let excludedNumbers: Set<Int>
    let onSelect: (Int) -> Void

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVGrid(
                    columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: columns),
                    spacing: 10
                ) {
                    ForEach(Array(range), id: \.self) { number in
                        let isExcluded = excludedNumbers.contains(number)
                        let isCurrent = number == currentValue
                        BallView(number: number, color: color, isSelected: !isExcluded)
                            .overlay {
                                if isCurrent {
                                    Circle()
                                        .stroke(.orange, lineWidth: 3)
                                        .frame(width: 44, height: 44)
                                }
                            }
                            .opacity(isExcluded ? 0.3 : 1.0)
                            .onTapGesture {
                                guard !isExcluded else { return }
                                onSelect(number)
                                dismiss()
                            }
                    }
                }
                .padding()

                if !excludedNumbers.isEmpty {
                    Text("灰色号码已在本注其他位置选中")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .padding(.bottom)
                }
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}
