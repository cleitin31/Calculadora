import Foundation

enum ExploitSupportPolicy {
    static let verifiedIOS17Range = "17.0–17.7.x"
    static let verifiedIOS18Range = "18.0–18.7.1"
    static let verifiedIOS26Range = "26.0–26.6.1"
    static let verifiedIOS27Range = "27.0+ (bad_query)"

    static let verifiedIOS27Builds: [(beta: Int, publicBeta: Int?, build: String)] = [
        (1, nil, "24A5355q"),
        (2, nil, "24A5370h"),
        (3, 1, "24A5380h"),
        (4, 2, "24A5390f")
    ]

    static func iOS27BetaNumber(for build: String) -> Int? {
        verifiedIOS27Builds.first { $0.build == build }?.beta
    }

    static func iOS27PublicBetaNumber(for build: String) -> Int? {
        verifiedIOS27Builds.first { $0.build == build }?.publicBeta
    }

    static func supportsKernelExploit(major: Int, minor: Int, patch: Int) -> Bool {
        guard minor >= 0, patch >= 0 else { return false }

        if major == 17 {
            return minor <= 7
        }

        if major == 18 {
            return minor < 7 || (minor == 7 && patch <= 1)
        }

        // The bundled kernel offsets only cover iOS 26.0.x. iOS 26.1+ has no
        // kernel exploit and must use the bad_query token path instead.
        if major == 26 {
            return minor == 0
        }

        return false
    }

    static func isSupported(major: Int, minor: Int, patch: Int, build: String) -> Bool {
        if supportsKernelExploit(major: major, minor: minor, patch: patch) {
            return true
        }

        if major == 26 {
            guard minor >= 0, patch >= 0 else { return false }
            return minor < 6 || (minor == 6 && patch <= 1)
        }

        // iOS 27: there are no kernel offsets for this major, so the kernel
        // sandbox escape cannot run. Access relies entirely on the bad_query
        // (containermanagerd) token path, which is not build-specific. Accept
        // any 27.x build; whether bad_query is still live is decided at
        // runtime by the daemon, not by this whitelist.
        guard major == 27, minor >= 0, patch >= 0 else { return false }
        return true
    }

    /// True on versions that have no kernel offsets and must run in
    /// bad_query-only mode (no kernel R/W, no full sandbox escape).
    static func isBadQueryOnly(major: Int) -> Bool {
        major >= 27
    }

    /// Version-aware variant: iOS 26.1+ is also bad_query-only because the
    /// kernel offsets stop at iOS 26.0.x.
    static func isBadQueryOnly(major: Int, minor: Int, patch: Int) -> Bool {
        if isBadQueryOnly(major: major) { return true }
        return major == 26 && !supportsKernelExploit(major: major, minor: minor, patch: patch)
    }
}
