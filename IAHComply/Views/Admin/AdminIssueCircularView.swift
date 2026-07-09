import SwiftUI
import UniformTypeIdentifiers

struct AdminIssueCircularView: View {
    @EnvironmentObject var appState: AppState
    @Environment(\.dismiss) var dismiss

    @State private var refNumber = ""
    @State private var title = ""
    @State private var type = "Circular"
    @State private var priority: CircularPriority = .normal
    @State private var requiresSignature = true
    @State private var selectedPDFPath: String?
    @State private var selectedPDFName = ""
    @State private var selectedPDFSize = ""
    @State private var fileError: String?
    @State private var showFileImporter = false
    @State private var isUploading = false
    @State private var showSuccess = false

    private let types = ["Circular", "Bulletin", "Advisory"]

    private var canIssue: Bool {
        !refNumber.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        selectedPDFPath != nil &&
        !isUploading
    }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            ScrollView(showsIndicators: false) {
                VStack(spacing: 20) {
                    FormCard {
                        FormField(label: "Reference Number", required: true) {
                            AdminTextField(text: $refNumber, placeholder: "e.g. IAH-C-2026-005")
                        }
                        Divider().background(Color.white.opacity(0.08))
                        FormField(label: "Title", required: true) {
                            AdminTextField(text: $title, placeholder: "e.g. Updated Safety Procedures")
                        }
                        Divider().background(Color.white.opacity(0.08))
                        FormField(label: "Type") {
                            Picker("Type", selection: $type) {
                                ForEach(types, id: \.self) { Text($0).tag($0) }
                            }
                            .pickerStyle(.segmented)
                        }
                        Divider().background(Color.white.opacity(0.08))
                        FormField(label: "Priority") {
                            Picker("Priority", selection: $priority) {
                                ForEach(CircularPriority.allCases, id: \.self) { priority in
                                    Text(priority.label).tag(priority)
                                }
                            }
                            .pickerStyle(.segmented)
                        }
                    }

                    FormCard {
                        FormField(label: "PDF File", required: true) {
                            Button {
                                showFileImporter = true
                            } label: {
                                HStack(spacing: 12) {
                                    ZStack {
                                        RoundedRectangle(cornerRadius: 10)
                                            .fill(Color(hex: "261244"))
                                            .frame(width: 44, height: 44)
                                        Image(systemName: selectedPDFPath == nil ? "doc.badge.plus" : "doc.fill")
                                            .font(.system(size: 19))
                                            .foregroundColor(Color(hex: "A78BFA"))
                                    }

                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(selectedPDFName.isEmpty ? "Select PDF" : selectedPDFName)
                                            .font(.system(size: 14, weight: .semibold))
                                            .foregroundColor(.white)
                                            .lineLimit(1)
                                        Text(selectedPDFSize.isEmpty ? "Upload a circular, bulletin or advisory PDF" : selectedPDFSize)
                                            .font(.system(size: 12))
                                            .foregroundColor(.white.opacity(0.5))
                                    }

                                    Spacer()

                                    Image(systemName: "folder")
                                        .font(.system(size: 15, weight: .semibold))
                                        .foregroundColor(.white.opacity(0.55))
                                }
                                .padding(12)
                                .background(
                                    RoundedRectangle(cornerRadius: 12)
                                        .fill(Color.white.opacity(0.06))
                                        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Color.white.opacity(0.1), lineWidth: 1))
                                )
                            }
                            .buttonStyle(.plain)
                        }

                        if let fileError {
                            Text(fileError)
                                .font(.system(size: 12))
                                .foregroundColor(Color(hex: "FCA5A5"))
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }

                        Divider().background(Color.white.opacity(0.08))

                        Toggle(isOn: $requiresSignature) {
                            VStack(alignment: .leading, spacing: 3) {
                                Text("Require Compliance Signature")
                                    .font(.system(size: 14, weight: .semibold))
                                    .foregroundColor(.white)
                                Text("Users must confirm they have read this document.")
                                    .font(.system(size: 12))
                                    .foregroundColor(.white.opacity(0.5))
                            }
                        }
                        .toggleStyle(.switch)
                        .tint(Color(hex: "5D2BAE"))
                    }

                    Button { issue() } label: {
                        HStack(spacing: 8) {
                            Image(systemName: showSuccess ? "checkmark" : "bell.badge.fill")
                            Text(showSuccess ? "Issued!" : (isUploading ? "Uploading..." : "Issue \(type)"))
                                .font(.system(size: 16, weight: .semibold))
                        }
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 15)
                        .background(
                            RoundedRectangle(cornerRadius: 12)
                                .fill(canIssue ? Color(hex: "5D2BAE") : Color.white.opacity(0.1))
                        )
                    }
                    .disabled(!canIssue)
                }
                .padding(16)
                .padding(.bottom, 32)
            }
        }
        .navigationTitle("Issue Circular")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .toolbarBackground(Color(hex: "5D2BAE"), for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .fileImporter(isPresented: $showFileImporter, allowedContentTypes: [.pdf]) { result in
            handleFileImport(result)
        }
    }

    private func issue() {
        guard let selectedPDFPath else { return }
        isUploading = true
        Task {
            let uploadedItem = await appState.uploadSharePointPDFItem(
                localURL: URL(fileURLWithPath: selectedPDFPath),
                fileName: sharePointFileName(),
                folder: .circulars
            )
            await MainActor.run {
                isUploading = false
                if let uploadedItem {
                    applyCircularMetadataToSyncedItem(itemId: uploadedItem.id)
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
            selectedPDFSize = copiedFile.fileSize
            fileError = nil
        } catch {
            selectedPDFPath = nil
            selectedPDFName = ""
            selectedPDFSize = ""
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
        let documentsURL = try fileManager.url(
            for: .documentDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        )
        let folderURL = documentsURL.appendingPathComponent("IAHComplyCircularPDFs", isDirectory: true)
        try fileManager.createDirectory(at: folderURL, withIntermediateDirectories: true)

        let destinationURL = folderURL.appendingPathComponent("\(UUID().uuidString).pdf")
        if fileManager.fileExists(atPath: destinationURL.path) {
            try fileManager.removeItem(at: destinationURL)
        }
        try fileManager.copyItem(at: sourceURL, to: destinationURL)

        let values = try destinationURL.resourceValues(forKeys: [.fileSizeKey, .nameKey])
        let size = values.fileSize.map { Self.fileSizeFormatter.string(fromByteCount: Int64($0)) } ?? "PDF"
        let name = sourceURL.lastPathComponent.isEmpty ? (values.name ?? "Uploaded PDF") : sourceURL.lastPathComponent
        return (destinationURL, name, size)
    }

    private static let fileSizeFormatter: ByteCountFormatter = {
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useKB, .useMB]
        formatter.countStyle = .file
        return formatter
    }()

    private func sharePointFileName() -> String {
        let ref = refNumber.trimmingCharacters(in: .whitespacesAndNewlines)
        let name = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let base = [ref, name].filter { !$0.isEmpty }.joined(separator: " - ")
        return "\(base.isEmpty ? selectedPDFName : base).pdf"
    }

    private func applyCircularMetadataToSyncedItem(itemId: String) {
        let expectedTitle = (sharePointFileName() as NSString).deletingPathExtension
        appState.updateCircularMetadata(
            matchingSharePointItemId: itemId,
            refNumber: refNumber.trimmingCharacters(in: .whitespacesAndNewlines),
            displayTitle: title.trimmingCharacters(in: .whitespacesAndNewlines),
            type: type,
            priority: priority,
            requiresSignature: requiresSignature
        )
        appState.updateCircularMetadata(
            matchingTitle: expectedTitle,
            refNumber: refNumber.trimmingCharacters(in: .whitespacesAndNewlines),
            displayTitle: title.trimmingCharacters(in: .whitespacesAndNewlines),
            type: type,
            priority: priority,
            requiresSignature: requiresSignature
        )
    }
}
