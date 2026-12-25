import AppKit
import ImageIO

// App Store 6.9インチ必須サイズ。撮影する画面も同じ大きさ。
let canvas = NSSize(width: 1320, height: 2868)
let panelWidth = 1230.0
let panelScale = panelWidth / canvas.width
let panelRadius = 90.0

/// 撮影した画面から切り出す範囲。上端からのピクセルで指定する。
/// 時計・下のメニュー・途中で切れる行が入らない位置を選んでいる。画面のレイアウトを変えたら見直す。
struct Crop {
    let file: String
    let top: Double
    let bottom: Double

    var height: Double { bottom - top }
}

struct Copy {
    let title: String
    let subtitle: String
}

struct Shot {
    let output: String
    let ja: Copy
    let en: Copy
    /// 上から順に積む。後のものを前面に重ねる。
    let crops: [Crop]
    let top: NSColor
    let bottom: NSColor
    let text: NSColor
}

func rgb(_ hex: Int) -> NSColor {
    NSColor(
        srgbRed: Double(hex >> 16 & 0xFF) / 255,
        green: Double(hex >> 8 & 0xFF) / 255,
        blue: Double(hex & 0xFF) / 255,
        alpha: 1
    )
}

/// iOS の systemGroupedBackground（ライト）。切り出した画面の余白とつなげる。
let screenBackground = rgb(0xF2F2F7)

// 一覧で隣り合っても見分けがつくよう、背景を1枚ずつ変える。1枚目はアプリのライトの AccentColor が起点。
let shots = [
    Shot(
        output: "01-stats",
        ja: Copy(title: "打率も防御率も\n自動で計算", subtitle: "選手ごとの成績をまとめて集計"),
        en: Copy(title: "AVG and ERA,\ncalculated", subtitle: "Every player's stats, totaled for you"),
        crops: [
            Crop(file: "03-stats", top: 480, bottom: 2026),
            Crop(file: "05-stats-pitching", top: 480, bottom: 1145),
        ],
        top: rgb(0x057538), bottom: rgb(0x02381B), text: .white
    ),
    Shot(
        output: "02-plate-input",
        ja: Copy(title: "打席は結果を\n選ぶだけ", subtitle: "単打も三振も、ボタンで記録"),
        en: Copy(title: "Just tap\nthe result", subtitle: "Singles, strikeouts, and more"),
        crops: [Crop(file: "04-plate-input", top: 150, bottom: 2200)],
        top: rgb(0xFFF6DC), bottom: rgb(0xF6DE9C), text: rgb(0x02381B)
    ),
    Shot(
        output: "03-home",
        ja: Copy(title: "試合のスコアも\n残せる", subtitle: "イニングごとの得点と勝敗を記録"),
        en: Copy(title: "Save every\ngame score", subtitle: "Runs by inning, wins, and losses"),
        crops: [Crop(file: "01-home", top: 150, bottom: 2485)],
        top: rgb(0x0E2A1C), bottom: rgb(0x06140D), text: .white
    ),
    Shot(
        output: "04-calendar",
        ja: Copy(title: "いつの試合も\nすぐ見つかる", subtitle: "カレンダーの日付を選ぶだけ"),
        en: Copy(title: "Find any game\nby date", subtitle: "Just pick a day on the calendar"),
        crops: [Crop(file: "02-record", top: 150, bottom: 2440)],
        top: rgb(0xC4622D), bottom: rgb(0x8E3F17), text: .white
    ),
]

enum ComposeError: Error, CustomStringConvertible {
    case usage
    case unreadable(String)
    case unexpectedSize(String)
    case textTooWide(String)
    case renderFailed(String)

    var description: String {
        switch self {
        case .usage: "usage: compose-screenshots <srcDir> <outDir> <ja|en>"
        case let .unreadable(path): "画像を読めない: \(path)"
        case let .unexpectedSize(path): "1320×2868 の画面ではない: \(path)"
        case let .textTooWide(text): "文字が画像の幅に収まらない: \(text)"
        case let .renderFailed(path): "書き出せない: \(path)"
        }
    }
}

func loadScreen(_ path: String) throws -> CGImage {
    guard let source = CGImageSourceCreateWithURL(URL(fileURLWithPath: path) as CFURL, nil),
          let image = CGImageSourceCreateImageAtIndex(source, 0, nil)
    else { throw ComposeError.unreadable(path) }
    guard image.width == Int(canvas.width), image.height == Int(canvas.height) else {
        throw ComposeError.unexpectedSize(path)
    }
    return image
}

func drawText(_ text: String, size: Double, weight: NSFont.Weight, color: NSColor, top: Double) throws {
    let sideMargin = 40.0
    let paragraph = NSMutableParagraphStyle()
    paragraph.alignment = .center
    paragraph.lineSpacing = 6
    let string = NSAttributedString(string: text, attributes: [
        .font: NSFont.systemFont(ofSize: size, weight: weight),
        .foregroundColor: color,
        .paragraphStyle: paragraph,
    ])
    // 幅を超えると黙って折り返し、下の画面に重なる。
    let measured = string.size()
    let width = canvas.width - sideMargin * 2
    guard measured.width <= width else { throw ComposeError.textTooWide(text) }
    string.draw(
        with: NSRect(x: sideMargin, y: canvas.height - top - measured.height, width: width, height: measured.height),
        options: [.usesLineFragmentOrigin]
    )
}

func drawPanel(_ screen: CGImage, crop: Crop, top: Double, extraHeight: Double, in context: CGContext) throws {
    let imageHeight = crop.height * panelScale
    let height = imageHeight + extraHeight
    let frame = NSRect(x: (canvas.width - panelWidth) / 2, y: canvas.height - top - height, width: panelWidth, height: height)
    let path = NSBezierPath(roundedRect: frame, xRadius: panelRadius, yRadius: panelRadius)

    context.saveGState()
    context.setShadow(
        offset: CGSize(width: 0, height: -14), blur: 50, color: NSColor.black.withAlphaComponent(0.4).cgColor
    )
    screenBackground.setFill()
    path.fill()
    context.restoreGState()

    let source = CGRect(x: 0, y: crop.top, width: canvas.width, height: crop.height)
    guard let cropped = screen.cropping(to: source) else { throw ComposeError.renderFailed(crop.file) }
    context.saveGState()
    path.addClip()
    context.draw(cropped, in: CGRect(x: frame.minX, y: frame.maxY - imageHeight, width: panelWidth, height: imageHeight))
    context.restoreGState()
}

func compose(_ shot: Shot, copy: Copy, sourceDir: String, in context: CGContext) throws {
    let panelTop = 700.0

    NSGradient(starting: shot.top, ending: shot.bottom)?.draw(in: NSRect(origin: .zero, size: canvas), angle: -90)
    try drawText(copy.title, size: 164, weight: .heavy, color: shot.text, top: 110)
    try drawText(copy.subtitle, size: 62, weight: .semibold, color: shot.text.withAlphaComponent(0.85), top: 570)

    var top = panelTop
    for (index, crop) in shot.crops.enumerated() {
        let screen = try loadScreen("\(sourceDir)/\(crop.file).png")
        let isLast = index == shot.crops.count - 1
        // 最後の画面は画像の下端まで伸ばす。その前の画面は、重ねる画面の角の後ろに隙間が見えないよう少し長くする。
        let gapToBottom = isLast ? max(0, canvas.height - top - crop.height * panelScale) : 0
        try drawPanel(screen, crop: crop, top: top, extraHeight: gapToBottom + panelRadius * 2, in: context)
        top += crop.height * panelScale
    }
}

func write(_ image: CGImage, to path: String) throws {
    guard let destination = CGImageDestinationCreateWithURL(
        URL(fileURLWithPath: path) as CFURL, "public.png" as CFString, 1, nil
    ) else { throw ComposeError.renderFailed(path) }
    // 画像自体は不透明だが、ImageIO は既定で RGBA として書き出し、App Store Connect に拒否される。
    CGImageDestinationAddImage(destination, image, [kCGImagePropertyHasAlpha: false] as CFDictionary)
    guard CGImageDestinationFinalize(destination) else { throw ComposeError.renderFailed(path) }
}

func run() throws {
    let arguments = CommandLine.arguments
    guard arguments.count == 4, ["ja", "en"].contains(arguments[3]) else { throw ComposeError.usage }
    let (sourceDir, outputDir, language) = (arguments[1], arguments[2], arguments[3])

    for shot in shots {
        let path = "\(outputDir)/\(shot.output).png"
        guard let colorSpace = CGColorSpace(name: CGColorSpace.sRGB),
              let context = CGContext(
                  data: nil, width: Int(canvas.width), height: Int(canvas.height),
                  bitsPerComponent: 8, bytesPerRow: 0, space: colorSpace,
                  bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
              )
        else { throw ComposeError.renderFailed(path) }
        context.interpolationQuality = .high
        NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: false)

        try compose(shot, copy: language == "ja" ? shot.ja : shot.en, sourceDir: sourceDir, in: context)
        guard let image = context.makeImage() else { throw ComposeError.renderFailed(path) }
        try write(image, to: path)
        print("wrote \(path)")
    }
}

do {
    try run()
} catch {
    FileHandle.standardError.write(Data("\(error)\n".utf8))
    exit(1)
}
