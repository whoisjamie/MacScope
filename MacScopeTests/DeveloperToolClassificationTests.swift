import XCTest
@testable import MacScope

final class DeveloperToolClassificationTests: XCTestCase {
    func testClassifiesKnownDeveloperTools() {
        XCTAssertEqual(
            DeveloperTool.classify(name: "Android Studio", bundleIdentifier: "com.google.android.studio"),
            .androidStudio
        )
        XCTAssertEqual(DeveloperTool.classify(name: "GradleDaemon"), .gradle)
        XCTAssertEqual(DeveloperTool.classify(name: "qemu-system-aarch64"), .androidEmulator)
        XCTAssertEqual(DeveloperTool.classify(name: "Docker Desktop", bundleIdentifier: "com.docker.docker"), .docker)
        XCTAssertEqual(DeveloperTool.classify(name: "Google Chrome", bundleIdentifier: "com.google.Chrome"), .chrome)
        XCTAssertEqual(DeveloperTool.classify(name: "node", path: "/opt/homebrew/bin/node"), .node)
        XCTAssertEqual(DeveloperTool.classify(name: "python3.12", path: "/usr/local/bin/python3.12"), .python)
        XCTAssertEqual(DeveloperTool.classify(name: "Xcode", bundleIdentifier: "com.apple.dt.Xcode"), .xcode)
    }

    func testUnknownProcessDoesNotClassify() {
        XCTAssertNil(DeveloperTool.classify(name: "WindowServer"))
    }
}

