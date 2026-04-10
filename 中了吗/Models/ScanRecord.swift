import Foundation
import SwiftData

@Model
final class ScanRecord {
    var lotteryCode: String
    var issueNumber: String
    var userRedBalls: [Int]
    var userBlueBalls: [Int]
    var won: Bool
    var prizeLevel: Int?
    var redMatched: Int
    var blueMatched: Int
    var checkedAt: Date
    var inputMethod: String

    init(lotteryCode: String, issueNumber: String,
         userRedBalls: [Int], userBlueBalls: [Int],
         result: PrizeResult, inputMethod: String) {
        self.lotteryCode = lotteryCode
        self.issueNumber = issueNumber
        self.userRedBalls = userRedBalls
        self.userBlueBalls = userBlueBalls
        self.won = result.won
        self.prizeLevel = result.prizeLevel
        self.redMatched = result.redMatched
        self.blueMatched = result.blueMatched
        self.checkedAt = Date()
        self.inputMethod = inputMethod
    }
}
