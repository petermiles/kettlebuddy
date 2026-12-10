// swift-tools-version:5.10
import PackageDescription

let package = Package(
    name: "KettlebellCoach",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(
            name: "KettlebellCoach",
            path: "Sources/KettlebellCoach",
            // The font ships inside the .app (Makefile copies it to Contents/Resources); see Theme.registerFonts.
            exclude: ["Resources"]
        )
    ]
)
