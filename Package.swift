// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "MacCalculator",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "MacCalculator", targets: ["MacCalculator"])
    ],
    targets: [
        .target(
            name: "CalcEngine",
            path: "vendor/CalcManager",
            exclude: [
                "ratpak.natvis"
            ],
            publicHeadersPath: "include",
            cxxSettings: [
                .headerSearchPath("."),
                .headerSearchPath("Header Files"),
                .headerSearchPath("CEngine"),
                .headerSearchPath("Ratpack"),
                .define("_CRT_SECURE_NO_WARNINGS")
            ]
        ),
        .target(
            name: "EngineBridge",
            dependencies: ["CalcEngine"],
            path: "Sources/EngineBridge",
            publicHeadersPath: "include",
            cxxSettings: [
                .headerSearchPath("../../vendor/CalcManager"),
                .headerSearchPath("../../vendor/CalcManager/Header Files")
            ]
        ),
        .executableTarget(
            name: "MacCalculator",
            dependencies: ["EngineBridge"],
            path: "Sources/MacCalculator"
        ),
        .testTarget(
            name: "MacCalculatorTests",
            dependencies: ["EngineBridge", "MacCalculator"],
            path: "Tests/MacCalculatorTests"
        )
    ],
    cxxLanguageStandard: .cxx20
)
