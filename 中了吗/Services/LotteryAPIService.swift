import Foundation

enum LotteryError: LocalizedError {
    case networkError
    case parseError
    case invalidImage
    case ocrFailed

    var errorDescription: String? {
        switch self {
        case .networkError: "网络请求失败，请检查网络连接"
        case .parseError: "数据解析失败"
        case .invalidImage: "无效的图片"
        case .ocrFailed: "号码识别失败，请尝试手动输入"
        }
    }
}

actor LotteryAPIService {
    static let shared = LotteryAPIService()

    private let baseURL = "https://datachart.500.com/ssq/history/newinc/history.php"

    func fetchLatestDraws(for lottery: any LotteryType, count: Int = 5) async throws -> [DrawData] {
        var components = URLComponents(string: baseURL)!
        components.queryItems = [
            URLQueryItem(name: "limit", value: String(count)),
            URLQueryItem(name: "sort", value: "0"),
        ]

        var request = URLRequest(url: components.url!)
        request.setValue("Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X)", forHTTPHeaderField: "User-Agent")
        request.timeoutInterval = 15

        let (data, response) = try await URLSession.shared.data(for: request)

        guard let httpResponse = response as? HTTPURLResponse,
              httpResponse.statusCode == 200 else {
            throw LotteryError.networkError
        }

        guard let html = String(data: data, encoding: .utf8) ?? String(data: data, encoding: .ascii) else {
            throw LotteryError.parseError
        }

        return parseHTML(html, lottery: lottery)
    }

    /// 从 500.com HTML 中解析开奖数据
    /// 格式: <tr class="t_tr1"><td>期号</td><td class="t_cfont2">红1</td>...<td class="t_cfont4">蓝</td>...<td>日期</td></tr>
    private func parseHTML(_ html: String, lottery: any LotteryType) -> [DrawData] {
        // 匹配每一行开奖记录
        let rowPattern = #"<tr class="t_tr1">.*?</tr>"#
        guard let rowRegex = try? NSRegularExpression(pattern: rowPattern, options: .dotMatchesLineSeparators) else {
            return []
        }

        let range = NSRange(html.startIndex..., in: html)
        let matches = rowRegex.matches(in: html, range: range)

        return matches.compactMap { match -> DrawData? in
            guard let rowRange = Range(match.range, in: html) else { return nil }
            let row = String(html[rowRange])
            return parseRow(row, lottery: lottery)
        }
    }

    private func parseRow(_ row: String, lottery: any LotteryType) -> DrawData? {
        // 先移除 HTML 注释（如 <!--<td>2</td>-->）
        let cleanRow = row.replacingOccurrences(of: #"<!--.*?-->"#, with: "", options: .regularExpression)

        // 提取所有 <td> 内容
        let cellPattern = #"<td[^>]*>(.*?)</td>"#
        guard let cellRegex = try? NSRegularExpression(pattern: cellPattern) else { return nil }

        let range = NSRange(cleanRow.startIndex..., in: cleanRow)
        let cellMatches = cellRegex.matches(in: cleanRow, range: range)

        let cells: [String] = cellMatches.compactMap { match in
            guard match.numberOfRanges >= 2,
                  let contentRange = Range(match.range(at: 1), in: cleanRow) else { return nil }
            var text = String(cleanRow[contentRange])
            text = text.replacingOccurrences(of: #"<[^>]+>"#, with: "", options: .regularExpression)
            text = text.replacingOccurrences(of: "&nbsp;", with: "")
            return text.trimmingCharacters(in: .whitespaces)
        }

        // 500.com 格式: [期号, 红1, 红2, 红3, 红4, 红5, 红6, 蓝, 快乐星期天, 奖池, 一等注数, 一等奖金, 二等注数, 二等奖金, 总投注, 日期]
        guard cells.count >= 16 else { return nil }

        let issueNumber = cells[0]
        let reds = (1...6).compactMap { Int(cells[$0]) }
        guard reds.count == 6, let blue = Int(cells[7]) else { return nil }
        let drawDate = cells[15]

        return DrawData(
            lotteryCode: lottery.code,
            issueNumber: issueNumber,
            drawDate: drawDate,
            redBalls: reds,
            blueBalls: [blue]
        )
    }
}
