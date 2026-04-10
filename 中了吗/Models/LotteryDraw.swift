import Foundation
import SwiftData

@Model
final class LotteryDraw {
    var lotteryCode: String
    var issueNumber: String
    var drawDateString: String
    var redBalls: [Int]
    var blueBalls: [Int]
    var fetchedAt: Date

    init(lotteryCode: String, issueNumber: String, drawDate: String,
         redBalls: [Int], blueBalls: [Int]) {
        self.lotteryCode = lotteryCode
        self.issueNumber = issueNumber
        self.drawDateString = drawDate
        self.redBalls = redBalls
        self.blueBalls = blueBalls
        self.fetchedAt = Date()
    }

    convenience init(from data: DrawData) {
        self.init(
            lotteryCode: data.lotteryCode,
            issueNumber: data.issueNumber,
            drawDate: data.drawDate,
            redBalls: data.redBalls,
            blueBalls: data.blueBalls
        )
    }
}
