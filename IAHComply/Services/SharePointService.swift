import Foundation

enum SharePointFolder: String, CaseIterable, Identifiable {
    case manuals = "Manuals"
    case circulars = "Circulars"
    case companyDocuments = "Company Documents"
    case metadata = "Metadata"

    var id: String { rawValue }
}

struct SharePointDriveItem: Codable, Identifiable {
    let id: String
    let name: String
    let webUrl: String?
    let size: Int?
    let lastModifiedDateTime: Date?
    let folder: SharePointFolderFacet?

    var isFolder: Bool { folder != nil }
}

struct SharePointFolderFacet: Codable {}

struct SharePointComplianceRecord {
    let circularTitle: String
    let circularFileName: String
    let circularItemId: String
    let userName: String
    let userEmail: String
    let signedAt: Date
    let status: String
}

struct SharePointDrive: Codable, Identifiable {
    let id: String
    let name: String
}

struct SharePointSite: Codable, Identifiable {
    let id: String
    let name: String?
    let webUrl: String?
}

enum SharePointServiceError: LocalizedError {
    case invalidURL
    case missingDriveId
    case folderNotFound(String)
    case requestFailed(Int, String)

    var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "Invalid SharePoint request URL."
        case .missingDriveId:
            return "SharePoint drive ID is not configured."
        case .folderNotFound(let folderPath):
            return "SharePoint folder not found: \(folderPath). Check that the folder exists in the configured document library."
        case .requestFailed(let code, let message):
            return "SharePoint request failed (\(code)): \(message)"
        }
    }
}

final class SharePointService {
    private let config: SharePointConfig
    private let session: URLSession
    private let decoder: JSONDecoder

    init(config: SharePointConfig, session: URLSession = .shared) {
        self.config = config
        self.session = session
        self.decoder = JSONDecoder()
        self.decoder.dateDecodingStrategy = .iso8601
    }

    func site(accessToken: String) async throws -> SharePointSite {
        let path = "https://graph.microsoft.com/v1.0/sites/\(config.siteLookupPath)"
        return try await sendJSONRequest(path, accessToken: accessToken)
    }

    func drives(accessToken: String) async throws -> [SharePointDrive] {
        let siteId = config.siteId.isEmpty ? try await site(accessToken: accessToken).id : config.siteId
        let path = "https://graph.microsoft.com/v1.0/sites/\(siteId)/drives"
        let response: GraphCollection<SharePointDrive> = try await sendJSONRequest(path, accessToken: accessToken)
        return response.value
    }

    func list(folder: SharePointFolder, accessToken: String) async throws -> [SharePointDriveItem] {
        var lastError: Error?

        for driveBasePath in try await driveBasePaths(accessToken: accessToken) {
            do {
                let folderPath = try await resolvedStoragePath(for: folder, driveBasePath: driveBasePath, accessToken: accessToken)
                let response: GraphCollection<SharePointDriveItem> = try await sendJSONRequest(childrenRequestPath(for: folderPath, driveBasePath: driveBasePath), accessToken: accessToken)
                return response.value
            } catch {
                lastError = error
                if !error.isSharePointNotFound, !error.isSharePointFolderNotFound {
                    throw error
                }
            }
        }

        throw lastError ?? SharePointServiceError.folderNotFound(storagePath(for: folder))
    }

    func listChildren(itemId: String, accessToken: String) async throws -> [SharePointDriveItem] {
        var lastError: Error?

        for driveBasePath in try await driveBasePaths(accessToken: accessToken) {
            do {
                let response: GraphCollection<SharePointDriveItem> = try await sendJSONRequest("\(driveBasePath)/items/\(itemId)/children", accessToken: accessToken)
                return response.value
            } catch {
                lastError = error
                if !error.isSharePointNotFound {
                    throw error
                }
            }
        }

        throw lastError ?? SharePointServiceError.folderNotFound(itemId)
    }

    func rootItems(accessToken: String) async throws -> [SharePointDriveItem] {
        var emptyResult: [SharePointDriveItem] = []
        var lastError: Error?

        for driveBasePath in try await driveBasePaths(accessToken: accessToken) {
            do {
                let path = "\(driveBasePath)/root/children"
                let response: GraphCollection<SharePointDriveItem> = try await sendJSONRequest(path, accessToken: accessToken)
                if !response.value.isEmpty {
                    return response.value
                }
                emptyResult = response.value
            } catch {
                lastError = error
            }
        }

        if let lastError {
            throw lastError
        }
        return emptyResult
    }

    func rootFolderItems(accessToken: String) async throws -> [SharePointDriveItem] {
        let rootPath = config.normalizedRootFolderPath
        guard !rootPath.isEmpty else { return try await rootItems(accessToken: accessToken) }

        var lastError: Error?
        for driveBasePath in try await driveBasePaths(accessToken: accessToken) {
            do {
                let response: GraphCollection<SharePointDriveItem> = try await sendJSONRequest(childrenRequestPath(for: rootPath, driveBasePath: driveBasePath), accessToken: accessToken)
                return response.value
            } catch {
                lastError = error
                if !error.isSharePointNotFound {
                    throw error
                }
            }
        }

        throw lastError ?? SharePointServiceError.folderNotFound(rootPath)
    }

    func uploadSmallFile(localURL: URL,
                         folder: SharePointFolder,
                         fileName: String,
                         accessToken: String) async throws -> SharePointDriveItem {
        let data = try Data(contentsOf: localURL)
        let encodedName = fileName.graphPathEncoded
        var lastError: Error?

        for driveBasePath in try await driveBasePaths(accessToken: accessToken) {
            do {
                let folderPath = try await resolvedStoragePath(for: folder, driveBasePath: driveBasePath, accessToken: accessToken)
                let path = "\(driveBasePath)/root:/\(folderPath.graphPathEncoded)/\(encodedName):/content"
                guard let url = URL(string: path) else { throw SharePointServiceError.invalidURL }

                var request = URLRequest(url: url)
                request.httpMethod = "PUT"
                request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
                request.setValue("application/pdf", forHTTPHeaderField: "Content-Type")
                request.httpBody = data

                return try await send(request)
            } catch {
                lastError = error
                if !error.isSharePointNotFound, !error.isSharePointFolderNotFound {
                    throw error
                }
            }
        }

        throw lastError ?? SharePointServiceError.folderNotFound(storagePath(for: folder))
    }

    func deleteItem(itemId: String, accessToken: String) async throws {
        var lastError: Error?

        for driveBasePath in try await driveBasePaths(accessToken: accessToken) {
            let path = "\(driveBasePath)/items/\(itemId)"
            guard let url = URL(string: path) else { throw SharePointServiceError.invalidURL }
            var request = URLRequest(url: url)
            request.httpMethod = "DELETE"
            request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")

            do {
                let (data, response) = try await session.data(for: request)
                try validate(response: response, data: data)
                return
            } catch {
                lastError = error
                if !error.isSharePointNotFound {
                    throw error
                }
            }
        }

        throw lastError ?? SharePointServiceError.folderNotFound(itemId)
    }

    func download(itemId: String, accessToken: String) async throws -> Data {
        var lastError: Error?

        for driveBasePath in try await driveBasePaths(accessToken: accessToken) {
            let path = "\(driveBasePath)/items/\(itemId)/content"
            guard let url = URL(string: path) else { throw SharePointServiceError.invalidURL }

            var request = URLRequest(url: url)
            request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")

            do {
                let (data, response) = try await session.data(for: request)
                try validate(response: response, data: data)
                return data
            } catch {
                lastError = error
                if !error.isSharePointNotFound {
                    throw error
                }
            }
        }

        throw lastError ?? SharePointServiceError.folderNotFound(itemId)
    }

    func appendComplianceRecord(_ record: SharePointComplianceRecord, accessToken: String) async throws {
        let formatter = ISO8601DateFormatter()
        let values: [[Any]] = [[
            record.circularTitle,
            record.circularFileName,
            record.circularItemId,
            record.userName,
            record.userEmail,
            formatter.string(from: record.signedAt),
            record.status
        ]]

        var lastError: Error?
        for driveBasePath in try await driveBasePaths(accessToken: accessToken) {
            for workbookPath in complianceWorkbookPaths {
                for tableName in ["Compliance", "Table1"] {
                    do {
                        let path = "\(driveBasePath)/root:/\(workbookPath.graphPathEncoded):/workbook/tables/\(tableName)/rows/add"
                        guard let url = URL(string: path) else { throw SharePointServiceError.invalidURL }
                        var request = URLRequest(url: url)
                        request.httpMethod = "POST"
                        request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
                        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
                        request.httpBody = try JSONSerialization.data(withJSONObject: ["values": values])

                        let (data, response) = try await session.data(for: request)
                        try validate(response: response, data: data)
                        return
                    } catch {
                        lastError = error
                    }
                }
            }
        }

        throw lastError ?? SharePointServiceError.folderNotFound("Circular Compliance.xlsx")
    }

    private func storagePath(for folder: SharePointFolder) -> String {
        let root = config.normalizedRootFolderPath
        guard !root.isEmpty else { return folder.rawValue }
        return "\(root)/\(folder.rawValue)"
    }

    private var complianceWorkbookPaths: [String] {
        let root = config.normalizedRootFolderPath
        let rootPrefix = root.isEmpty ? "" : "\(root)/"
        return [
            "\(rootPrefix)Circular Compliance.xlsx",
            "\(rootPrefix)Metadata/Circular Compliance.xlsx",
            "Circular Compliance.xlsx"
        ]
    }

    private func driveBasePaths(accessToken: String) async throws -> [String] {
        var paths: [String] = []
        let siteId = config.siteId.isEmpty ? try await site(accessToken: accessToken).id : config.siteId
        if !siteId.isEmpty {
            paths.append("https://graph.microsoft.com/v1.0/sites/\(siteId)/drive")
        }
        if !config.driveId.isEmpty {
            paths.append("https://graph.microsoft.com/v1.0/drives/\(config.driveId)")
        }
        if paths.isEmpty {
            throw SharePointServiceError.missingDriveId
        }

        var uniquePaths: [String] = []
        for path in paths where !uniquePaths.contains(path) {
            uniquePaths.append(path)
        }
        return uniquePaths
    }

    private func resolvedStoragePath(for folder: SharePointFolder, driveBasePath: String, accessToken: String) async throws -> String {
        let configuredPath = storagePath(for: folder)
        if try await folderExists(configuredPath, driveBasePath: driveBasePath, accessToken: accessToken) {
            return configuredPath
        }

        if configuredPath != folder.rawValue,
           try await folderExists(folder.rawValue, driveBasePath: driveBasePath, accessToken: accessToken) {
            return folder.rawValue
        }

        let attemptedPath = configuredPath == folder.rawValue ? configuredPath : "\(configuredPath) or \(folder.rawValue)"
        throw SharePointServiceError.folderNotFound(attemptedPath)
    }

    private func folderExists(_ folderPath: String, driveBasePath: String, accessToken: String) async throws -> Bool {
        do {
            let _: GraphCollection<SharePointDriveItem> = try await sendJSONRequest(childrenRequestPath(for: folderPath, driveBasePath: driveBasePath), accessToken: accessToken)
            return true
        } catch {
            if error.isSharePointNotFound {
                return false
            }
            throw error
        }
    }

    private func childrenRequestPath(for folderPath: String, driveBasePath: String) -> String {
        "\(driveBasePath)/root:/\(folderPath.graphPathEncoded):/children"
    }

    private func sendJSONRequest<T: Decodable>(_ path: String, accessToken: String) async throws -> T {
        guard let url = URL(string: path) else { throw SharePointServiceError.invalidURL }
        var request = URLRequest(url: url)
        request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        return try await send(request)
    }

    private func send<T: Decodable>(_ request: URLRequest) async throws -> T {
        let (data, response) = try await session.data(for: request)
        try validate(response: response, data: data)
        return try decoder.decode(T.self, from: data)
    }

    private func validate(response: URLResponse, data: Data) throws {
        guard let httpResponse = response as? HTTPURLResponse else { return }
        guard (200..<300).contains(httpResponse.statusCode) else {
            let message = String(data: data, encoding: .utf8) ?? "No response body"
            throw SharePointServiceError.requestFailed(httpResponse.statusCode, message)
        }
    }
}

private struct GraphCollection<Value: Decodable>: Decodable {
    let value: [Value]
}

private extension Error {
    var isSharePointNotFound: Bool {
        guard let error = self as? SharePointServiceError,
              case SharePointServiceError.requestFailed(let code, _) = error else { return false }
        return code == 404
    }

    var isSharePointFolderNotFound: Bool {
        guard let error = self as? SharePointServiceError,
              case SharePointServiceError.folderNotFound = error else { return false }
        return true
    }
}

private extension String {
    var graphPathEncoded: String {
        addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? self
    }
}
