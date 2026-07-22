import SwiftUI
import UniformTypeIdentifiers

struct AdminUploadManualView: View {
    @EnvironmentObject var appState: AppState
    @Environment(\.dismiss) var dismiss

    @State private var title = ""
    @State private var selectedFolder = AircraftFolder(aircraftType: .embraerLegacy)
    @State private var selectedG7Registration: G7AircraftRegistration = .t7AED
    @State private var docType = "Manual"
    @State private var fileSize = "2.4 MB"
    @State private var description = ""
    @State private var selectedPDFPath: String?
    @State private var selectedPDFName = ""
    @State private var fileError: String?
    @State private var showFileImporter = false
    @State private var isUploading = false
    @State private var showSuccess = false

    private let docTypes = ["Manual", "QRH", "MEL", "SB", "AD", "AFM", "POH", "Checklist"]

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            ScrollView(showsIndicators: false) {
                VStack(spacing: 20) {
                    FormCard {
                        FormField(label: "Document Title", required: true) {
                            AdminTextField(text: $title, placeholder: "e.g. AFM – Normal Procedures")
                        }

                        Divider().background(Color.white.opacity(0.08))

                        FormField(label: "Aircraft", required: true) {
                            Picker("Aircraft", selection: $selectedFolder) {
                                ForEach(appState.aircraftFolders) { folder in
                                    Text(folder.displayName).tag(folder)
                                }
                            }
                            .pickerStyle(.menu)
                            .tint(Color(hex: "2564AA"))
                        }

                        if selectedFolder.aircraftType == .gulfstream700 {
                            Divider().background(Color.white.opacity(0.08))

                            FormField(label: "Aircraft Registration", required: true) {
                                Picker("Registration", selection: $selectedG7Registration) {
                                    ForEach(G7AircraftRegistration.allCases) { registration in
                                        Text(registration.rawValue).tag(registration)
                                    }
                                }
                                .pickerStyle(.segmented)
                            }
                        }

                        Divider().background(Color.white.opacity(0.08))

                        FormField(label: "Document Type", required: true) {
                            Picker("Type", selection: $docType) {
                                ForEach(docTypes, id: \.self) { Text($0).tag($0) }
                            }
                            .pickerStyle(.menu)
                            .tint(Color(hex: "2564AA"))
                        }
                    }

                    FormCard {
                        FormField(label: "PDF File", required: true) {
                            Button { showFileImporter = true } label: {
                                HStack(spacing: 12) {
                                    Image(systemName: selectedPDFPath == nil ? "doc.badge.plus" : "doc.fill")
                                        .font(.system(size: 19))
                                        .foregroundColor(Color(hex: "7BB4E8"))
                                        .frame(width: 44, height: 44)
                                        .background(RoundedRectangle(cornerRadius: 10).fill(Color(hex: "1C2B4A")))
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(selectedPDFName.isEmpty ? "Select PDF" : selectedPDFName)
                                            .font(.system(size: 14, weight: .semibold))
                                            .foregroundColor(.white)
                                            .lineLimit(1)
                                        Text("Upload a manual PDF to SharePoint")
                                            .font(.system(size: 12))
                                            .foregroundColor(.white.opacity(0.5))
                                    }
                                    Spacer()
                                    Image(systemName: "folder")
                                        .foregroundColor(.white.opacity(0.55))
                                }
                                .padding(12)
                                .background(RoundedRectangle(cornerRadius: 12).fill(Color.white.opacity(0.06)))
                            }
                            .buttonStyle(.plain)
                        }

                        if let fileError {
                            Text(fileError)
                                .font(.system(size: 12))
                                .foregroundColor(Color(hex: "FCA5A5"))
                        }

                        Divider().background(Color.white.opacity(0.08))

                        FormField(label: "File Size (display)") {
                            AdminTextField(text: $fileSize, placeholder: "e.g. 2.4 MB")
                        }

                        Divider().background(Color.white.opacity(0.08))

                        FormField(label: "Description") {
                            TextEditor(text: $description)
                                .font(.system(size: 14))
                                .foregroundColor(.white)
                                .frame(minHeight: 80)
                                .scrollContentBackground(.hidden)
                        }
                    }

                    Button { upload() } label: {
                        HStack(spacing: 8) {
                            Image(systemName: showSuccess ? "checkmark" : "arrow.up.doc.fill")
                            Text(showSuccess ? "Uploaded!" : (isUploading ? "Uploading..." : "Upload Manual"))
                                .font(.system(size: 16, weight: .semibold))
                        }
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 15)
                        .background(
                            RoundedRectangle(cornerRadius: 12)
                                .fill((title.isEmpty || appState.aircraftFolders.isEmpty) ? Color.white.opacity(0.1) : Color(hex: "2564AA"))
                        )
                    }
                    .disabled(title.isEmpty || selectedPDFPath == nil || appState.aircraftFolders.isEmpty || isUploading)
                }
                .padding(16)
                .padding(.bottom, 32)
            }
        }
        .navigationTitle("Upload Manual")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .toolbarBackground(Color(hex: "2564AA"), for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .fileImporter(isPresented: $showFileImporter, allowedContentTypes: [.pdf]) { result in
            handleFileImport(result)
        }
        .onAppear { validateSelectedFolder() }
        .onChange(of: appState.aircraftFolders) { _, _ in validateSelectedFolder() }
    }

    private func validateSelectedFolder() {
        guard !appState.aircraftFolders.contains(selectedFolder), let first = appState.aircraftFolders.first else { return }
        selectedFolder = first
    }

    private func upload() {
        guard let selectedPDFPath else { return }
        isUploading = true
        Task {
            let fileName = sharePointFileName(defaultName: selectedPDFName)
            let success = await appState.uploadSharePointPDF(
                localURL: URL(fileURLWithPath: selectedPDFPath),
                fileName: fileName,
                folder: .manuals,
                subfolderPath: manualSharePointSubfolderPath
            )
            await MainActor.run {
                isUploading = false
                if success {
                    applyManualMetadataToSyncedItem(fileName: fileName)
                    withAnimation { showSuccess = true }
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { dismiss() }
                } else {
                    fileError = appState.microsoftAuthMessage ?? "Unable to upload this PDF to SharePoint."
                }
            }
        }
    }

    private func handleFileImport(_ result: Result<URL, Error>) {
        do {
            let sourceURL = try result.get()
            let copiedFile = try copyPDFToAppStorage(from: sourceURL)
            selectedPDFPath = copiedFile.url.path
            selectedPDFName = copiedFile.displayName
            fileSize = copiedFile.fileSize
            fileError = nil
        } catch {
            selectedPDFPath = nil
            selectedPDFName = ""
            fileError = "Unable to import this PDF. Please choose another file."
        }
    }

    private func copyPDFToAppStorage(from sourceURL: URL) throws -> (url: URL, displayName: String, fileSize: String) {
        let didAccess = sourceURL.startAccessingSecurityScopedResource()
        defer {
            if didAccess {
                sourceURL.stopAccessingSecurityScopedResource()
            }
        }

        let fileManager = FileManager.default
        let documentsURL = try fileManager.url(for: .documentDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
        let folderURL = documentsURL.appendingPathComponent("IAHComplyAdminUploads", isDirectory: true)
        try fileManager.createDirectory(at: folderURL, withIntermediateDirectories: true)

        let destinationURL = folderURL.appendingPathComponent("\(UUID().uuidString).pdf")
        try fileManager.copyItem(at: sourceURL, to: destinationURL)

        let values = try destinationURL.resourceValues(forKeys: [.fileSizeKey])
        let size = values.fileSize.map { Self.fileSizeFormatter.string(fromByteCount: Int64($0)) } ?? "PDF"
        return (destinationURL, sourceURL.lastPathComponent, size)
    }

    private func sharePointFileName(defaultName: String) -> String {
        let trimmedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let base = trimmedTitle.isEmpty ? (defaultName as NSString).deletingPathExtension : trimmedTitle
        return "\(base).pdf"
    }

    private var manualSharePointSubfolderPath: String {
        if selectedFolder.aircraftType == .gulfstream700 {
            return "\(selectedFolder.displayName)/\(selectedG7Registration.rawValue)"
        }
        return selectedFolder.displayName
    }

    private func applyManualMetadataToSyncedItem(fileName: String) {
        let expectedTitle = (fileName as NSString).deletingPathExtension
        appState.updateDocumentMetadata(
            matchingTitle: expectedTitle,
            displayTitle: title.trimmingCharacters(in: .whitespacesAndNewlines),
            type: docType,
            aircraftType: selectedFolder.aircraftType,
            aircraftName: selectedFolder.aircraftType == nil ? selectedFolder.displayName : nil,
            aircraftRegistration: selectedFolder.aircraftType == .gulfstream700 ? selectedG7Registration : nil,
            description: description
        )
    }

    private static let fileSizeFormatter: ByteCountFormatter = {
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useKB, .useMB]
        formatter.countStyle = .file
        return formatter
    }()
}

// MARK: - Reusable form components
struct FormCard<Content: View>: View {
    @ViewBuilder let content: () -> Content
    var body: some View {
        VStack(spacing: 14) { content() }
            .padding(16)
            .background(
                RoundedRectangle(cornerRadius: 14)
                    .fill(Color(hex: "111111"))
                    .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(Color.white.opacity(0.07), lineWidth: 1))
            )
    }
}

struct FormField<Content: View>: View {
    let label: String
    var required: Bool = false
    @ViewBuilder let content: () -> Content
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 4) {
                Text(label).font(.system(size: 13, weight: .medium)).foregroundColor(.white.opacity(0.6))
                if required { Text("*").foregroundColor(.red).font(.system(size: 13)) }
            }
            content()
        }
    }
}

struct AdminTextField: View {
    @Binding var text: String
    let placeholder: String
    var body: some View {
        TextField("", text: $text)
            .placeholder(when: text.isEmpty) { Text(placeholder).foregroundColor(.white.opacity(0.35)) }
            .font(.system(size: 15)).foregroundColor(.white)
            .padding(.horizontal, 12).padding(.vertical, 11)
            .background(RoundedRectangle(cornerRadius: 10).fill(Color.white.opacity(0.06))
                .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Color.white.opacity(0.1), lineWidth: 1)))
    }
}
