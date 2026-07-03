import SwiftUI
import UniformTypeIdentifiers

struct AdminUploadCompanyDocView: View {
    @EnvironmentObject var appState: AppState
    @Environment(\.dismiss) var dismiss

    @State private var title = ""
    @State private var selectedCategory = ""
    @State private var fileSize = "1.2 MB"
    @State private var description = ""
    @State private var selectedPDFPath: String?
    @State private var selectedPDFName = ""
    @State private var fileError: String?
    @State private var showFileImporter = false
    @State private var isUploading = false
    @State private var showSuccess = false

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            ScrollView(showsIndicators: false) {
                VStack(spacing: 20) {
                    FormCard {
                        FormField(label: "Document Title", required: true) {
                            AdminTextField(text: $title, placeholder: "e.g. Safety Management Manual")
                        }

                        Divider().background(Color.white.opacity(0.08))

                        FormField(label: "Category", required: true) {
                            Picker("Category", selection: $selectedCategory) {
                                Text("Select category...").tag("")
                                ForEach(appState.companyDocCategories, id: \.self) { cat in
                                    Text(cat).tag(cat)
                                }
                            }
                            .pickerStyle(.menu)
                            .tint(Color(hex: "3A59AA"))
                        }
                    }

                    FormCard {
                        FormField(label: "PDF File", required: true) {
                            Button { showFileImporter = true } label: {
                                HStack(spacing: 12) {
                                    Image(systemName: selectedPDFPath == nil ? "doc.badge.plus" : "doc.fill")
                                        .font(.system(size: 19))
                                        .foregroundColor(Color(hex: "86EFAC"))
                                        .frame(width: 44, height: 44)
                                        .background(RoundedRectangle(cornerRadius: 10).fill(Color(hex: "0D2B16")))

                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(selectedPDFName.isEmpty ? "Select PDF" : selectedPDFName)
                                            .font(.system(size: 14, weight: .semibold))
                                            .foregroundColor(.white)
                                            .lineLimit(1)
                                        Text(fileSize.isEmpty ? "Upload a company document PDF to SharePoint" : fileSize)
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

                        FormField(label: "Description") {
                            ZStack(alignment: .topLeading) {
                                if description.isEmpty {
                                    Text("Brief description of this document...")
                                        .font(.system(size: 14))
                                        .foregroundColor(.white.opacity(0.35))
                                        .padding(4)
                                }
                                TextEditor(text: $description)
                                    .font(.system(size: 14))
                                    .foregroundColor(.white)
                                    .frame(minHeight: 100)
                                    .scrollContentBackground(.hidden)
                            }
                        }
                    }

                    Button { upload() } label: {
                        HStack(spacing: 8) {
                            Image(systemName: showSuccess ? "checkmark" : "doc.badge.plus")
                            Text(showSuccess ? "Uploaded!" : (isUploading ? "Uploading..." : "Add Company Document"))
                                .font(.system(size: 16, weight: .semibold))
                        }
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 15)
                        .background(
                            RoundedRectangle(cornerRadius: 12)
                                .fill(canUpload ? Color(hex: "3A59AA") : Color.white.opacity(0.1))
                        )
                    }
                    .disabled(!canUpload)
                }
                .padding(16)
                .padding(.bottom, 32)
            }
        }
        .navigationTitle("Add Company Doc")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .toolbarBackground(Color(hex: "16A34A").opacity(0.8), for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .fileImporter(isPresented: $showFileImporter, allowedContentTypes: [.pdf]) { result in
            handleFileImport(result)
        }
        .onAppear {
            if selectedCategory.isEmpty, let first = appState.companyDocCategories.first {
                selectedCategory = first
            }
        }
    }

    private var canUpload: Bool {
        !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        !selectedCategory.isEmpty &&
        selectedPDFPath != nil &&
        !isUploading
    }

    private func upload() {
        guard let selectedPDFPath else { return }
        isUploading = true
        Task {
            let fileName = sharePointFileName(defaultName: selectedPDFName)
            let success = await appState.uploadSharePointPDF(
                localURL: URL(fileURLWithPath: selectedPDFPath),
                fileName: fileName,
                folder: .companyDocuments
            )
            await MainActor.run {
                isUploading = false
                if success {
                    applyCompanyDocMetadataToSyncedItem(fileName: fileName)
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

    private func applyCompanyDocMetadataToSyncedItem(fileName: String) {
        let expectedTitle = (fileName as NSString).deletingPathExtension
        appState.updateCompanyDocMetadata(
            matchingTitle: expectedTitle,
            displayTitle: title.trimmingCharacters(in: .whitespacesAndNewlines),
            category: selectedCategory,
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
