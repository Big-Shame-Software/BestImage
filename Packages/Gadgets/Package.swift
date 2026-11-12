// swift-tools-version: 6.0
import PackageDescription

/// Big Shame Software gadgets: small background tools any BSS app can drop in.
///
/// - `BSSImageOptimizer` reads any image macOS can open (HEIC, RAW, JPEG XL, WebP, TIFF…) and writes
///   the smallest plain JPEG or PNG that still passes a perceptual quality check against the original.
/// - `bss-optimize` is the same thing from the command line.
// macOS 15 is the floor: Vision's aesthetics score (used by the optimizer's Vision check) arrived in macOS 15,
// and BestImage still supports it.
let package = Package(
    name: "Gadgets",
    platforms: [.macOS("15.0")],
    products: [
        .library(name: "BSSImageOptimizer", targets: ["BSSImageOptimizer"]),
        .executable(name: "bss-optimize", targets: ["bss-optimize"]),
    ],
    targets: [
        // Resources: the gadget's pixel icon (Art/make-icon.py draws it).
        .target(name: "BSSImageOptimizer", resources: [.copy("Resources")], linkerSettings: [.linkedLibrary("z")]),
        .executableTarget(name: "bss-optimize", dependencies: ["BSSImageOptimizer"]),
        // Measures Vision's response to JPEG quality; used to set the Vision limits in `Quality`.
        .executableTarget(name: "vision-calibrate", dependencies: ["BSSImageOptimizer"]),
        .testTarget(name: "BSSImageOptimizerTests", dependencies: ["BSSImageOptimizer"]),
    ],
    swiftLanguageModes: [.v6]
)
