import SwiftUI

struct NumberGridView: View {
    let range: ClosedRange<Int>
    let columns: Int
    @Binding var selected: Set<Int>
    let maxSelection: Int
    let ballColor: BallColor

    var body: some View {
        LazyVGrid(
            columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: columns),
            spacing: 8
        ) {
            ForEach(Array(range), id: \.self) { number in
                BallView(
                    number: number,
                    color: ballColor,
                    isSelected: selected.contains(number)
                )
                .onTapGesture {
                    toggleSelection(number)
                }
            }
        }
    }

    private func toggleSelection(_ number: Int) {
        withAnimation(.easeInOut(duration: 0.15)) {
            if selected.contains(number) {
                selected.remove(number)
            } else if selected.count < maxSelection {
                selected.insert(number)
            }
        }
    }
}
