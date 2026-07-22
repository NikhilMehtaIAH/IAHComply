import Foundation
import Combine

class AppState: ObservableObject {
    // MARK: - Published State
    @Published var documents: [Document] = []
    @Published var circulars: [Circular] = []
    @Published var companyDocs: [CompanyDoc] = []
    @Published var companyDocCategories: [String] = DEFAULT_CATEGORIES
    @Published var customAircraftNames: [String] = []
    @Published var hiddenAircraftTypeIds: [String] = []
    @Published var currentEmployeeId: String = "e1"
    @Published var currentEmployeeName: String = "James Okafor"
    @Published var needsSync: Bool = false
    @Published var pendingSyncUpdates: Int = 0
    @Published var lastSyncedAt: Date? = nil
    @Published var documentAnnotations: [DocumentAnnotation] = []
    @Published var sharePointConfig = SharePointConfig()
    @Published var openPDFTabs: [OpenPDFTab] = []
    @Published var activePDFTabId: String? = nil
    @Published var isPDFTabRailCollapsed: Bool = false
    @Published var microsoftAccountName: String? = nil
    @Published var microsoftAccountIdentifier: String? = nil
    @Published var microsoftAuthMessage: String? = nil
    @Published var graphAccessToken: String? = nil
    @Published var lastSharePointSyncSucceeded: Bool = false
    @Published var pendingComplianceRecords: [SharePointComplianceRecord] = []
    @Published var complianceSetupCheckMessage: String? = nil

    // MARK: - Storage Keys
    private let docsKey      = "iahcomply_documents_v1"
    private let circsKey     = "iahcomply_circulars_v1"
    private let compDocsKey  = "iahcomply_company_docs_v1"
    private let catsKey      = "iahcomply_categories_v1"
    private let aircraftKey  = "iahcomply_custom_aircraft_v1"
    private let hiddenAircraftKey = "iahcomply_hidden_aircraft_v1"
    private let pendingSyncUpdatesKey = "iahcomply_pending_sync_updates_v1"
    private let lastSyncedAtKey = "iahcomply_last_synced_at_v1"
    private let documentAnnotationsKey = "iahcomply_document_annotations_v1"
    private let sharePointConfigKey = "iahcomply_sharepoint_config_v1"
    private let openPDFTabsKey = "iahcomply_open_pdf_tabs_v1"
    private let activePDFTabIdKey = "iahcomply_active_pdf_tab_id_v1"
    private let isPDFTabRailCollapsedKey = "iahcomply_pdf_tab_rail_collapsed_v1"
    private let cachedPDFRecordsKey = "iahcomply_cached_pdf_records_v1"
    private let pendingComplianceRecordsKey = "iahcomply_pending_compliance_records_v1"

    init() {
        load()
        needsSync = true
    }

    // MARK: - Persistence
    private func decode<T: Codable>(_ type: T.Type, key: String) -> T? {
        guard let data = UserDefaults.standard.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(type, from: data)
    }

    private func encode<T: Codable>(_ value: T, key: String) {
        if let data = try? JSONEncoder().encode(value) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }

    private func load() {
        documents        = decode([Document].self, key: docsKey)     ?? DEFAULT_DOCUMENTS
        circulars        = decode([Circular].self, key: circsKey)     ?? DEFAULT_CIRCULARS
        companyDocs      = decode([CompanyDoc].self, key: compDocsKey) ?? DEFAULT_COMPANY_DOCS
        companyDocCategories = decode([String].self, key: catsKey) ?? DEFAULT_CATEGORIES
        customAircraftNames = decode([String].self, key: aircraftKey) ?? []
        hiddenAircraftTypeIds = decode([String].self, key: hiddenAircraftKey) ?? []
        pendingSyncUpdates = UserDefaults.standard.integer(forKey: pendingSyncUpdatesKey)
        lastSyncedAt = UserDefaults.standard.object(forKey: lastSyncedAtKey) as? Date
        documentAnnotations = decode([DocumentAnnotation].self, key: documentAnnotationsKey) ?? []
        sharePointConfig = decode(SharePointConfig.self, key: sharePointConfigKey) ?? SharePointConfig()
        if sharePointConfig.siteId.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            sharePointConfig.siteId = SharePointConfig().siteId
        }
        if sharePointConfig.driveId.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            sharePointConfig.driveId = SharePointConfig().driveId
        }
        if sharePointConfig.normalizedRootFolderPath.isEmpty {
            sharePointConfig.rootFolderPath = SharePointConfig().rootFolderPath
        }
        removeLegacySampleContent()
        openPDFTabs = decode([OpenPDFTab].self, key: openPDFTabsKey) ?? []
        activePDFTabId = UserDefaults.standard.string(forKey: activePDFTabIdKey)
        isPDFTabRailCollapsed = UserDefaults.standard.bool(forKey: isPDFTabRailCollapsedKey)
        pendingComplianceRecords = decode([SharePointComplianceRecord].self, key: pendingComplianceRecordsKey) ?? []
        pruneStalePDFTabs()
    }

    private func removeLegacySampleContent() {
        var changed = false

        let filteredDocuments = documents.filter { document in
            !document.id.hasPrefix("sample-") && !(document.pdfBundleResourceName != nil && document.sharePointItemId == nil)
        }
        if filteredDocuments.count != documents.count {
            documents = filteredDocuments
            changed = true
        }

        let filteredCirculars = circulars.filter { circular in
            !circular.id.hasPrefix("sample-") && !(circular.pdfBundleResourceName != nil && circular.sharePointItemId == nil)
        }
        if filteredCirculars.count != circulars.count {
            circulars = filteredCirculars
            changed = true
        }

        let filteredCompanyDocs = companyDocs.filter { companyDoc in
            !companyDoc.id.hasPrefix("sample-") && !(companyDoc.pdfBundleResourceName != nil && companyDoc.sharePointItemId == nil)
        }
        if filteredCompanyDocs.count != companyDocs.count {
            companyDocs = filteredCompanyDocs
            changed = true
        }

        if changed {
            save()
        }
    }

    private func save() {
        encode(documents, key: docsKey)
        encode(circulars, key: circsKey)
        encode(companyDocs, key: compDocsKey)
        encode(companyDocCategories, key: catsKey)
        encode(customAircraftNames, key: aircraftKey)
        encode(hiddenAircraftTypeIds, key: hiddenAircraftKey)
        UserDefaults.standard.set(pendingSyncUpdates, forKey: pendingSyncUpdatesKey)
        if let lastSyncedAt { UserDefaults.standard.set(lastSyncedAt, forKey: lastSyncedAtKey) } else { UserDefaults.standard.removeObject(forKey: lastSyncedAtKey) }
        encode(documentAnnotations, key: documentAnnotationsKey)
        encode(sharePointConfig, key: sharePointConfigKey)
        encode(openPDFTabs, key: openPDFTabsKey)
        encode(pendingComplianceRecords, key: pendingComplianceRecordsKey)
        if let activePDFTabId { UserDefaults.standard.set(activePDFTabId, forKey: activePDFTabIdKey) } else { UserDefaults.standard.removeObject(forKey: activePDFTabIdKey) }
        UserDefaults.standard.set(isPDFTabRailCollapsed, forKey: isPDFTabRailCollapsedKey)
    }

    func updateSharePointConfig(_ config: SharePointConfig) {
        sharePointConfig = config
        save()
    }

    @MainActor
    func signInToMicrosoft() async {
        do {
            let result = try await MicrosoftAuthService(config: sharePointConfig).acquireGraphToken()
            graphAccessToken = result.accessToken
            microsoftAccountName = result.accountName
            microsoftAccountIdentifier = result.accountIdentifier
            microsoftAuthMessage = result.accountName.map { "Signed in as \($0)" } ?? "Signed in to Microsoft"
            lastSharePointSyncSucceeded = false
            await flushPendingComplianceRecordsIfPossible()
        } catch {
            graphAccessToken = nil
            lastSharePointSyncSucceeded = false
            microsoftAuthMessage = error.localizedDescription
        }
    }

    @MainActor
    func signOutOfMicrosoft() async {
        do {
            try await MicrosoftAuthService(config: sharePointConfig).signOut()
            graphAccessToken = nil
            microsoftAccountName = nil
            microsoftAccountIdentifier = nil
            lastSharePointSyncSucceeded = false
            microsoftAuthMessage = "Signed out of Microsoft"
        } catch {
            graphAccessToken = nil
            lastSharePointSyncSucceeded = false
            microsoftAuthMessage = error.localizedDescription
        }
    }

    @MainActor
    func syncSharePointReadOnly() async -> Bool {
        if graphAccessToken == nil {
            await signInToMicrosoft()
        }

        guard let graphAccessToken else {
            if microsoftAuthMessage == nil {
                microsoftAuthMessage = "Microsoft sign-in is required before syncing SharePoint."
            }
            return false
        }

        let service = SharePointService(config: sharePointConfig)
        var availableFolders: [String] = []
        var missingFolders: [String] = []
        var folderItems: [SharePointFolder: [SharePointDriveItem]] = [:]

        for folder in [SharePointFolder.manuals, .circulars, .companyDocuments] {
            do {
                let items = try await service.list(folder: folder, accessToken: graphAccessToken)
                folderItems[folder] = items
                availableFolders.append(folder.rawValue)
            } catch SharePointServiceError.requestFailed(let code, let message) where code != 404 {
                lastSharePointSyncSucceeded = false
                microsoftAuthMessage = "SharePoint sync failed. Graph returned \(code): \(message)"
                return false
            } catch {
                missingFolders.append(folder.rawValue)
            }
        }

        guard !availableFolders.isEmpty else {
            lastSharePointSyncSucceeded = false

            if let rootFolderItems = try? await service.rootFolderItems(accessToken: graphAccessToken) {
                let rootFolderNames = rootFolderItems.map(\.name).sorted().prefix(8).joined(separator: ", ")
                if rootFolderNames.isEmpty {
                    microsoftAuthMessage = "Connected to SharePoint, but \(sharePointConfig.normalizedRootFolderPath) is empty. Add Manuals, Circulars, and Company Documents there."
                } else {
                    microsoftAuthMessage = "Connected to \(sharePointConfig.normalizedRootFolderPath). Found: \(rootFolderNames). Expected Manuals, Circulars, and Company Documents."
                }
            } else if let rootItems = try? await service.rootItems(accessToken: graphAccessToken) {
                let rootNames = rootItems.map(\.name).sorted().prefix(8).joined(separator: ", ")
                if rootNames.isEmpty {
                    microsoftAuthMessage = "Connected to SharePoint, but the Documents library root is empty. Create the \(sharePointConfig.normalizedRootFolderPath) folder."
                } else {
                    microsoftAuthMessage = "Cannot open \(sharePointConfig.normalizedRootFolderPath). Documents root contains: \(rootNames)."
                }
            } else {
                microsoftAuthMessage = "SharePoint sync failed. Check the Drive ID and read permissions for the Documents library."
            }
            return false
        }

        let importedCount = await importSharePointPDFs(folderItems: folderItems, service: service, accessToken: graphAccessToken)
        await flushPendingComplianceRecordsIfPossible()
        completeSync()
        lastSharePointSyncSucceeded = missingFolders.isEmpty
        if missingFolders.isEmpty {
            microsoftAuthMessage = "SharePoint sync checked successfully. \(importedCount) PDF\(importedCount == 1 ? "" : "s") available offline."
        } else {
            microsoftAuthMessage = "Synced \(availableFolders.joined(separator: ", ")). Missing: \(missingFolders.joined(separator: ", ")). \(importedCount) PDF\(importedCount == 1 ? "" : "s") available offline."
        }
        return true
    }

    private func importSharePointPDFs(folderItems: [SharePointFolder: [SharePointDriveItem]],
                                      service: SharePointService,
                                      accessToken: String) async -> Int {
        let manualImports = await sharePointManualImports(
            rootItems: folderItems[.manuals] ?? [],
            service: service,
            accessToken: accessToken
        )
        let circularImports = await sharePointCircularImports(
            rootItems: folderItems[.circulars] ?? [],
            service: service,
            accessToken: accessToken
        )
        let companyDocumentImports = await sharePointCompanyDocumentImports(
            rootItems: folderItems[.companyDocuments] ?? [],
            service: service,
            accessToken: accessToken
        )
        let existingDocumentsByItemId = Dictionary(uniqueKeysWithValues: documents.compactMap { document in
            document.sharePointItemId.map { ($0, document) }
        })
        let existingSignatures = Dictionary(uniqueKeysWithValues: circulars.map { ($0.id, $0.signatures) })
        let existingCircularsByItemId = Dictionary(uniqueKeysWithValues: circulars.compactMap { circular in
            circular.sharePointItemId.map { ($0, circular) }
        })
        let existingCompanyDocsByItemId = Dictionary(uniqueKeysWithValues: companyDocs.compactMap { companyDoc in
            companyDoc.sharePointItemId.map { ($0, companyDoc) }
        })

        documents = await manualImports.asyncCompactMap { imported in
            guard let localPath = await cacheSharePointPDF(imported.item, service: service, accessToken: accessToken) else { return nil }
            let existingDocument = existingDocumentsByItemId[imported.item.id]
            return Document(
                id: "sharepoint-manual-\(imported.item.id)",
                title: existingDocument?.title ?? imported.item.displayTitle,
                type: existingDocument?.type ?? "PDF",
                aircraftType: existingDocument?.aircraftType ?? imported.aircraftType,
                aircraftName: existingDocument?.aircraftName ?? (imported.aircraftType == nil ? imported.aircraftName : nil),
                aircraftRegistration: existingDocument?.aircraftRegistration ?? imported.aircraftRegistration,
                fileSize: imported.item.formattedFileSize,
                addedDate: imported.item.lastModifiedDateTime ?? Date(),
                description: existingDocument?.description ?? "Synced from SharePoint.",
                pdfLocalPath: localPath,
                sharePointDriveId: sharePointConfig.driveId,
                sharePointItemId: imported.item.id,
                sharePointWebURL: imported.item.webUrl,
                sharePointRemoteModifiedAt: imported.item.lastModifiedDateTime
            )
        }

        circulars = await circularImports.asyncCompactMap { imported in
            guard let localPath = await cacheSharePointPDF(imported.item, service: service, accessToken: accessToken) else { return nil }
            let existingCircular = existingCircularsByItemId[imported.item.id]
            var circular = Circular(
                id: "sharepoint-circular-\(imported.item.id)",
                refNumber: existingCircular?.refNumber ?? imported.item.displayTitle,
                title: existingCircular?.title ?? imported.item.displayTitle,
                type: existingCircular?.type ?? "Circular",
                body: existingCircular?.body ?? "Synced from SharePoint.",
                fileSize: imported.item.formattedFileSize,
                issuedDate: imported.item.lastModifiedDateTime ?? Date(),
                priority: existingCircular?.priority ?? .normal,
                requiresSignature: imported.requiresSignature ?? existingCircular?.requiresSignature ?? true,
                pdfLocalPath: localPath,
                sharePointDriveId: sharePointConfig.driveId,
                sharePointItemId: imported.item.id,
                sharePointWebURL: imported.item.webUrl,
                sharePointRemoteModifiedAt: imported.item.lastModifiedDateTime
            )
            circular.signatures = existingSignatures[circular.id] ?? []
            return circular
        }

        companyDocs = await companyDocumentImports.asyncCompactMap { imported in
            guard let localPath = await cacheSharePointPDF(imported.item, service: service, accessToken: accessToken) else { return nil }
            let existingCompanyDoc = existingCompanyDocsByItemId[imported.item.id]
            return CompanyDoc(
                id: "sharepoint-company-doc-\(imported.item.id)",
                title: existingCompanyDoc?.title ?? imported.item.displayTitle,
                category: existingCompanyDoc?.category ?? imported.categoryName,
                fileSize: imported.item.formattedFileSize,
                addedDate: imported.item.lastModifiedDateTime ?? Date(),
                description: existingCompanyDoc?.description ?? "Synced from SharePoint.",
                pdfLocalPath: localPath,
                sharePointDriveId: sharePointConfig.driveId,
                sharePointItemId: imported.item.id,
                sharePointWebURL: imported.item.webUrl,
                sharePointRemoteModifiedAt: imported.item.lastModifiedDateTime
            )
        }

        pruneStalePDFTabs()
        customAircraftNames = manualImports.compactMap { imported in
            imported.aircraftType == nil ? imported.aircraftName : nil
        }.uniqueSorted()
        companyDocCategories = sharePointCompanyDocumentCategories(rootItems: folderItems[.companyDocuments] ?? [], imports: companyDocumentImports)
        save()
        return documents.count + circulars.count + companyDocs.count
    }

    private func sharePointManualImports(rootItems: [SharePointDriveItem],
                                         service: SharePointService,
                                         accessToken: String) async -> [SharePointManualImport] {
        var imports = rootItems.pdfItems.map {
            SharePointManualImport(item: $0, aircraftName: "SharePoint Manuals")
        }

        for folder in rootItems.folderItems {
            let aircraftType = AircraftType.matchingDisplayName(folder.name)
            let nestedItems = (try? await service.listChildren(itemId: folder.id, accessToken: accessToken)) ?? []
            imports += nestedItems.pdfItems.map {
                SharePointManualImport(
                    item: $0,
                    aircraftName: folder.name,
                    aircraftType: aircraftType
                )
            }

            guard aircraftType == .gulfstream700 else { continue }
            for registrationFolder in nestedItems.folderItems {
                let registration = G7AircraftRegistration(rawValue: registrationFolder.name)
                let registrationItems = (try? await service.listChildren(itemId: registrationFolder.id, accessToken: accessToken)) ?? []
                imports += registrationItems.pdfItems.map {
                    SharePointManualImport(
                        item: $0,
                        aircraftName: folder.name,
                        aircraftType: aircraftType,
                        aircraftRegistration: registration
                    )
                }
            }
        }

        return imports
    }

    private func sharePointCircularImports(rootItems: [SharePointDriveItem],
                                           service: SharePointService,
                                           accessToken: String) async -> [SharePointCircularImport] {
        var imports = rootItems.pdfItems.map {
            SharePointCircularImport(item: $0)
        }

        for folder in rootItems.folderItems {
            let nestedItems = (try? await service.listChildren(itemId: folder.id, accessToken: accessToken)) ?? []
            let requiresSignature = circularSignatureRequirement(forFolderNamed: folder.name)
            imports += nestedItems.pdfItems.map {
                SharePointCircularImport(item: $0, requiresSignature: requiresSignature)
            }
        }

        return imports
    }

    private func circularSignatureRequirement(forFolderNamed folderName: String) -> Bool? {
        switch folderName.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() {
        case "requires compliance":
            return true
        case "information only":
            return false
        default:
            return nil
        }
    }

    private func sharePointCompanyDocumentImports(rootItems: [SharePointDriveItem],
                                                  service: SharePointService,
                                                  accessToken: String) async -> [SharePointCompanyDocumentImport] {
        var imports = rootItems.pdfItems.map {
            SharePointCompanyDocumentImport(item: $0, categoryName: "General")
        }

        for folder in rootItems.folderItems {
            let nestedItems = (try? await service.listChildren(itemId: folder.id, accessToken: accessToken)) ?? []
            imports += nestedItems.pdfItems.map {
                SharePointCompanyDocumentImport(item: $0, categoryName: folder.name)
            }
        }

        return imports
    }

    private func sharePointCompanyDocumentCategories(rootItems: [SharePointDriveItem], imports: [SharePointCompanyDocumentImport]) -> [String] {
        let folderCategories = rootItems.folderItems.map(\.name)
        let directPDFCategories = rootItems.pdfItems.isEmpty ? [] : ["General"]
        return (folderCategories + directPDFCategories + imports.map(\.categoryName)).uniqueSorted()
    }

    private func cacheSharePointPDF(_ item: SharePointDriveItem,
                                    service: SharePointService,
                                    accessToken: String) async -> String? {
        do {
            let data = try await service.download(itemId: item.id, accessToken: accessToken)
            let folderURL = try pdfCacheFolderURL()
            try FileManager.default.createDirectory(at: folderURL, withIntermediateDirectories: true)
            let localURL = folderURL.appendingPathComponent("sharepoint-\(sanitizedCacheKey(item.id)).pdf")
            try data.write(to: localURL, options: .atomic)
            return localURL.path
        } catch {
            return nil
        }
    }

    func markSyncNeeded() {
        needsSync = true
        pendingSyncUpdates += 1
        save()
    }

    @MainActor
    func uploadSharePointPDF(localURL: URL, fileName: String, folder: SharePointFolder, subfolderPath: String? = nil) async -> Bool {
        await uploadSharePointPDFItem(localURL: localURL, fileName: fileName, folder: folder, subfolderPath: subfolderPath) != nil
    }

    @MainActor
    func uploadSharePointPDFItem(localURL: URL, fileName: String, folder: SharePointFolder, subfolderPath: String? = nil) async -> SharePointDriveItem? {
        guard let graphAccessToken else {
            microsoftAuthMessage = "Microsoft sign-in is required before uploading to SharePoint."
            return nil
        }

        do {
            let safeName = fileName.hasSuffix(".pdf") ? fileName : "\(fileName).pdf"
            let service = SharePointService(config: sharePointConfig)
            let item = try await service.uploadSmallFile(
                localURL: localURL,
                folder: folder,
                subfolderPath: subfolderPath,
                fileName: safeName,
                accessToken: graphAccessToken
            )
            _ = await syncSharePointReadOnly()
            return item
        } catch {
            lastSharePointSyncSucceeded = false
            microsoftAuthMessage = error.localizedDescription
            return nil
        }
    }

    @MainActor
    func deleteSharePointItem(itemId: String?) async -> Bool {
        guard let itemId, !itemId.isEmpty else { return false }
        guard let graphAccessToken else {
            microsoftAuthMessage = "Microsoft sign-in is required before deleting from SharePoint."
            return false
        }

        do {
            let service = SharePointService(config: sharePointConfig)
            try await service.deleteItem(itemId: itemId, accessToken: graphAccessToken)
            _ = await syncSharePointReadOnly()
            return true
        } catch {
            lastSharePointSyncSucceeded = false
            microsoftAuthMessage = error.localizedDescription
            return false
        }
    }

    func completeSync() {
        _ = cacheAvailablePDFs()
        needsSync = false
        pendingSyncUpdates = 0
        lastSyncedAt = Date()
        save()
    }

    // MARK: - PDF Tabs
    var activePDFTab: OpenPDFTab? {
        guard let activePDFTabId else { return openPDFTabs.last }
        return openPDFTabs.first { $0.id == activePDFTabId } ?? openPDFTabs.last
    }

    func openPDFTab(for document: Document) {
        openPDFTab(OpenPDFTab(
            sourceKind: .manual,
            itemId: document.id,
            title: document.title,
            subtitle: document.aircraftDisplayName
        ))
    }

    func openPDFTab(for circular: Circular) {
        openPDFTab(OpenPDFTab(
            sourceKind: .circular,
            itemId: circular.id,
            title: circular.title,
            subtitle: circular.refNumber
        ))
    }

    func openPDFTab(for companyDoc: CompanyDoc) {
        openPDFTab(OpenPDFTab(
            sourceKind: .companyDoc,
            itemId: companyDoc.id,
            title: companyDoc.title,
            subtitle: companyDoc.category
        ))
    }

    func selectPDFTab(_ id: String) {
        guard openPDFTabs.contains(where: { $0.id == id }) else { return }
        activePDFTabId = id
        save()
    }

    func closePDFTab(_ id: String) {
        guard let index = openPDFTabs.firstIndex(where: { $0.id == id }) else { return }
        let closingActiveTab = activePDFTabId == id
        openPDFTabs.remove(at: index)

        if closingActiveTab {
            if openPDFTabs.indices.contains(index) {
                activePDFTabId = openPDFTabs[index].id
            } else {
                activePDFTabId = openPDFTabs.last?.id
            }
        }
        save()
    }

    func closeAllPDFTabs() {
        openPDFTabs.removeAll()
        activePDFTabId = nil
        save()
    }

    func setPDFTabRailCollapsed(_ isCollapsed: Bool) {
        isPDFTabRailCollapsed = isCollapsed
        save()
    }

    func pdfViewerContext(for tab: OpenPDFTab) -> PDFViewerContext? {
        switch tab.sourceKind {
        case .manual:
            guard let document = documents.first(where: { $0.id == tab.itemId }) else { return nil }
            return PDFViewerContext(
                title: document.title,
                sourceURL: document.pdfURL,
                annotation: annotation(for: document),
                circular: nil,
                remoteModifiedAt: document.sharePointRemoteModifiedAt
            )
        case .circular:
            guard let circular = circulars.first(where: { $0.id == tab.itemId }) else { return nil }
            return PDFViewerContext(
                title: circular.title,
                sourceURL: circular.pdfURL,
                annotation: annotation(for: circular),
                circular: circular,
                remoteModifiedAt: circular.sharePointRemoteModifiedAt
            )
        case .companyDoc:
            guard let companyDoc = companyDocs.first(where: { $0.id == tab.itemId }) else { return nil }
            return PDFViewerContext(
                title: companyDoc.title,
                sourceURL: companyDoc.pdfURL,
                annotation: annotation(for: companyDoc),
                circular: nil,
                remoteModifiedAt: companyDoc.sharePointRemoteModifiedAt
            )
        }
    }

    private func openPDFTab(_ tab: OpenPDFTab) {
        var updatedTab = tab
        updatedTab.openedAt = Date()
        if let index = openPDFTabs.firstIndex(where: { $0.id == tab.id }) {
            openPDFTabs[index] = updatedTab
        } else {
            openPDFTabs.append(updatedTab)
        }
        activePDFTabId = tab.id
        save()
    }

    private func pruneStalePDFTabs() {
        openPDFTabs.removeAll { tab in
            switch tab.sourceKind {
            case .manual:
                return !documents.contains { $0.id == tab.itemId }
            case .circular:
                return !circulars.contains { $0.id == tab.itemId }
            case .companyDoc:
                return !companyDocs.contains { $0.id == tab.itemId }
            }
        }

        if let activePDFTabId, !openPDFTabs.contains(where: { $0.id == activePDFTabId }) {
            self.activePDFTabId = openPDFTabs.last?.id
        }
    }

    // MARK: - Offline PDF Cache
    func cachedPDFURL(for cacheKey: String, sourceURL: URL, remoteModifiedAt: Date?) throws -> URL {
        let fileManager = FileManager.default
        let folderURL = try pdfCacheFolderURL()
        try fileManager.createDirectory(at: folderURL, withIntermediateDirectories: true)

        let localURL = folderURL.appendingPathComponent("\(sanitizedCacheKey(cacheKey)).pdf")
        let sourceModifiedAt = remoteModifiedAt ?? fileModificationDate(for: sourceURL)
        var records = cachedPDFRecords()
        let existingRecord = records[cacheKey]
        let cacheIsCurrent = existingRecord?.sourceURLString == sourceURL.absoluteString &&
            existingRecord?.sourceModifiedAt == sourceModifiedAt &&
            fileManager.fileExists(atPath: localURL.path)

        guard !cacheIsCurrent else { return localURL }

        if fileManager.fileExists(atPath: localURL.path) {
            try fileManager.removeItem(at: localURL)
        }

        if sourceURL.isFileURL {
            try fileManager.copyItem(at: sourceURL, to: localURL)
        } else {
            let data = try Data(contentsOf: sourceURL)
            try data.write(to: localURL, options: .atomic)
        }

        records[cacheKey] = CachedPDFRecord(
            cacheKey: cacheKey,
            sourceURLString: sourceURL.absoluteString,
            sourceModifiedAt: sourceModifiedAt,
            localPath: localURL.path,
            cachedAt: Date()
        )
        encode(records, key: cachedPDFRecordsKey)
        return localURL
    }

    func cacheAvailablePDFs() -> Int {
        var cachedCount = 0
        for document in documents {
            if let sourceURL = document.pdfURL,
               (try? cachedPDFURL(for: "manual-\(document.id)", sourceURL: sourceURL, remoteModifiedAt: document.sharePointRemoteModifiedAt)) != nil {
                cachedCount += 1
            }
        }

        for circular in circulars {
            if let sourceURL = circular.pdfURL,
               (try? cachedPDFURL(for: "circular-\(circular.id)", sourceURL: sourceURL, remoteModifiedAt: circular.sharePointRemoteModifiedAt)) != nil {
                cachedCount += 1
            }
        }

        for companyDoc in companyDocs {
            if let sourceURL = companyDoc.pdfURL,
               (try? cachedPDFURL(for: "company-doc-\(companyDoc.id)", sourceURL: sourceURL, remoteModifiedAt: companyDoc.sharePointRemoteModifiedAt)) != nil {
                cachedCount += 1
            }
        }

        return cachedCount
    }

    private func pdfCacheFolderURL() throws -> URL {
        let documentsURL = try FileManager.default.url(
            for: .documentDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        )
        return documentsURL.appendingPathComponent("IAHComplyPDFCache", isDirectory: true)
    }

    private func cachedPDFRecords() -> [String: CachedPDFRecord] {
        decode([String: CachedPDFRecord].self, key: cachedPDFRecordsKey) ?? [:]
    }

    private func sanitizedCacheKey(_ key: String) -> String {
        key.map { character in
            character.isLetter || character.isNumber || character == "-" || character == "_" ? character : "-"
        }
        .reduce(into: "") { $0.append($1) }
    }

    private func fileModificationDate(for url: URL) -> Date? {
        guard url.isFileURL else { return nil }
        return try? FileManager.default.attributesOfItem(atPath: url.path)[.modificationDate] as? Date
    }

    // MARK: - Local Document Annotations
    func documentFingerprint(for document: Document) -> String {
        "\(document.title)|\(document.type)|\(document.fileSize)|\(document.addedDate.timeIntervalSince1970)|\(document.description)|\(document.pdfLocalPath ?? "")|\(document.pdfRemoteURLString ?? "")|\(document.pdfBundleResourceName ?? "")|\(document.sharePointItemId ?? "")|\(document.sharePointRemoteModifiedAt?.timeIntervalSince1970 ?? 0)"
    }

    func documentFingerprint(for circular: Circular) -> String {
        "\(circular.refNumber)|\(circular.title)|\(circular.type)|\(circular.body)|\(circular.fileSize)|\(circular.issuedDate.timeIntervalSince1970)|\(circular.priority.rawValue)|\(circular.requiresSignature)|\(circular.pdfLocalPath ?? "")|\(circular.pdfRemoteURLString ?? "")|\(circular.pdfBundleResourceName ?? "")|\(circular.sharePointItemId ?? "")|\(circular.sharePointRemoteModifiedAt?.timeIntervalSince1970 ?? 0)"
    }

    func documentFingerprint(for companyDoc: CompanyDoc) -> String {
        "\(companyDoc.title)|\(companyDoc.category)|\(companyDoc.fileSize)|\(companyDoc.addedDate.timeIntervalSince1970)|\(companyDoc.description)|\(companyDoc.pdfLocalPath ?? "")|\(companyDoc.pdfRemoteURLString ?? "")|\(companyDoc.pdfBundleResourceName ?? "")|\(companyDoc.sharePointItemId ?? "")|\(companyDoc.sharePointRemoteModifiedAt?.timeIntervalSince1970 ?? 0)"
    }

    func annotation(for document: Document) -> DocumentAnnotation {
        annotation(itemId: "manual-\(document.id)", fingerprint: documentFingerprint(for: document))
    }

    func annotation(for circular: Circular) -> DocumentAnnotation {
        annotation(itemId: "circular-\(circular.id)", fingerprint: documentFingerprint(for: circular))
    }

    func annotation(for companyDoc: CompanyDoc) -> DocumentAnnotation {
        annotation(itemId: "company-doc-\(companyDoc.id)", fingerprint: documentFingerprint(for: companyDoc))
    }

    private func annotation(itemId: String, fingerprint: String) -> DocumentAnnotation {
        if let annotation = documentAnnotations.first(where: {
            $0.documentId == itemId && $0.userId == currentEmployeeId && $0.documentFingerprint == fingerprint
        }) {
            return annotation
        }

        documentAnnotations.removeAll {
            $0.documentId == itemId && $0.userId == currentEmployeeId && $0.documentFingerprint != fingerprint
        }

        let annotation = DocumentAnnotation(
            documentId: itemId,
            userId: currentEmployeeId,
            documentFingerprint: fingerprint
        )
        documentAnnotations.append(annotation)
        save()
        return annotation
    }

    func updateAnnotation(_ annotation: DocumentAnnotation) {
        if let index = documentAnnotations.firstIndex(where: { $0.id == annotation.id }) {
            documentAnnotations[index] = annotation
        } else {
            documentAnnotations.append(annotation)
        }
        save()
    }

    func clearBookmark(annotationId: String) {
        guard let index = documentAnnotations.firstIndex(where: { $0.id == annotationId }) else { return }
        documentAnnotations[index].bookmarkedPage = nil
        documentAnnotations[index].updatedAt = Date()
        pruneAnnotationIfEmpty(at: index)
        save()
    }

    func removeHighlight(_ highlight: String, annotationId: String) {
        guard let index = documentAnnotations.firstIndex(where: { $0.id == annotationId }) else { return }
        documentAnnotations[index].highlights.removeAll { $0 == highlight }
        documentAnnotations[index].updatedAt = Date()
        discardAnnotatedPDF(for: documentAnnotations[index])
        documentAnnotations[index].annotatedPDFLocalPath = nil
        pruneAnnotationIfEmpty(at: index)
        save()
    }

    func removeAnnotation(annotationId: String) {
        guard let index = documentAnnotations.firstIndex(where: { $0.id == annotationId }) else { return }
        discardAnnotatedPDF(for: documentAnnotations[index])
        documentAnnotations.remove(at: index)
        save()
    }

    private func pruneAnnotationIfEmpty(at index: Int) {
        guard documentAnnotations.indices.contains(index) else { return }
        let annotation = documentAnnotations[index]
        if annotation.bookmarkedPage == nil && annotation.highlights.isEmpty {
            discardAnnotatedPDF(for: annotation)
            documentAnnotations.remove(at: index)
        }
    }

    private func discardAnnotatedPDF(for annotation: DocumentAnnotation) {
        guard let path = annotation.annotatedPDFLocalPath else { return }
        try? FileManager.default.removeItem(atPath: path)
    }

    func localAnnotatedPDFURL(for sourceURL: URL, annotation: DocumentAnnotation) throws -> URL {
        let fileManager = FileManager.default
        let documentsURL = try fileManager.url(
            for: .documentDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        )
        let folderURL = documentsURL
            .appendingPathComponent("IAHComplyPDFAnnotations", isDirectory: true)
            .appendingPathComponent(annotation.userId, isDirectory: true)

        try fileManager.createDirectory(at: folderURL, withIntermediateDirectories: true)

        let localURL = folderURL.appendingPathComponent("\(annotation.id).pdf")
        if fileManager.fileExists(atPath: localURL.path) {
            return localURL
        }

        if sourceURL.isFileURL {
            try fileManager.copyItem(at: sourceURL, to: localURL)
        } else {
            let data = try Data(contentsOf: sourceURL)
            try data.write(to: localURL, options: .atomic)
        }

        var updated = annotation
        updated.annotatedPDFLocalPath = localURL.path
        updated.updatedAt = Date()
        updateAnnotation(updated)
        return localURL
    }

    // MARK: - Signing
    func hasSignedCircular(_ circularId: String) -> Bool {
        guard let circular = circulars.first(where: { $0.id == circularId }) else { return false }
        return circular.signatures.contains { $0.employeeId == currentEmployeeId }
    }

    @MainActor
    func signCircular(_ circularId: String) async {
        guard let idx = circulars.firstIndex(where: { $0.id == circularId }) else { return }
        guard circulars[idx].requiresSignature else { return }

        if !hasSignedCircular(circularId) {
            let sig = Signature(employeeName: currentEmployeeName, employeeId: currentEmployeeId)
            circulars[idx].signatures.append(sig)
            let signedCircular = circulars[idx]
            let record = SharePointComplianceRecord(
                circularTitle: signedCircular.title,
                circularFileName: signedCircular.sharePointWebURL.flatMap { URL(string: $0)?.lastPathComponent } ?? signedCircular.title,
                circularItemId: signedCircular.sharePointItemId ?? signedCircular.id,
                userName: currentEmployeeName,
                userEmail: microsoftAccountName ?? currentEmployeeName,
                signedAt: sig.timestamp,
                status: "Signed"
            )
            pendingComplianceRecords.append(record)
            save()
        }

        if graphAccessToken == nil {
            microsoftAuthMessage = "Compliance accepted locally. Microsoft sign-in is required to update Excel."
            await signInToMicrosoft()
        } else {
            await flushPendingComplianceRecordsIfPossible()
        }

        if pendingComplianceRecords.isEmpty {
            microsoftAuthMessage = "Compliance accepted and written to the Excel compliance sheet."
        } else if microsoftAuthMessage == nil {
            microsoftAuthMessage = "Compliance accepted locally. Excel update is still pending."
        }
    }

    @MainActor
    func checkComplianceSetup() async {
        if graphAccessToken == nil {
            await signInToMicrosoft()
        }

        guard let graphAccessToken else {
            complianceSetupCheckMessage = "Microsoft sign-in is required before checking the compliance workbook."
            microsoftAuthMessage = complianceSetupCheckMessage
            return
        }

        let service = SharePointService(config: sharePointConfig)
        do {
            try await service.verifySiteWriteAccess(accessToken: graphAccessToken)
            let workbookCheck = try await service.complianceWorkbookCheck(accessToken: graphAccessToken)
            let tableMessage = workbookCheck.hasComplianceTable
                ? "Compliance table found."
                : "No Compliance/Table1 table found; the app will try to create it on the first Excel write."
            let sheetList = workbookCheck.worksheetNames.isEmpty
                ? "No worksheets reported."
                : "Worksheets: \(workbookCheck.worksheetNames.joined(separator: ", "))."
            complianceSetupCheckMessage = "SharePoint write access confirmed. Found \(workbookCheck.workbookName). Excel workbook opens through Graph. \(tableMessage) \(sheetList)"
            microsoftAuthMessage = complianceSetupCheckMessage
        } catch {
            lastSharePointSyncSucceeded = false
            complianceSetupCheckMessage = "Compliance setup check failed: \(error.localizedDescription)"
            microsoftAuthMessage = complianceSetupCheckMessage
        }
    }

    @MainActor
    func flushPendingComplianceRecordsIfPossible() async {
        guard let graphAccessToken, !pendingComplianceRecords.isEmpty else { return }

        let service = SharePointService(config: sharePointConfig)
        var remainingRecords: [SharePointComplianceRecord] = []
        var lastError: Error?

        for record in pendingComplianceRecords {
            do {
                try await service.appendComplianceRecord(record, accessToken: graphAccessToken)
            } catch {
                remainingRecords.append(record)
                lastError = error
            }
        }

        pendingComplianceRecords = remainingRecords
        if let lastError {
            lastSharePointSyncSucceeded = false
            microsoftAuthMessage = "Some compliance records are saved locally but could not be written to Excel: \(lastError.localizedDescription)"
        } else if !remainingRecords.isEmpty {
            microsoftAuthMessage = "\(remainingRecords.count) compliance record\(remainingRecords.count == 1 ? "" : "s") still pending Excel sync."
        }
        save()
    }

    func updateCircularMetadata(matchingTitle title: String,
                                refNumber: String,
                                displayTitle: String,
                                type: String,
                                priority: CircularPriority,
                                requiresSignature: Bool) {
        guard let index = circulars.firstIndex(where: { $0.title == title }) else { return }
        circulars[index].refNumber = refNumber
        circulars[index].title = displayTitle
        circulars[index].type = type
        circulars[index].priority = priority
        circulars[index].requiresSignature = requiresSignature
        save()
    }

    func updateCircularMetadata(matchingSharePointItemId itemId: String,
                                refNumber: String,
                                displayTitle: String,
                                type: String,
                                priority: CircularPriority,
                                requiresSignature: Bool) {
        guard let index = circulars.firstIndex(where: { $0.sharePointItemId == itemId }) else { return }
        circulars[index].refNumber = refNumber
        circulars[index].title = displayTitle
        circulars[index].type = type
        circulars[index].priority = priority
        circulars[index].requiresSignature = requiresSignature
        save()
    }

    func updateDocumentMetadata(matchingTitle title: String,
                                displayTitle: String,
                                type: String,
                                aircraftType: AircraftType?,
                                aircraftName: String?,
                                aircraftRegistration: G7AircraftRegistration?,
                                description: String) {
        guard let index = documents.firstIndex(where: { $0.title == title }) else { return }
        documents[index].title = displayTitle
        documents[index].type = type
        documents[index].aircraftType = aircraftType
        documents[index].aircraftName = aircraftName
        documents[index].aircraftRegistration = aircraftRegistration
        documents[index].description = description
        save()
    }

    func updateCompanyDocMetadata(matchingTitle title: String,
                                  displayTitle: String,
                                  category: String,
                                  description: String) {
        guard let index = companyDocs.firstIndex(where: { $0.title == title }) else { return }
        companyDocs[index].title = displayTitle
        companyDocs[index].category = category
        companyDocs[index].description = description
        save()
    }

    // MARK: - Documents
    var aircraftFolders: [AircraftFolder] {
        AircraftType.allCases
            .filter { !hiddenAircraftTypeIds.contains($0.rawValue) }
            .map { AircraftFolder(aircraftType: $0) }
            + customAircraftNames.map { AircraftFolder(customName: $0) }
    }

    func addAircraft(name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        guard !AircraftType.allCases.contains(where: { $0.displayName.caseInsensitiveCompare(trimmed) == .orderedSame }) else { return }
        guard !customAircraftNames.contains(where: { $0.caseInsensitiveCompare(trimmed) == .orderedSame }) else { return }
        customAircraftNames.append(trimmed)
        markSyncNeeded()
    }

    func removeAircraft(_ folder: AircraftFolder) {
        if let aircraftType = folder.aircraftType {
            if !hiddenAircraftTypeIds.contains(aircraftType.rawValue) {
                hiddenAircraftTypeIds.append(aircraftType.rawValue)
            }
            documents.removeAll { $0.aircraftType == aircraftType }
        } else {
            customAircraftNames.removeAll { $0.caseInsensitiveCompare(folder.displayName) == .orderedSame }
            documents.removeAll { $0.aircraftType == nil && $0.aircraftName == folder.displayName }
        }
        markSyncNeeded()
    }

    func addDocument(_ doc: Document) {
        documents.append(doc)
        markSyncNeeded()
    }

    func removeDocument(id: String) {
        documents.removeAll { $0.id == id }
        markSyncNeeded()
    }

    func documents(for aircraft: AircraftType) -> [Document] {
        documents.filter { $0.aircraftType == aircraft }
    }

    func documents(for folder: AircraftFolder) -> [Document] {
        if let aircraftType = folder.aircraftType {
            return documents.filter { $0.aircraftType == aircraftType }
        }
        return documents.filter { $0.aircraftType == nil && $0.aircraftName == folder.displayName }
    }

    func documents(for registration: G7AircraftRegistration) -> [Document] {
        documents.filter { $0.aircraftType == .gulfstream700 && $0.aircraftRegistration == registration }
    }

    var unassignedG7Documents: [Document] {
        documents.filter { $0.aircraftType == .gulfstream700 && $0.aircraftRegistration == nil }
    }

    // MARK: - Circulars
    func addCircular(_ circular: Circular) {
        circulars.append(circular)
        markSyncNeeded()
    }

    func removeCircular(id: String) {
        circulars.removeAll { $0.id == id }
        markSyncNeeded()
    }

    var pendingCircularsCount: Int {
        circulars.filter { $0.requiresSignature && !hasSignedCircular($0.id) }.count
    }

    // MARK: - Company Docs
    func addCompanyDoc(_ doc: CompanyDoc) {
        companyDocs.append(doc)
        markSyncNeeded()
    }

    func removeCompanyDoc(id: String) {
        companyDocs.removeAll { $0.id == id }
        markSyncNeeded()
    }

    // MARK: - Categories
    func addCategory(_ name: String) {
        guard !name.trimmingCharacters(in: .whitespaces).isEmpty,
              !companyDocCategories.contains(name) else { return }
        companyDocCategories.append(name)
        markSyncNeeded()
    }

    func renameCategory(from old: String, to new: String) {
        let trimmed = new.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty, !companyDocCategories.contains(trimmed) else { return }
        if let idx = companyDocCategories.firstIndex(of: old) {
            companyDocCategories[idx] = trimmed
        }
        for i in companyDocs.indices where companyDocs[i].category == old {
            companyDocs[i].category = trimmed
        }
        markSyncNeeded()
    }

    func removeCategory(_ name: String) {
        companyDocCategories.removeAll { $0 == name }
        markSyncNeeded()
    }
}

private extension Array {
    func asyncCompactMap<Transformed>(_ transform: (Element) async -> Transformed?) async -> [Transformed] {
        var values: [Transformed] = []
        for element in self {
            if let value = await transform(element) {
                values.append(value)
            }
        }
        return values
    }
}

private extension Array where Element == SharePointDriveItem {
    var pdfItems: [SharePointDriveItem] {
        filter { !$0.isFolder && ($0.name as NSString).pathExtension.caseInsensitiveCompare("pdf") == .orderedSame }
    }

    var folderItems: [SharePointDriveItem] {
        filter(\.isFolder)
    }
}

private extension SharePointDriveItem {
    var displayTitle: String {
        let title = (name as NSString).deletingPathExtension
        return title.isEmpty ? name : title
    }

    var formattedFileSize: String {
        guard let size else { return "PDF" }
        return ByteCountFormatter.string(fromByteCount: Int64(size), countStyle: .file)
    }
}

private struct SharePointManualImport {
    let item: SharePointDriveItem
    let aircraftName: String
    var aircraftType: AircraftType? = nil
    var aircraftRegistration: G7AircraftRegistration? = nil
}

private struct SharePointCircularImport {
    let item: SharePointDriveItem
    var requiresSignature: Bool? = nil
}

private struct SharePointCompanyDocumentImport {
    let item: SharePointDriveItem
    let categoryName: String
}

private extension Array where Element == String {
    func uniqueSorted(defaults: [String] = []) -> [String] {
        var values: [String] = []
        for value in defaults + self {
            let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { continue }
            if !values.contains(where: { $0.caseInsensitiveCompare(trimmed) == .orderedSame }) {
                values.append(trimmed)
            }
        }
        return values.sorted { $0.localizedCaseInsensitiveCompare($1) == .orderedAscending }
    }
}
