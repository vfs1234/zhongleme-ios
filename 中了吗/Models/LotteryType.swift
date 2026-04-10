import Foundation

/// 彩票类型协议 - 所有彩票游戏的扩展基础
protocol LotteryType: Sendable {
    var code: String { get }
    var displayName: String { get }
    var numberPools: [NumberPool] { get }
    var prizeTiers: [PrizeTier] { get }

    func parseDraw(from json: [String: Any]) -> DrawData?
    func parseOCR(_ result: OCRResult) -> [ParsedOCREntry]
    func checkPrize(userNumbers: [[Int]], winningNumbers: [[Int]]) -> PrizeResult
}

/// OCR 解析结果的单注条目：号码 + 来源行号（用于在 UI 中裁剪原图对应区域）
struct ParsedOCREntry: Sendable {
    var numbers: [[Int]]   // 与 numberPools 对齐，例如 SSQ: [reds, [blue]]
    let rowIndex: Int?     // 来源 OCR 行号；nil 表示无法定位到具体行
}



/// 号码池配置（如"红球 1-33 选6"）
struct NumberPool: Hashable, Sendable {
    let name: String
    let color: BallColor
    let range: ClosedRange<Int>
    let pickCount: Int
}

enum BallColor: String, Hashable, Sendable {
    case red, blue
}

/// 奖级定义
struct PrizeTier: Hashable, Identifiable, Sendable {
    var id: Int { level }
    let level: Int
    let displayName: String
    let description: String
}

/// 验奖结果
struct PrizeResult: Sendable {
    let won: Bool
    let prizeLevel: Int?
    let prizeTier: PrizeTier?
    let redMatched: Int
    let blueMatched: Int
}

/// API 解析中间数据
struct DrawData: Sendable {
    let lotteryCode: String
    let issueNumber: String
    let drawDate: String
    let redBalls: [Int]
    let blueBalls: [Int]
}
