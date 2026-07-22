import Foundation

// MARK: - Aircraft Type
enum AircraftType: String, CaseIterable, Codable, Identifiable {
    case embraerLegacy    = "embraer-legacy"
    case gulfstream650    = "gulfstream-650"
    case bombardierGlobal = "bombardier-global-7500"
    case gulfstream700    = "gulfstream-700"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .embraerLegacy:    return "Embraer Legacy"
        case .gulfstream650:    return "Gulfstream 650"
        case .bombardierGlobal: return "Bombardier Global 7500"
        case .gulfstream700:    return "Gulfstream 700"
        }
    }

    var shortCode: String {
        switch self {
        case .embraerLegacy:    return "EL"
        case .gulfstream650:    return "G6"
        case .bombardierGlobal: return "BG"
        case .gulfstream700:    return "G7"
        }
    }

    static func matchingDisplayName(_ name: String) -> AircraftType? {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return allCases.first { $0.displayName.caseInsensitiveCompare(trimmed) == .orderedSame }
    }
}

struct AircraftFolder: Identifiable, Hashable {
    let id: String
    let displayName: String
    let shortCode: String
    let aircraftType: AircraftType?

    init(aircraftType: AircraftType) {
        self.id = aircraftType.rawValue
        self.displayName = aircraftType.displayName
        self.shortCode = aircraftType.shortCode
        self.aircraftType = aircraftType
    }

    init(customName: String) {
        let trimmed = customName.trimmingCharacters(in: .whitespacesAndNewlines)
        self.id = "custom-\(trimmed.lowercased().replacingOccurrences(of: " ", with: "-"))"
        self.displayName = trimmed
        self.shortCode = String(trimmed.prefix(2)).uppercased()
        self.aircraftType = nil
    }
}

// MARK: - G7 Aircraft Registration
enum G7AircraftRegistration: String, CaseIterable, Codable, Identifiable {
    case t7AED = "T7-AED"
    case t7BTC = "T7-BTC"

    var id: String { rawValue }
}

// MARK: - Document
struct Document: Identifiable, Codable {
    var id: String
    var title: String
    var type: String
    var aircraftType: AircraftType?
    var aircraftName: String?
    var aircraftRegistration: G7AircraftRegistration?
    var fileSize: String
    var addedDate: Date
    var description: String
    var pdfLocalPath: String?
    var pdfRemoteURLString: String?
    var pdfBundleResourceName: String?
    var sharePointDriveId: String?
    var sharePointItemId: String?
    var sharePointWebURL: String?
    var sharePointRemoteModifiedAt: Date?

    init(id: String = UUID().uuidString,
         title: String,
         type: String = "PDF",
         aircraftType: AircraftType? = nil,
         aircraftName: String? = nil,
         aircraftRegistration: G7AircraftRegistration? = nil,
         fileSize: String = "2.4 MB",
         addedDate: Date = Date(),
         description: String = "",
         pdfLocalPath: String? = nil,
         pdfRemoteURLString: String? = nil,
         pdfBundleResourceName: String? = nil,
         sharePointDriveId: String? = nil,
         sharePointItemId: String? = nil,
         sharePointWebURL: String? = nil,
         sharePointRemoteModifiedAt: Date? = nil) {
        self.id = id
        self.title = title
        self.type = type
        self.aircraftType = aircraftType
        self.aircraftName = aircraftName
        self.aircraftRegistration = aircraftRegistration
        self.fileSize = fileSize
        self.addedDate = addedDate
        self.description = description
        self.pdfLocalPath = pdfLocalPath
        self.pdfRemoteURLString = pdfRemoteURLString
        self.pdfBundleResourceName = pdfBundleResourceName
        self.sharePointDriveId = sharePointDriveId
        self.sharePointItemId = sharePointItemId
        self.sharePointWebURL = sharePointWebURL
        self.sharePointRemoteModifiedAt = sharePointRemoteModifiedAt
    }

    var pdfURL: URL? {
        if let pdfLocalPath, !pdfLocalPath.isEmpty {
            return URL(fileURLWithPath: pdfLocalPath)
        }

        if let pdfRemoteURLString, !pdfRemoteURLString.isEmpty {
            return URL(string: pdfRemoteURLString)
        }

        return nil
    }

    var hasSharePointSource: Bool {
        sharePointDriveId != nil && sharePointItemId != nil
    }

    var aircraftDisplayName: String {
        if let aircraftName, !aircraftName.isEmpty { return aircraftName }
        return aircraftType?.displayName ?? "Unknown Aircraft"
    }
}

// MARK: - Local Document Annotations
struct DocumentAnnotation: Identifiable, Codable, Equatable {
    var id: String
    var documentId: String
    var userId: String
    var documentFingerprint: String
    var bookmarkedPage: Int?
    var highlights: [String]
    var annotatedPDFLocalPath: String?
    var updatedAt: Date

    init(id: String = UUID().uuidString,
         documentId: String,
         userId: String,
         documentFingerprint: String,
         bookmarkedPage: Int? = nil,
         highlights: [String] = [],
         annotatedPDFLocalPath: String? = nil,
         updatedAt: Date = Date()) {
        self.id = id
        self.documentId = documentId
        self.userId = userId
        self.documentFingerprint = documentFingerprint
        self.bookmarkedPage = bookmarkedPage
        self.highlights = highlights
        self.annotatedPDFLocalPath = annotatedPDFLocalPath
        self.updatedAt = updatedAt
    }
}

// MARK: - PDF Cache and Tabs
enum PDFTabSourceKind: String, Codable {
    case manual
    case circular
    case companyDoc

    var label: String {
        switch self {
        case .manual: return "Manual"
        case .circular: return "Circular"
        case .companyDoc: return "Company Doc"
        }
    }
}

struct OpenPDFTab: Identifiable, Codable, Equatable {
    var id: String
    var sourceKind: PDFTabSourceKind
    var itemId: String
    var title: String
    var subtitle: String
    var openedAt: Date

    init(sourceKind: PDFTabSourceKind, itemId: String, title: String, subtitle: String, openedAt: Date = Date()) {
        self.id = "\(sourceKind.rawValue)-\(itemId)"
        self.sourceKind = sourceKind
        self.itemId = itemId
        self.title = title
        self.subtitle = subtitle
        self.openedAt = openedAt
    }
}

struct CachedPDFRecord: Codable, Equatable {
    var cacheKey: String
    var sourceURLString: String
    var sourceModifiedAt: Date?
    var localPath: String
    var cachedAt: Date
}

struct PDFViewerContext {
    var title: String
    var sourceURL: URL?
    var annotation: DocumentAnnotation
    var circular: Circular?
    var remoteModifiedAt: Date?
}

// MARK: - Circular Priority
enum CircularPriority: String, Codable, CaseIterable {
    case normal, high, urgent

    var label: String { rawValue.capitalized }
    var color: String {
        switch self {
        case .normal:  return "iahBlue"
        case .high:    return "orange"
        case .urgent:  return "red"
        }
    }
}

// MARK: - Signature
struct Signature: Identifiable, Codable {
    var id: String
    var employeeName: String
    var employeeId: String
    var timestamp: Date

    init(id: String = UUID().uuidString,
         employeeName: String,
         employeeId: String,
         timestamp: Date = Date()) {
        self.id = id
        self.employeeName = employeeName
        self.employeeId = employeeId
        self.timestamp = timestamp
    }
}

// MARK: - Circular
struct Circular: Identifiable, Codable {
    var id: String
    var refNumber: String
    var title: String
    var type: String // "Circular" | "Bulletin"
    var body: String
    var fileSize: String
    var issuedDate: Date
    var signatures: [Signature]
    var priority: CircularPriority
    var requiresSignature: Bool
    var pdfLocalPath: String?
    var pdfRemoteURLString: String?
    var pdfBundleResourceName: String?
    var sharePointDriveId: String?
    var sharePointItemId: String?
    var sharePointWebURL: String?
    var sharePointRemoteModifiedAt: Date?

    init(id: String = UUID().uuidString,
         refNumber: String,
         title: String,
         type: String = "Circular",
         body: String,
         fileSize: String = "PDF",
         issuedDate: Date = Date(),
         signatures: [Signature] = [],
         priority: CircularPriority = .normal,
         requiresSignature: Bool = true,
         pdfLocalPath: String? = nil,
         pdfRemoteURLString: String? = nil,
         pdfBundleResourceName: String? = nil,
         sharePointDriveId: String? = nil,
         sharePointItemId: String? = nil,
         sharePointWebURL: String? = nil,
         sharePointRemoteModifiedAt: Date? = nil) {
        self.id = id
        self.refNumber = refNumber
        self.title = title
        self.type = type
        self.body = body
        self.fileSize = fileSize
        self.issuedDate = issuedDate
        self.signatures = signatures
        self.priority = priority
        self.requiresSignature = requiresSignature
        self.pdfLocalPath = pdfLocalPath
        self.pdfRemoteURLString = pdfRemoteURLString
        self.pdfBundleResourceName = pdfBundleResourceName
        self.sharePointDriveId = sharePointDriveId
        self.sharePointItemId = sharePointItemId
        self.sharePointWebURL = sharePointWebURL
        self.sharePointRemoteModifiedAt = sharePointRemoteModifiedAt
    }

    private enum CodingKeys: String, CodingKey {
        case id
        case refNumber
        case title
        case type
        case body
        case fileSize
        case issuedDate
        case signatures
        case priority
        case requiresSignature
        case pdfLocalPath
        case pdfRemoteURLString
        case pdfBundleResourceName
        case sharePointDriveId
        case sharePointItemId
        case sharePointWebURL
        case sharePointRemoteModifiedAt
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        refNumber = try container.decode(String.self, forKey: .refNumber)
        title = try container.decode(String.self, forKey: .title)
        type = try container.decodeIfPresent(String.self, forKey: .type) ?? "Circular"
        body = try container.decodeIfPresent(String.self, forKey: .body) ?? ""
        fileSize = try container.decodeIfPresent(String.self, forKey: .fileSize) ?? "PDF"
        issuedDate = try container.decodeIfPresent(Date.self, forKey: .issuedDate) ?? Date()
        signatures = try container.decodeIfPresent([Signature].self, forKey: .signatures) ?? []
        priority = try container.decodeIfPresent(CircularPriority.self, forKey: .priority) ?? .normal
        requiresSignature = try container.decodeIfPresent(Bool.self, forKey: .requiresSignature) ?? true
        pdfLocalPath = try container.decodeIfPresent(String.self, forKey: .pdfLocalPath)
        pdfRemoteURLString = try container.decodeIfPresent(String.self, forKey: .pdfRemoteURLString)
        pdfBundleResourceName = try container.decodeIfPresent(String.self, forKey: .pdfBundleResourceName)
        sharePointDriveId = try container.decodeIfPresent(String.self, forKey: .sharePointDriveId)
        sharePointItemId = try container.decodeIfPresent(String.self, forKey: .sharePointItemId)
        sharePointWebURL = try container.decodeIfPresent(String.self, forKey: .sharePointWebURL)
        sharePointRemoteModifiedAt = try container.decodeIfPresent(Date.self, forKey: .sharePointRemoteModifiedAt)
    }

    var pdfURL: URL? {
        if let pdfLocalPath, !pdfLocalPath.isEmpty {
            return URL(fileURLWithPath: pdfLocalPath)
        }

        if let pdfRemoteURLString, !pdfRemoteURLString.isEmpty {
            return URL(string: pdfRemoteURLString)
        }

        return nil
    }

    var hasSharePointSource: Bool {
        sharePointDriveId != nil && sharePointItemId != nil
    }
}

// MARK: - Company Document
struct CompanyDoc: Identifiable, Codable {
    var id: String
    var title: String
    var category: String
    var fileSize: String
    var addedDate: Date
    var description: String
    var pdfLocalPath: String?
    var pdfRemoteURLString: String?
    var pdfBundleResourceName: String?
    var sharePointDriveId: String?
    var sharePointItemId: String?
    var sharePointWebURL: String?
    var sharePointRemoteModifiedAt: Date?

    init(id: String = UUID().uuidString,
         title: String,
         category: String,
         fileSize: String = "1.2 MB",
         addedDate: Date = Date(),
         description: String = "",
         pdfLocalPath: String? = nil,
         pdfRemoteURLString: String? = nil,
         pdfBundleResourceName: String? = nil,
         sharePointDriveId: String? = nil,
         sharePointItemId: String? = nil,
         sharePointWebURL: String? = nil,
         sharePointRemoteModifiedAt: Date? = nil) {
        self.id = id
        self.title = title
        self.category = category
        self.fileSize = fileSize
        self.addedDate = addedDate
        self.description = description
        self.pdfLocalPath = pdfLocalPath
        self.pdfRemoteURLString = pdfRemoteURLString
        self.pdfBundleResourceName = pdfBundleResourceName
        self.sharePointDriveId = sharePointDriveId
        self.sharePointItemId = sharePointItemId
        self.sharePointWebURL = sharePointWebURL
        self.sharePointRemoteModifiedAt = sharePointRemoteModifiedAt
    }

    var pdfURL: URL? {
        if let pdfLocalPath, !pdfLocalPath.isEmpty {
            return URL(fileURLWithPath: pdfLocalPath)
        }

        if let pdfRemoteURLString, !pdfRemoteURLString.isEmpty {
            return URL(string: pdfRemoteURLString)
        }

        return nil
    }

    var hasSharePointSource: Bool {
        sharePointDriveId != nil && sharePointItemId != nil
    }
}

// MARK: - SharePoint Storage
struct SharePointConfig: Codable, Equatable {
    var tenantId: String
    var clientId: String
    var siteHostname: String
    var sitePath: String
    var siteId: String
    var driveId: String
    var libraryName: String
    var rootFolderPath: String?

    init(tenantId: String = "84eeed07-510a-471f-8b94-4067f06c9113",
         clientId: String = "fa9bc2ff-0394-4a1c-be9b-79a8d1be05f3",
         siteHostname: String = "iahuae.sharepoint.com",
         sitePath: String = "/sites/IAHComply",
         siteId: String = "iahuae.sharepoint.com,c4c2947b-eb9f-4b21-837f-b69aa9a0786e,0abd7f0f-dd32-4460-b32b-fdaf05133a99",
         driveId: String = "b!e5TCxJ_rIUuDf7aaqaB4bg9_vQoy3WBEsyv9rwUTOplN0nU1ONa7QqIINrQw8V5h",
         libraryName: String = "Documents",
         rootFolderPath: String? = "IAH Comply") {
        self.tenantId = tenantId
        self.clientId = clientId
        self.siteHostname = siteHostname
        self.sitePath = sitePath
        self.siteId = siteId
        self.driveId = driveId
        self.libraryName = libraryName
        self.rootFolderPath = rootFolderPath
    }

    var isConfigured: Bool {
        !tenantId.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        !clientId.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        !siteHostname.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        !sitePath.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        !driveId.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var siteLookupPath: String {
        "\(siteHostname):\(sitePath)"
    }

    var normalizedRootFolderPath: String {
        rootFolderPath?
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .trimmingCharacters(in: CharacterSet(charactersIn: "/")) ?? ""
    }
}

// MARK: - Employee (used for compliance mock data)
struct Employee: Identifiable {
    var id: String
    var name: String
    var role: String
}

let MOCK_EMPLOYEES: [Employee] = [
    Employee(id: "e1", name: "James Okafor", role: "Flight Operations"),
    Employee(id: "e2", name: "Aisha Khan", role: "Cabin Crew"),
    Employee(id: "e3", name: "Daniel Morgan", role: "Maintenance"),
    Employee(id: "e4", name: "Priya Menon", role: "Compliance")
]

// MARK: - Default Data
let DEFAULT_DOCUMENTS: [Document] = []
let DEFAULT_CIRCULARS: [Circular] = []
let DEFAULT_COMPANY_DOCS: [CompanyDoc] = []

let DEFAULT_CATEGORIES: [String] = ["Safety", "Operations", "HR"]
