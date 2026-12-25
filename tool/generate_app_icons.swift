import Foundation

let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
let source = root.appendingPathComponent("assets/icon.png")
let cropSize = 736
let cropTop = 230
let temporaryDirectory = FileManager.default.temporaryDirectory
  .appendingPathComponent("book-shelf-icon-\(UUID().uuidString)", isDirectory: true)
let squareSource = temporaryDirectory.appendingPathComponent("icon-square.png")

guard FileManager.default.fileExists(atPath: source.path) else {
  throw NSError(
    domain: "BookShelfIcon",
    code: 1,
    userInfo: [NSLocalizedDescriptionKey: "Missing supplied artwork: \(source.path)"]
  )
}

try FileManager.default.createDirectory(
  at: temporaryDirectory,
  withIntermediateDirectories: true
)
defer {
  try? FileManager.default.removeItem(at: temporaryDirectory)
}

func runSips(_ arguments: [String]) throws {
  let process = Process()
  process.executableURL = URL(fileURLWithPath: "/usr/bin/sips")
  process.arguments = arguments
  try process.run()
  process.waitUntilExit()
  guard process.terminationStatus == 0 else {
    throw NSError(
      domain: "BookShelfIcon",
      code: Int(process.terminationStatus),
      userInfo: [NSLocalizedDescriptionKey: "sips failed: \(arguments.joined(separator: " "))"]
    )
  }
}

try runSips([
  "--cropToHeightWidth", "\(cropSize)", "\(cropSize)",
  "--cropOffset", "\(cropTop)", "0",
  source.path,
  "--out", squareSource.path,
])

func writeIcon(size: Int, to destination: URL) throws {
  try FileManager.default.createDirectory(
    at: destination.deletingLastPathComponent(),
    withIntermediateDirectories: true
  )
  try runSips([
    "--resampleHeightWidth", "\(size)", "\(size)",
    squareSource.path,
    "--out", destination.path,
  ])
}

try writeIcon(size: 512, to: root.appendingPathComponent("assets/book_shelf_icon.png"))

let iosSizes: [(String, Int)] = [
  ("Icon-App-20x20@1x.png", 20),
  ("Icon-App-20x20@2x.png", 40),
  ("Icon-App-20x20@3x.png", 60),
  ("Icon-App-29x29@1x.png", 29),
  ("Icon-App-29x29@2x.png", 58),
  ("Icon-App-29x29@3x.png", 87),
  ("Icon-App-40x40@2x.png", 80),
  ("Icon-App-40x40@3x.png", 120),
  ("Icon-App-60x60@2x.png", 120),
  ("Icon-App-60x60@3x.png", 180),
  ("Icon-App-76x76@1x.png", 76),
  ("Icon-App-76x76@2x.png", 152),
  ("Icon-App-83.5x83.5@2x.png", 167),
  ("Icon-App-1024x1024@1x.png", 1024),
]
for (name, size) in iosSizes {
  try writeIcon(
    size: size,
    to: root.appendingPathComponent("ios/Runner/Assets.xcassets/AppIcon.appiconset/\(name)")
  )
}

let macSizes: [(String, Int)] = [
  ("app_icon_16.png", 16),
  ("app_icon_32.png", 32),
  ("app_icon_64.png", 64),
  ("app_icon_128.png", 128),
  ("app_icon_256.png", 256),
  ("app_icon_512.png", 512),
  ("app_icon_1024.png", 1024),
]
for (name, size) in macSizes {
  try writeIcon(
    size: size,
    to: root.appendingPathComponent("macos/Runner/Assets.xcassets/AppIcon.appiconset/\(name)")
  )
}

let androidSizes: [(String, Int)] = [
  ("mipmap-mdpi", 48),
  ("mipmap-hdpi", 72),
  ("mipmap-xhdpi", 96),
  ("mipmap-xxhdpi", 144),
  ("mipmap-xxxhdpi", 192),
]
for (folder, size) in androidSizes {
  try writeIcon(
    size: size,
    to: root.appendingPathComponent("android/app/src/main/res/\(folder)/ic_launcher.png")
  )
}

let androidAdaptiveSizes: [(String, Int)] = [
  ("mipmap-mdpi", 108),
  ("mipmap-hdpi", 162),
  ("mipmap-xhdpi", 216),
  ("mipmap-xxhdpi", 324),
  ("mipmap-xxxhdpi", 432),
]
for (folder, size) in androidAdaptiveSizes {
  try writeIcon(
    size: size,
    to: root.appendingPathComponent("android/app/src/main/res/\(folder)/ic_launcher_background.png")
  )
}
