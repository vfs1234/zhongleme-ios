import SwiftUI

struct BallView: View {
    let number: Int
    let color: BallColor
    var isSelected: Bool = true
    var size: CGFloat = 40

    var body: some View {
        Text(String(format: "%02d", number))
            .font(.system(size: size * 0.4, weight: .bold, design: .rounded))
            .frame(width: size, height: size)
            .background(
                Circle()
                    .fill(isSelected ? fillColor : Color.gray.opacity(0.2))
            )
            .foregroundColor(isSelected ? .white : .primary)
    }

    private var fillColor: Color {
        color == .red ? .red : .blue
    }
}

#Preview {
    HStack {
        BallView(number: 1, color: .red)
        BallView(number: 15, color: .red)
        BallView(number: 33, color: .red)
        BallView(number: 7, color: .blue)
        BallView(number: 5, color: .red, isSelected: false)
    }
}
