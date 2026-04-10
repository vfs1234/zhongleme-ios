# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project

**中了吗** ("Did I Win?") — a SwiftUI iOS app that checks Chinese lottery tickets against the latest winning numbers. Users scan a ticket (camera/photo → Vision OCR) or manually pick numbers, then the app compares against draws fetched from 500.com.

- Language/UI: Swift 5.0, SwiftUI, SwiftData, Vision framework
- Deployment target: iOS 26.4+
- Bundle ID: `com.rafas.---`
- Default actor isolation: `SWIFT_DEFAULT_ACTOR_ISOLATION = MainActor` — types are main-actor-isolated unless marked `actor`, `nonisolated`, or `Sendable`
- No test target, no linter configured
- Source root uses Chinese folder/target names (`中了吗/`). When scripting, quote paths.

## Build / Run

Open in Xcode: `open 中了吗.xcodeproj`

Command-line build (Debug, simulator):

```bash
xcodebuild -project "中了吗.xcodeproj" -scheme "中了吗" -configuration Debug -destination 'generic/platform=iOS Simulator' build
```

The Xcode project uses `PBXFileSystemSynchronizedRootGroup` — new Swift files added under `中了吗/` are picked up automatically, no `project.pbxproj` edit needed.

## Architecture

### Lottery abstraction (designed for extension)

`Models/LotteryType.swift` defines a `LotteryType` protocol that encapsulates everything game-specific: number pools, prize tiers, API JSON parsing, OCR line parsing, and prize checking. `ShuangSeQiu` (双色球: 6 reds from 1–33 + 1 blue from 1–16) is the only concrete implementation today, but views and services operate on `any LotteryType` so adding a new game (e.g., 大乐透) means writing one struct — not touching the UI layer.

Numbers flow through the system as `[[Int]]` where the outer array indexes the `numberPools` for that lottery (e.g., `[redBalls, blueBalls]` for SSQ). Multi-ticket scans become `[[[Int]]]`.

### Data layer (SwiftData)

Two `@Model` classes live in `Models/`:

- `LotteryDraw` — cached winning numbers keyed by `lotteryCode`/`issueNumber`. Acts as a local fallback when the network fetch fails (see `HomeView.loadLatestDraw`).
- `ScanRecord` — one row per checked entry. A multi-ticket OCR scan produces multiple `ScanRecord` inserts.

The container is set up in `___App.swift` with both schemas; views use `@Environment(\.modelContext)` and `@Query`.

### Services (all actors)

- `LotteryAPIService` — fetches from `datachart.500.com/ssq/history/newinc/history.php` and **scrapes HTML via regex** (`<tr class="t_tr1">...</tr>`). The cell index layout is hard-coded (cells[0]=issue, cells[1..6]=reds, cells[7]=blue, cells[15]=date). If 500.com changes their page, `parseRow` breaks — that's the failure mode to check first when draws stop loading.
- `OCRService` — wraps Apple's modern `RecognizeTextRequest` (not the older `VNRecognizeTextRequest`). Returns `OCRResult` with both grouped line text **and** per-item bounding boxes + row indices, which `OCRDebugView` uses to overlay colored boxes on the source image. Row grouping uses a dynamic threshold (`medianHeight * 0.6`) over Vision's bottom-origin normalized coordinates.
- `NumberParser` — OCR text → ticket entries. Uses a **two-stage strategy** specifically because lottery tickets print numbers in ways that break naive regex:
  1. Line-by-line: find rows with 7+ two-digit numbers, try a sliding window for a valid 6-red+1-blue match. Falls back to a "lenient" pass (≥5 unique reds in range) so the user sees raw OCR output they can correct instead of a silent failure.
  2. Bulk fallback: if line parsing yields fewer than 2 entries, re-scrape all "ball-like" digits from the whole image and group by 7s.
  - `preprocessLine` splits specific ambiguities OCR commonly produces: hyphen joins (`26-` → `26 -`) and 4-digit runs that are really two balls (`0104` → `01 04`).

### View layer

`HomeView` is the root (set in `___App.swift`). The main flows:

- **Scan**: `HomeView` → `ScanView` → `OCRService` + `NumberParser` → editable `recognizedView` → `ResultView`. `ScanView` lets the user tap any ball outlined orange (out-of-range) to manually correct it via an alert text field before confirming — this is the bridge when OCR returns lenient-match garbage.
- **Manual**: `HomeView` → `ManualInputView` (uses `NumberGridView` for selection) → `ResultView`.
- **History**: `HistoryView` uses `@Query(sort: \ScanRecord.checkedAt, order: .reverse)`.
- **Debug**: Both success and failure paths in `ScanView` expose a "查看识别详情" link to `OCRDebugView`, which renders Vision bounding boxes color-coded by detected row. Useful when `NumberParser` produces surprising results.

Both `ScanView` and `ManualInputView` require `latestDraw != nil` before enabling their action buttons — all prize checking is relative to the most recently fetched draw, not per-issue lookup.

### Coordinate conversion gotcha

Vision returns bounding boxes in a **bottom-left-origin, normalized** coordinate space. `OCRDebugView.visionRectToView` converts to SwiftUI's top-left-origin pixel space. Any new code that overlays on OCR results needs the same conversion.
