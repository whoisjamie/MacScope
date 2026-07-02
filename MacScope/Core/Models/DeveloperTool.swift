import Foundation

enum DeveloperTool: String, CaseIterable, Equatable, Sendable {
    case androidStudio
    case gradle
    case java
    case kotlin
    case docker
    case androidEmulator
    case chrome
    case xcode
    case node
    case python
    case localBackendServer

    var displayName: String {
        switch self {
        case .androidStudio: "Android Studio"
        case .gradle: "Gradle"
        case .java: "Java"
        case .kotlin: "Kotlin"
        case .docker: "Docker"
        case .androidEmulator: "Android Emulator"
        case .chrome: "Chrome"
        case .xcode: "Xcode"
        case .node: "Node.js"
        case .python: "Python"
        case .localBackendServer: "Local Server"
        }
    }

    var symbolName: String {
        switch self {
        case .androidStudio: "hammer"
        case .gradle: "gearshape.2"
        case .java, .kotlin: "cup.and.saucer"
        case .docker: "shippingbox"
        case .androidEmulator: "iphone.gen3"
        case .chrome: "globe"
        case .xcode: "hammer.circle"
        case .node, .python, .localBackendServer: "terminal"
        }
    }

    static func classify(name: String, bundleIdentifier: String? = nil, path: String? = nil) -> DeveloperTool? {
        let haystack = [name, bundleIdentifier, path]
            .compactMap { $0?.lowercased() }
            .joined(separator: " ")

        if haystack.contains("android studio") || haystack.contains("com.google.android.studio") {
            return .androidStudio
        }

        if haystack.contains("gradle") {
            return .gradle
        }

        if haystack.contains("emulator") || haystack.contains("qemu-system") {
            return .androidEmulator
        }

        if haystack.contains("docker") || haystack.contains("com.docker") {
            return .docker
        }

        if haystack.contains("google chrome") || haystack.contains("com.google.chrome") {
            return .chrome
        }

        if haystack.contains("xcode") || haystack.contains("com.apple.dt.xcode") {
            return .xcode
        }

        if haystack == "node" || haystack.contains("/node") || haystack.contains("node ") {
            return .node
        }

        if haystack == "python" || haystack.contains("/python") || haystack.contains("python3") {
            return .python
        }

        if haystack.contains("kotlin") || haystack.contains("kotlinc") {
            return .kotlin
        }

        if haystack == "java" || haystack.contains("/java") || haystack.contains("java ") {
            return .java
        }

        if haystack.contains("localhost") || haystack.contains("vapor") || haystack.contains("rails") {
            return .localBackendServer
        }

        return nil
    }
}

