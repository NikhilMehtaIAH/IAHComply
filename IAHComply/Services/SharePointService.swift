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

struct SharePointComplianceRecord: Codable, Identifiable, Equatable {
    let id: String
    let circularTitle: String
    let circularFileName: String
    let circularItemId: String
    let userName: String
    let userEmail: String
    let signedAt: Date
    let status: String

    init(id: String = UUID().uuidString,
         circularTitle: String,
         circularFileName: String,
         circularItemId: String,
         userName: String,
         userEmail: String,
         signedAt: Date,
         status: String) {
        self.id = id
        self.circularTitle = circularTitle
        self.circularFileName = circularFileName
        self.circularItemId = circularItemId
        self.userName = userName
        self.userEmail = userEmail
        self.signedAt = signedAt
        self.status = status
    }
}

struct SharePointComplianceWorkbookCheck {
    let workbookName: String
    let worksheetNames: [String]
    let tableNames: [String]

    var hasComplianceTable: Bool {
        tableNames.contains { tableName in
            tableName.caseInsensitiveCompare("Compliance") == .orderedSame ||
            tableName.caseInsensitiveCompare("Table1") == .orderedSame
        }
    }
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
                         subfolderPath: String? = nil,
                         fileName: String,
                         accessToken: String) async throws -> SharePointDriveItem {
        let data = try Data(contentsOf: localURL)
        let encodedName = fileName.graphPathEncoded
        var lastError: Error?

        for driveBasePath in try await driveBasePaths(accessToken: accessToken) {
            do {
                let folderPath = try await resolvedStoragePath(for: folder, driveBasePath: driveBasePath, accessToken: accessToken)
                let uploadFolderPath = try await resolvedUploadPath(
                    baseFolderPath: folderPath,
                    subfolderPath: subfolderPath,
                    driveBasePath: driveBasePath,
                    accessToken: accessToken
                )
                let path = "\(driveBasePath)/root:/\(uploadFolderPath.graphPathEncoded)/\(encodedName):/content"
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

    func verifySiteWriteAccess(accessToken: String) async throws {
        let fileName = ".iahcomply-access-check-\(UUID().uuidString).txt"
        let data = Data("IAHComply SharePoint write access check".utf8)
        var lastError: Error?

        for driveBasePath in try await driveBasePaths(accessToken: accessToken) {
            do {
                let folderPath = try await writableAccessCheckFolderPath(driveBasePath: driveBasePath, accessToken: accessToken)
                let encodedFileName = fileName.graphPathEncoded
                let path: String
                if folderPath.isEmpty {
                    path = "\(driveBasePath)/root:/\(encodedFileName):/content"
                } else {
                    path = "\(driveBasePath)/root:/\(folderPath.graphPathEncoded)/\(encodedFileName):/content"
                }
                guard let url = URL(string: path) else { throw SharePointServiceError.invalidURL }

                var request = URLRequest(url: url)
                request.httpMethod = "PUT"
                request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
                request.setValue("text/plain", forHTTPHeaderField: "Content-Type")
                request.httpBody = data

                let item: SharePointDriveItem = try await send(request)
                try await deleteItem(itemId: item.id, accessToken: accessToken)
                return
            } catch {
                lastError = error
                if !error.isSharePointNotFound, !error.isSharePointFolderNotFound {
                    throw error
                }
            }
        }

        throw lastError ?? SharePointServiceError.folderNotFound(config.normalizedRootFolderPath)
    }

    func complianceWorkbookCheck(accessToken: String) async throws -> SharePointComplianceWorkbookCheck {
        var lastError: Error?

        for driveBasePath in try await driveBasePaths(accessToken: accessToken) {
            do {
                let workbookItem = try await complianceWorkbookItem(driveBasePath: driveBasePath, accessToken: accessToken)
                let workbookResourcePath = "\(driveBasePath)/items/\(workbookItem.id)"
                let worksheets: GraphCollection<WorkbookWorksheet> = try await sendJSONRequest(
                    "\(workbookResourcePath)/workbook/worksheets",
                    accessToken: accessToken
                )
                let tables: GraphCollection<WorkbookTable> = try await sendJSONRequest(
                    "\(workbookResourcePath)/workbook/tables",
                    accessToken: accessToken
                )

                return SharePointComplianceWorkbookCheck(
                    workbookName: workbookItem.name,
                    worksheetNames: worksheets.value.map { $0.name ?? "Unnamed Sheet" },
                    tableNames: tables.value.map { $0.name ?? $0.id }
                )
            } catch {
                lastError = error
            }
        }

        throw lastError ?? SharePointServiceError.folderNotFound("Circular Compliance.xlsx")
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
            if let workbookItem = try? await complianceWorkbookItem(driveBasePath: driveBasePath, accessToken: accessToken) {
                do {
                    try await appendComplianceValues(values, workbookResourcePath: "\(driveBasePath)/items/\(workbookItem.id)", accessToken: accessToken)
                    return
                } catch {
                    lastError = error
                }
            }

            for workbookPath in complianceWorkbookPaths {
                do {
                    try await appendComplianceValues(values, workbookResourcePath: "\(driveBasePath)/root:/\(workbookPath.graphPathEncoded):", accessToken: accessToken)
                    return
                } catch {
                    lastError = error
                }
            }
        }

        throw lastError ?? SharePointServiceError.folderNotFound("Circular Compliance.xlsx")
    }

    private func appendComplianceValues(_ values: [[Any]],
                                        workbookResourcePath: String,
                                        accessToken: String) async throws {
        var lastError: Error?
        for tableName in ["Compliance", "Table1"] {
            do {
                try await addComplianceRow(values, tableName: tableName, workbookResourcePath: workbookResourcePath, accessToken: accessToken)
                return
            } catch {
                lastError = error
            }
        }

        do {
            try await createComplianceTable(workbookResourcePath: workbookResourcePath, accessToken: accessToken)
            try await addComplianceRow(values, tableName: "Compliance", workbookResourcePath: workbookResourcePath, accessToken: accessToken)
            return
        } catch {
            lastError = error
        }

        throw lastError ?? SharePointServiceError.folderNotFound("Circular Compliance.xlsx")
    }

    private func addComplianceRow(_ values: [[Any]],
                                  tableName: String,
                                  workbookResourcePath: String,
                                  accessToken: String) async throws {
        let path = "\(workbookResourcePath)/workbook/tables/\(tableName)/rows"
        guard let url = URL(string: path) else { throw SharePointServiceError.invalidURL }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONSerialization.data(withJSONObject: ["values": values])

        let (data, response) = try await session.data(for: request)
        try validate(response: response, data: data)
    }

    private func createComplianceTable(workbookResourcePath: String,
                                       accessToken: String) async throws {
        let worksheets: GraphCollection<WorkbookWorksheet> = try await sendJSONRequest(
            "\(workbookResourcePath)/workbook/worksheets",
            accessToken: accessToken
        )
        let worksheet = worksheets.value.first { ($0.name ?? "").caseInsensitiveCompare("Compliance") == .orderedSame } ?? worksheets.value.first
        guard let worksheet else { throw SharePointServiceError.folderNotFound("Circular Compliance.xlsx") }

        let headers = [[
            "Circular Title",
            "Circular File Name",
            "Circular Item ID",
            "User Name",
            "User Email",
            "Signed At",
            "Status"
        ]]
        let rangePath = "\(workbookResourcePath)/workbook/worksheets/\(worksheet.id)/range(address='A1:G1')"
        guard let rangeURL = URL(string: rangePath) else { throw SharePointServiceError.invalidURL }
        var rangeRequest = URLRequest(url: rangeURL)
        rangeRequest.httpMethod = "PATCH"
        rangeRequest.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        rangeRequest.setValue("application/json", forHTTPHeaderField: "Content-Type")
        rangeRequest.httpBody = try JSONSerialization.data(withJSONObject: ["values": headers])
        let (rangeData, rangeResponse) = try await session.data(for: rangeRequest)
        try validate(response: rangeResponse, data: rangeData)

        let sheetName = (worksheet.name ?? "Sheet1").replacingOccurrences(of: "'", with: "''")
        let tablePath = "\(workbookResourcePath)/workbook/tables/add"
        guard let tableURL = URL(string: tablePath) else { throw SharePointServiceError.invalidURL }
        var tableRequest = URLRequest(url: tableURL)
        tableRequest.httpMethod = "POST"
        tableRequest.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        tableRequest.setValue("application/json", forHTTPHeaderField: "Content-Type")
        tableRequest.httpBody = try JSONSerialization.data(withJSONObject: [
            "address": "'\(sheetName)'!A1:G1",
            "hasHeaders": true
        ])
        let table: WorkbookTable = try await send(tableRequest)

        guard let nameURL = URL(string: "\(workbookResourcePath)/workbook/tables/\(table.id)") else {
            throw SharePointServiceError.invalidURL
        }
        var nameRequest = URLRequest(url: nameURL)
        nameRequest.httpMethod = "PATCH"
        nameRequest.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        nameRequest.setValue("application/json", forHTTPHeaderField: "Content-Type")
        nameRequest.httpBody = try JSONSerialization.data(withJSONObject: ["name": "Compliance"])
        let (nameData, nameResponse) = try await session.data(for: nameRequest)
        try validate(response: nameResponse, data: nameData)
    }

    private func complianceWorkbookItem(driveBasePath: String, accessToken: String) async throws -> SharePointDriveItem {
        var lastError: Error?
        for workbookPath in complianceWorkbookPaths {
            do {
                return try await sendJSONRequest("\(driveBasePath)/root:/\(workbookPath.graphPathEncoded)", accessToken: accessToken)
            } catch {
                lastError = error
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

    private func resolvedUploadPath(baseFolderPath: String,
                                    subfolderPath: String?,
                                    driveBasePath: String,
                                    accessToken: String) async throws -> String {
        let normalizedSubfolder = subfolderPath?
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .trimmingCharacters(in: CharacterSet(charactersIn: "/")) ?? ""
        guard !normalizedSubfolder.isEmpty else { return baseFolderPath }

        let uploadPath = "\(baseFolderPath)/\(normalizedSubfolder)"
        if try await folderExists(uploadPath, driveBasePath: driveBasePath, accessToken: accessToken) {
            return uploadPath
        }

        throw SharePointServiceError.folderNotFound(uploadPath)
    }

    private func writableAccessCheckFolderPath(driveBasePath: String, accessToken: String) async throws -> String {
        let root = config.normalizedRootFolderPath
        let metadataPath = root.isEmpty ? SharePointFolder.metadata.rawValue : "\(root)/\(SharePointFolder.metadata.rawValue)"
        if try await folderExists(metadataPath, driveBasePath: driveBasePath, accessToken: accessToken) {
            return metadataPath
        }

        if !root.isEmpty,
           try await folderExists(root, driveBasePath: driveBasePath, accessToken: accessToken) {
            return root
        }

        return ""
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

private struct WorkbookWorksheet: Decodable {
    let id: String
    let name: String?
}

private struct WorkbookTable: Decodable {
    let id: String
    let name: String?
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
