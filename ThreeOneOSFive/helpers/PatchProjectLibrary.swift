import CryptoKit
import Foundation

struct PatchLibraryItem: Identifiable {
    let summary: PatchPackageSummary
    var project: PatchProject?
    var contentKey: Data?
    var packageURL: URL

    var id: UUID { summary.packageID }
    var isLocked: Bool { project == nil }
    var displayName: String {
        let filename = packageURL.deletingPathExtension().lastPathComponent
        if filename == "AIMFFTH" || filename == "AIMFFM" {
            return "AIM 100%"
        }
        if filename == "Cryptroic File (16)" || filename == "OGIOS File (16)" {
            return project?.name ?? "AIM + LINHA"
        }
        if filename.hasPrefix("Cryptroic File (") || filename.hasPrefix("OGIOS File (") {
            return filename
        }
        return project?.name ?? filename
    }
    var workspaceURL: URL? {
        PatchWorkspaceService.workspaceURL(projectID: id)
    }
}

struct PatchPasswordRequest: Identifiable {
    let summary: PatchPackageSummary
    var id: UUID { summary.packageID }
}

enum PatchProjectLibrary {
    private static let packageExtensions: Set<String> = ["3105", "tefvx", "cryptroic", "OGIOS", "ogios"]

    /// Filenames (without extension) of the updated bundled functions that are
    /// encrypted with `PatchPackageCodec.sharedPackagePassword`.
    private static let sharedPasswordPackageNames: Set<String> = [
        "HS NECK + ANTENA",
        "DRAG",
        "AIM BODY + ANTENA"
    ]

    /// Filenames (without extension) of the legacy bundled functions that are
    /// encrypted with the literal password "0".
    private static let zeroPasswordPackageNames: Set<String> = [
        "AIMFFTH",
        "AIMFFM",
        "Cryptroic File (16)",
        "OGIOS File (16)"
    ]

    static func packageRootURL(fileManager: FileManager = .default) throws -> URL {
        let base = try fileManager.url(
            for: .applicationSupportDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        )
        let root = base.appendingPathComponent("PatchProjects", isDirectory: true)
        try fileManager.createDirectory(at: root, withIntermediateDirectories: true)
        return root
    }

    static func backupRootURL(fileManager: FileManager = .default) throws -> URL {
        let root = try packageRootURL(fileManager: fileManager)
            .appendingPathComponent("Backups", isDirectory: true)
        try fileManager.createDirectory(at: root, withIntermediateDirectories: true)
        return root
    }

    static func installBundledPackagesIfNeeded(
        bundle: Bundle = .main,
        fileManager: FileManager = .default
    ) {
        guard let root = try? packageRootURL(fileManager: fileManager) else {
            return
        }

        for sourceURL in bundledPackageURLs(bundle: bundle, fileManager: fileManager) {
            let destinationURL = root.appendingPathComponent(sourceURL.lastPathComponent)
            do {
                let data = try Data(contentsOf: sourceURL, options: .mappedIfSafe)
                let bundledSummary = try PatchPackageCodec.inspect(data)

                // The package directory survives app upgrades. Replace a bundled
                // package when its package ID or bytes changed; otherwise the app
                // would keep using the previous .3105 forever.
                if fileManager.fileExists(atPath: destinationURL.path) {
                    do {
                        let installedData = try Data(contentsOf: destinationURL, options: .mappedIfSafe)
                        let installedSummary = try PatchPackageCodec.inspect(installedData)
                        // Same packageID does not guarantee same bytes: the vendor
                        // can replace a patch while retaining its package identity.
                        // Compare content so the bundled replacement is installed.
                        let installedDigest = Data(SHA256.hash(data: installedData))
                        let bundledDigest = Data(SHA256.hash(data: data))
                        guard installedSummary.packageID == bundledSummary.packageID,
                              installedDigest == bundledDigest else { throw PatchPackageError.invalidProject }
                        continue
                    } catch {
                        // Replace stale or partially written files from an older
                        // installation instead of leaving the package invisible.
                        log("patch: replacing invalid bundled copy \(destinationURL.lastPathComponent)")
                    }
                }

                try data.write(to: destinationURL, options: [.atomic, .completeFileProtection])
            } catch {
                log("patch: skipped bundled package \(sourceURL.lastPathComponent): \(error)")
            }
        }
    }

    static func load(fileManager: FileManager = .default) -> [PatchLibraryItem] {
        let localURLs: [URL]
        if let root = try? packageRootURL(fileManager: fileManager),
           let contents = try? fileManager.contentsOfDirectory(
                at: root,
                includingPropertiesForKeys: [.contentModificationDateKey, .fileSizeKey],
                options: [.skipsHiddenFiles, .skipsSubdirectoryDescendants]
           ) {
            localURLs = contents
        } else {
            localURLs = []
        }

        // Keep embedded resources visible even if copying to Application Support
        // was blocked or the IPA preserved a nested resource layout.
        var urls = localURLs
        let localFilenames = Set(localURLs.map { $0.lastPathComponent.lowercased() })
        var seenPaths = Set(localURLs.map { $0.standardizedFileURL.path })
        for url in bundledPackageURLs(bundle: .main, fileManager: fileManager)
        where !localFilenames.contains(url.lastPathComponent.lowercased())
            && seenPaths.insert(url.standardizedFileURL.path).inserted {
            urls.append(url)
        }

        var byID: [UUID: PatchLibraryItem] = [:]
        for url in urls where packageExtensions.contains(url.pathExtension.lowercased()) {
            do {
                let data = try readPackage(at: url)
                let summary = try PatchPackageCodec.inspect(data)
                let decoded: DecodedPatchPackage?
                if let contentKey = try PatchKeyStore.load(for: summary) {
                    do {
                        decoded = try PatchPackageCodec.decode(data, contentKey: contentKey)
                    } catch {
                        // A vendor can keep the same package ID while rotating the
                        // content key. Do not hide the package when Keychain still
                        // contains the key from the previous version.
                        try? PatchKeyStore.delete(for: summary)
                        if summary.isPasswordProtected {
                            decoded = decodeBundledPackageIfAllowed(
                                data: data,
                                url: url,
                                summary: summary
                            )
                        } else {
                            decoded = try PatchPackageCodec.decode(data, password: nil)
                        }
                    }
                } else if summary.isPasswordProtected {
                    // Only the app's renamed bundled resources use the internal
                    // keys; imported packages remain locked for the user.
                    decoded = decodeBundledPackageIfAllowed(
                        data: data,
                        url: url,
                        summary: summary
                    )
                } else {
                    decoded = try PatchPackageCodec.decode(data, password: nil)
                }
                let item = PatchLibraryItem(
                    summary: summary,
                    project: decoded?.project,
                    contentKey: decoded?.contentKey,
                    packageURL: url
                )
                if summary.schemaVersion >= 2, let project = decoded?.project {
                    do {
                        _ = try PatchWorkspaceService.ensureWorkspace(for: project)
                    } catch {
                        log("patch: workspace unavailable for \(project.id.uuidString)")
                    }
                }
                byID[summary.packageID] = item
            } catch {
                log("patch: skipped invalid local package \(url.lastPathComponent)")
            }
        }
        return byID.values.sorted {
            ($0.project?.updatedAt ?? .distantPast) > ($1.project?.updatedAt ?? .distantPast)
        }
    }

    private static func decodeBundledPackageIfAllowed(
        data: Data,
        url: URL,
        summary: PatchPackageSummary
    ) -> DecodedPatchPackage? {
        let filename = url.deletingPathExtension().lastPathComponent
        let bundledPassword: String
        if zeroPasswordPackageNames.contains(filename) {
            bundledPassword = "0"
        } else if sharedPasswordPackageNames.contains(filename) {
            bundledPassword = PatchPackageCodec.sharedPackagePassword
        } else if filename.hasPrefix("OGIOS File (") || filename.hasPrefix("Cryptroic File (") {
            bundledPassword = PatchPackageCodec.bundledResourcePassword
        } else {
            return nil
        }
        do {
            let bundled = try PatchPackageCodec.decode(data, password: bundledPassword)
            try? PatchKeyStore.store(bundled.contentKey, for: summary)
            return bundled
        } catch {
            return nil
        }
    }

    private static func bundledPackageURLs(
        bundle: Bundle,
        fileManager: FileManager
    ) -> [URL] {
        var roots = [
            bundle.bundleURL.appendingPathComponent("Patches", isDirectory: true),
            bundle.bundleURL.appendingPathComponent("Resources/Patches", isDirectory: true),
            bundle.bundleURL.appendingPathComponent("ThreeOneOSFive/Patches", isDirectory: true)
        ]
        if let resourceURL = bundle.resourceURL {
            roots.append(contentsOf: [
                resourceURL.appendingPathComponent("Patches", isDirectory: true),
                resourceURL.appendingPathComponent("ThreeOneOSFive/Patches", isDirectory: true)
            ])
        }

        var urls: [URL] = []
        var seen = Set<String>()
        func append(_ url: URL) {
            guard packageExtensions.contains(url.pathExtension.lowercased()),
                  seen.insert(url.standardizedFileURL.path).inserted else { return }
            urls.append(url)
        }

        // Enumerate only known patch resource folders, not the entire app bundle.
        for root in roots {
            guard fileManager.fileExists(atPath: root.path) else { continue }
            guard let enumerator = fileManager.enumerator(
                at: root,
                includingPropertiesForKeys: [.isRegularFileKey],
                options: [.skipsHiddenFiles, .skipsPackageDescendants]
            ) else { continue }
            for case let url as URL in enumerator {
                append(url)
            }
        }

        for ext in packageExtensions {
            let nested = bundle.urls(forResourcesWithExtension: ext, subdirectory: "Patches") ?? []
            let flattened = bundle.urls(forResourcesWithExtension: ext, subdirectory: nil) ?? []
            for url in nested + flattened { append(url) }
        }
        return urls
    }

    static func readPackage(at url: URL) throws -> Data {
        let values = try url.resourceValues(forKeys: [.isDirectoryKey, .isRegularFileKey, .isSymbolicLinkKey])
        guard values.isDirectory != true,
              values.isSymbolicLink != true,
              values.isRegularFile == true else {
            throw PatchPackageError.invalidProject
        }
        return try Data(contentsOf: url, options: .mappedIfSafe)
    }

    static func save(
        data: Data,
        projectName: String,
        existingURL: URL? = nil,
        fileManager: FileManager = .default
    ) throws -> URL {
        let destination: URL
        if let existingURL {
            destination = existingURL
        } else {
            let root = try packageRootURL(fileManager: fileManager)
            let baseName = sanitizedFilename(projectName)
            var candidate = root.appendingPathComponent(baseName).appendingPathExtension("OGIOS")
            var suffix = 2
            while fileManager.fileExists(atPath: candidate.path) {
                candidate = root.appendingPathComponent("\(baseName)-\(suffix)").appendingPathExtension("OGIOS")
                suffix += 1
            }
            destination = candidate
        }
        try data.write(to: destination, options: [.atomic, .completeFileProtection])
        return destination
    }

    static func installImportedPackage(
        data: Data,
        decoded: DecodedPatchPackage,
        summary: PatchPackageSummary,
        existingURL: URL?,
        fileManager: FileManager = .default
    ) throws {
        let previousData = try existingURL.map { try readPackage(at: $0) }
        var savedURL: URL?
        do {
            savedURL = try save(
                data: data,
                projectName: decoded.project.name,
                existingURL: existingURL,
                fileManager: fileManager
            )
            if summary.schemaVersion >= 2 {
                _ = try PatchWorkspaceService.replaceWorkspace(
                    with: decoded.project,
                    fileManager: fileManager
                )
            } else {
                try? PatchWorkspaceService.deleteWorkspace(
                    projectID: decoded.project.id,
                    fileManager: fileManager
                )
            }
        } catch {
            if let previousData, let existingURL {
                try? previousData.write(
                    to: existingURL,
                    options: [.atomic, .completeFileProtection]
                )
            } else if let savedURL, fileManager.fileExists(atPath: savedURL.path) {
                try? fileManager.removeItem(at: savedURL)
            }
            throw error
        }
    }

    static func delete(_ item: PatchLibraryItem, fileManager: FileManager = .default) throws {
        if fileManager.fileExists(atPath: item.packageURL.path) {
            try fileManager.removeItem(at: item.packageURL)
        }
        try? PatchWorkspaceService.deleteWorkspace(projectID: item.id, fileManager: fileManager)
        try? PatchKeyStore.delete(for: item.summary)
    }

    static func synchronizeWorkspace(
        item: PatchLibraryItem,
        fileManager: FileManager = .default
    ) throws -> PatchProject {
        guard item.summary.schemaVersion >= 2,
              let baseProject = item.project,
              let contentKey = item.contentKey else {
            throw PatchPackageError.invalidProject
        }
        let workspace = try PatchWorkspaceService.ensureWorkspace(
            for: baseProject,
            fileManager: fileManager
        )
        let project = try PatchWorkspaceService.snapshot(
            baseProject: baseProject,
            workspaceURL: workspace,
            fileManager: fileManager
        )
        let original = try readPackage(at: item.packageURL)
        let updated = try PatchPackageCodec.update(
            original,
            project: project,
            contentKey: contentKey,
            schemaVersion: PatchPackageCodec.latestSchemaVersion
        )
        _ = try save(
            data: updated,
            projectName: project.name,
            existingURL: item.packageURL,
            fileManager: fileManager
        )
        return project
    }

    private static func sanitizedFilename(_ rawName: String) -> String {
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-_ "))
        let scalars = rawName.unicodeScalars.map { allowed.contains($0) ? Character(String($0)) : "-" }
        let result = String(scalars)
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .prefix(80)
        return result.isEmpty ? "Patch" : String(result)
    }
}
