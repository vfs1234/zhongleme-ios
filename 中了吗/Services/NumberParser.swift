import Foundation

enum NumberParser {

    /// Vision 通常能稳定识别出这几个圈码,我们把它们当作"每注"的权威标记
    private static let circledMarkerSet: Set<Character> = [
        "①", "②", "③", "④", "⑤", "⑥", "⑦", "⑧", "⑨", "⑩",
    ]

    /// 从 OCR 结果中解析双色球号码（支持多注）
    /// 优先使用 ①②③… 圈码作为"每注"的权威信号——每个圈码都代表 1 注,
    /// 即使号码区域 OCR 失败,也会生成一个 stub 条目,由用户在 UI 上点击修正
    static func parseShuangSeQiu(from result: OCRResult) -> [ParsedOCREntry] {
        let processedLines = result.lines.map { preprocessLine($0) }

        var itemsByRow: [Int: [OCRItem]] = [:]
        for item in result.items {
            itemsByRow[item.rowIndex, default: []].append(item)
        }

        let markerRows = findCircledMarkerRows(in: processedLines)

        if !markerRows.isEmpty {
            return parseWithMarkers(
                markerRows: markerRows,
                processedLines: processedLines,
                itemsByRow: itemsByRow
            )
        }

        // 没识别到圈码——回退到通用的多 Pass 解析
        return parseWithoutMarkers(
            processedLines: processedLines,
            itemsByRow: itemsByRow
        )
    }

    // MARK: - Marker 模式

    /// 用圈码作为每注的权威入口:每一个 ①/②/… 对应一注
    /// - 单圈码行: 主候选 → Vision 次候选 → stub
    /// - 多圈码行(两注被 OCR 合并到同一行): 按圈码位置切段, 每段独立解析
    /// - 任何解析失败的情况都生成 stub 占位条目, 确保"注数"与圈码数严格一致
    private static func parseWithMarkers(
        markerRows: [Int],
        processedLines: [String],
        itemsByRow: [Int: [OCRItem]]
    ) -> [ParsedOCREntry] {
        var entries: [ParsedOCREntry] = []

        for row in markerRows {
            let line = processedLines[row]
            let segments = splitByCircledMarkers(line)

            if segments.count <= 1 {
                if let numbers = parseMarkerRow(
                    line: line, row: row,
                    processedLines: processedLines,
                    items: itemsByRow[row] ?? []
                ) {
                    entries.append(ParsedOCREntry(numbers: numbers, rowIndex: row))
                } else {
                    entries.append(stubEntry(from: line, rowIndex: row))
                }
            } else {
                for segment in segments {
                    if let numbers = parseSingleLine(
                        segment, lineIndex: row, allLines: processedLines,
                        allowCrossLineBlue: false
                    ) {
                        entries.append(ParsedOCREntry(numbers: numbers, rowIndex: row))
                    } else {
                        entries.append(stubEntry(from: segment, rowIndex: row))
                    }
                }
            }
        }

        return entries
    }

    /// 单圈码行:先主候选, 失败再用 Vision 次候选尝试所有变体
    private static func parseMarkerRow(
        line: String,
        row: Int,
        processedLines: [String],
        items: [OCRItem]
    ) -> [[Int]]? {
        if let numbers = parseSingleLine(
            line, lineIndex: row, allLines: processedLines,
            allowCrossLineBlue: false
        ) {
            return numbers
        }
        for altLine in alternateLines(from: items) {
            let processed = preprocessLine(altLine)
            if let numbers = parseSingleLine(
                processed, lineIndex: row, allLines: processedLines,
                allowCrossLineBlue: false
            ) {
                return numbers
            }
        }
        return nil
    }

    /// 找到所有带 ①/②/… 的行号, 按出现顺序(即视觉从上到下)返回
    private static func findCircledMarkerRows(in lines: [String]) -> [Int] {
        var rows: [Int] = []
        for (i, line) in lines.enumerated() {
            if line.contains(where: { circledMarkerSet.contains($0) }) {
                rows.append(i)
            }
        }
        return rows
    }

    /// 按圈码位置把一行切成多段, 每段以它自己的圈码开头
    /// 第一个圈码之前的内容(偶尔出现的串号/序号等)会被丢弃
    private static func splitByCircledMarkers(_ line: String) -> [String] {
        var segments: [String] = []
        var segmentStart: String.Index? = nil
        var idx = line.startIndex
        while idx < line.endIndex {
            if circledMarkerSet.contains(line[idx]) {
                if let start = segmentStart {
                    let s = String(line[start..<idx]).trimmingCharacters(in: .whitespaces)
                    if !s.isEmpty { segments.append(s) }
                }
                segmentStart = idx
            }
            idx = line.index(after: idx)
        }
        if let start = segmentStart {
            let s = String(line[start..<line.endIndex]).trimmingCharacters(in: .whitespaces)
            if !s.isEmpty { segments.append(s) }
        }
        return segments
    }

    /// 把一段里能找到的两位数字原样塞进一个"占位条目":至多 6 红 + 1 蓝,缺的补 0
    /// 0 与任何超范围号码都会在 UI 上画成橙色圈, 让用户一眼看到并点击修正
    private static func stubEntry(from line: String, rowIndex: Int) -> ParsedOCREntry {
        let numbers = extractTwoDigitNumbers(from: line)

        var reds: [Int] = []
        var seen = Set<Int>()
        var blue = 0

        for n in numbers {
            if reds.count < 6 {
                if !seen.contains(n) {
                    seen.insert(n)
                    reds.append(n)
                }
            } else if blue == 0 {
                blue = n
                break
            }
        }

        while reds.count < 6 { reds.append(0) }

        return ParsedOCREntry(numbers: [reds, [blue]], rowIndex: rowIndex)
    }

    // MARK: - 无 marker 回退模式(原 Pass A/B/C/D)

    private static func parseWithoutMarkers(
        processedLines: [String],
        itemsByRow: [Int: [OCRItem]]
    ) -> [ParsedOCREntry] {
        var entriesByRow: [Int: [[Int]]] = [:]
        var partialRedsByRow: [Int: [Int]] = [:]

        // Pass A: 主候选逐行解析(剔除票面元数据行)
        for (i, line) in processedLines.enumerated() {
            if looksLikeMetadataLine(line) { continue }
            if let entry = parseSingleLine(line, lineIndex: i, allLines: processedLines) {
                entriesByRow[i] = entry
                continue
            }
            capturePartialReds(from: line, row: i, into: &partialRedsByRow)
        }

        // Pass B: 对失败行尝试 Vision 次候选
        for i in 0..<processedLines.count {
            if entriesByRow[i] != nil { continue }
            if looksLikeMetadataLine(processedLines[i]) { continue }
            guard let items = itemsByRow[i], !items.isEmpty else { continue }

            for altLine in alternateLines(from: items) {
                let processed = preprocessLine(altLine)
                if let entry = parseSingleLine(processed, lineIndex: i, allLines: processedLines) {
                    entriesByRow[i] = entry
                    partialRedsByRow.removeValue(forKey: i)
                    break
                }
                capturePartialReds(from: processed, row: i, into: &partialRedsByRow)
            }
        }

        // Pass C: 跨行蓝球推断(众数)
        if !partialRedsByRow.isEmpty, !entriesByRow.isEmpty {
            let blues = entriesByRow.values.compactMap { $0.count >= 2 ? $0[1].first : nil }
            if let modalBlue = mostFrequent(blues, minCount: 2) {
                for (row, reds) in partialRedsByRow where entriesByRow[row] == nil {
                    entriesByRow[row] = [reds, [modalBlue]]
                }
            }
        }

        var entries: [ParsedOCREntry] = entriesByRow.keys.sorted().compactMap { row in
            guard let numbers = entriesByRow[row] else { return nil }
            return ParsedOCREntry(numbers: numbers, rowIndex: row)
        }

        // Pass D: 极端情况才走 bulk 回退
        if entries.count < 2 {
            let fallback = parseBulk(processedLines)
            if fallback.count > entries.count {
                entries = fallback
            }
        }

        return entries
    }

    // MARK: - 单行解析

    /// 单行解析
    /// - allowCrossLineBlue: 当恰好是 6 个合法红球时,是否允许从下一行借用蓝球
    ///   marker 模式下应设为 false——下一行大概率是另一注, 借用会串号
    private static func parseSingleLine(
        _ line: String, lineIndex: Int, allLines: [String],
        allowCrossLineBlue: Bool = true
    ) -> [[Int]]? {
        let numbers = extractTwoDigitNumbers(from: line)

        if numbers.count >= 7 {
            if let entry = findSSQEntry(in: numbers) {
                return entry
            }
        }

        if allowCrossLineBlue, numbers.count == 6 {
            let redsValid = Set(numbers).count == 6
                && numbers.allSatisfy { (1...33).contains($0) }
            if redsValid, lineIndex + 1 < allLines.count {
                let nextNumbers = extractTwoDigitNumbers(from: allLines[lineIndex + 1])
                if nextNumbers.count < 6,
                   let first = nextNumbers.first,
                   (1...16).contains(first) {
                    return [numbers.sorted(), [first]]
                }
            }
        }

        return nil
    }

    /// 记录行里"疑似 6 个合法红球但整体失败"的情况, 给跨行蓝球推断兜底
    private static func capturePartialReds(
        from line: String, row: Int, into partialReds: inout [Int: [Int]]
    ) {
        if partialReds[row] != nil { return }
        let numbers = extractTwoDigitNumbers(from: line)

        if numbers.count == 6 {
            let valid = Set(numbers).count == 6
                && numbers.allSatisfy { (1...33).contains($0) }
            if valid {
                partialReds[row] = numbers.sorted()
                return
            }
        }

        if numbers.count >= 7 {
            var seen = Set<Int>()
            var unique: [Int] = []
            for n in numbers where (1...33).contains(n) && !seen.contains(n) {
                seen.insert(n)
                unique.append(n)
            }
            if unique.count >= 6 {
                partialReds[row] = Array(unique.prefix(6)).sorted()
            }
        }
    }

    // MARK: - 次候选 & 辅助

    /// 基于 items 生成"一次只换一个位置的次候选"的所有行文本
    /// 对 8 个 token、每个最多 3 候选的行, 最多产出 16 个变体
    private static func alternateLines(from items: [OCRItem]) -> [String] {
        let primary = items.map(\.text)
        var alts: [String] = []
        for i in items.indices where items[i].candidates.count > 1 {
            for altIdx in 1..<items[i].candidates.count {
                var variant = primary
                variant[i] = items[i].candidates[altIdx]
                alts.append(variant.joined(separator: " "))
            }
        }
        return alts
    }

    /// 众数(要求 count ≥ minCount 才返回, 否则视为无足够共识)
    private static func mostFrequent(_ values: [Int], minCount: Int) -> Int? {
        guard !values.isEmpty else { return nil }
        var counts: [Int: Int] = [:]
        for v in values { counts[v, default: 0] += 1 }
        guard let best = counts.max(by: { $0.value < $1.value }) else { return nil }
        return best.value >= minCount ? best.key : nil
    }

    // MARK: - 回退

    /// 回退策略:逐行宽松尝试, 不跨行拼接, 保留行号便于裁剪原图
    private static func parseBulk(_ lines: [String]) -> [ParsedOCREntry] {
        var entries: [ParsedOCREntry] = []
        for (i, line) in lines.enumerated() {
            if looksLikeMetadataLine(line) { continue }
            let numbers = extractTwoDigitNumbers(from: line)
            if numbers.count >= 7, let entry = findSSQEntry(in: numbers) {
                entries.append(ParsedOCREntry(numbers: entry, rowIndex: i))
            }
        }
        return entries
    }

    // MARK: - 票面元数据识别

    /// 识别票面"非投注行"——日期/时间、票号、表头/底栏关键字
    /// 这类行里的"两位数字"是票号/期号/时间, 不应当作球号使用
    /// 仅在无 marker 的回退模式里生效
    private static func looksLikeMetadataLine(_ line: String) -> Bool {
        if line.range(of: #"20\d\d[\/\-\.]\d\d[\/\-\.]\d\d"#, options: .regularExpression) != nil {
            return true
        }
        if line.range(of: #"\d{2}:\d{2}:\d{2}"#, options: .regularExpression) != nil {
            return true
        }
        if line.range(of: #"(?<!\d)\d{6,}(?!\d)"#, options: .regularExpression) != nil {
            return true
        }
        let keywords = [
            "销票", "期号", "投注时间", "兑奖", "彩票", "销售", "网点", "下期", "双色球",
        ]
        return keywords.contains(where: { line.contains($0) })
    }

    // MARK: - 预处理 & 提取

    /// 预处理 OCR 行文本
    private static func preprocessLine(_ line: String) -> String {
        var result = line

        // 处理破折号粘连: "26-" → "26 -", "-05" → "- 05"
        result = result.replacingOccurrences(
            of: #"(\d)-"#, with: "$1 -", options: .regularExpression)
        result = result.replacingOccurrences(
            of: #"-(\d)"#, with: "- $1", options: .regularExpression)

        // 拆分连写的数字: "0104" → "01 04", 循环到稳定以应对 6+ 位粘连
        var prev = ""
        while prev != result {
            prev = result
            result = result.replacingOccurrences(
                of: #"(?<!\d)(0[1-9]|[1-2]\d|3[0-3])(0[1-9]|[1-2]\d|3[0-3])(?!\d)"#,
                with: "$1 $2", options: .regularExpression)
        }

        return result
    }

    /// 在一组数字中寻找有效的双色球号码组合(6红+1蓝)
    /// 先严格匹配, 再宽松匹配(允许 1 个超范围)保留原始结果让用户手动修正
    private static func findSSQEntry(in numbers: [Int]) -> [[Int]]? {
        guard numbers.count >= 7 else { return nil }

        // 第一轮: 严格匹配
        for start in 0...(numbers.count - 7) {
            let candidate = Array(numbers[start..<start + 7])
            let reds = Array(candidate[0..<6])
            let blue = candidate[6]

            let redsValid = Set(reds).count == 6
                && reds.allSatisfy { (1...33).contains($0) }
            let blueValid = (1...16).contains(blue)

            if redsValid && blueValid {
                return [reds.sorted(), [blue]]
            }
        }

        // 第二轮: 宽松匹配(允许红球中最多 1 个超范围, 蓝球可以超范围)
        for start in 0...(numbers.count - 7) {
            let candidate = Array(numbers[start..<start + 7])
            let reds = Array(candidate[0..<6])
            let blue = candidate[6]

            let redsInRange = reds.filter { (1...33).contains($0) }.count
            let uniqueReds = Set(reds).count

            if uniqueReds >= 5 && redsInRange >= 5 {
                return [reds.sorted(), [blue]]
            }
        }

        return nil
    }

    /// 提取文本中所有独立的两位数字
    private static func extractTwoDigitNumbers(from text: String) -> [Int] {
        let pattern = #"(?<!\d)(\d{2})(?!\d)"#
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return [] }
        let range = NSRange(text.startIndex..., in: text)
        return regex.matches(in: text, range: range).compactMap { match in
            guard let r = Range(match.range(at: 1), in: text) else { return nil }
            return Int(text[r])
        }
    }
}
