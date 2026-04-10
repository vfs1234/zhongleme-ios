import Foundation

struct ShuangSeQiu: LotteryType, Sendable {
    let code = "ssq"
    let displayName = "双色球"

    let numberPools: [NumberPool] = [
        NumberPool(name: "红球", color: .red, range: 1...33, pickCount: 6),
        NumberPool(name: "蓝球", color: .blue, range: 1...16, pickCount: 1),
    ]

    let prizeTiers: [PrizeTier] = [
        PrizeTier(level: 1, displayName: "一等奖", description: "6红+1蓝"),
        PrizeTier(level: 2, displayName: "二等奖", description: "6红+0蓝"),
        PrizeTier(level: 3, displayName: "三等奖", description: "5红+1蓝"),
        PrizeTier(level: 4, displayName: "四等奖", description: "5红+0蓝 或 4红+1蓝"),
        PrizeTier(level: 5, displayName: "五等奖", description: "4红+0蓝 或 3红+1蓝"),
        PrizeTier(level: 6, displayName: "六等奖", description: "2红+1蓝 或 1红+1蓝 或 0红+1蓝"),
    ]

    func checkPrize(userNumbers: [[Int]], winningNumbers: [[Int]]) -> PrizeResult {
        let userRed = Set(userNumbers[0])
        let winRed = Set(winningNumbers[0])
        let redMatch = userRed.intersection(winRed).count
        let blueMatch = userNumbers[1].first == winningNumbers[1].first ? 1 : 0

        let level: Int? = switch (redMatch, blueMatch) {
        case (6, 1): 1
        case (6, 0): 2
        case (5, 1): 3
        case (5, 0), (4, 1): 4
        case (4, 0), (3, 1): 5
        case (2, 1), (1, 1), (0, 1): 6
        default: nil
        }

        return PrizeResult(
            won: level != nil,
            prizeLevel: level,
            prizeTier: level.flatMap { l in prizeTiers.first { $0.level == l } },
            redMatched: redMatch,
            blueMatched: blueMatch
        )
    }

    func parseDraw(from json: [String: Any]) -> DrawData? {
        guard let code = json["code"] as? String,
              let redStr = json["red"] as? String,
              let blue = json["blue"] as? String,
              let dateStr = json["date"] as? String else { return nil }

        let reds = redStr.split(separator: ",").compactMap { Int($0.trimmingCharacters(in: .whitespaces)) }
        guard reds.count == 6, let blueNum = Int(blue.trimmingCharacters(in: .whitespaces)) else { return nil }

        return DrawData(
            lotteryCode: self.code,
            issueNumber: code,
            drawDate: dateStr,
            redBalls: reds,
            blueBalls: [blueNum]
        )
    }

    func parseOCR(_ result: OCRResult) -> [ParsedOCREntry] {
        NumberParser.parseShuangSeQiu(from: result)
    }
}
