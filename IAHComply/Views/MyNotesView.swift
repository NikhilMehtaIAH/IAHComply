import SwiftUI

enum AnnotationSourceKind {
    case manual
    case circular
    case companyDoc
}

struct AnnotationSummary: Identifiable {
    let id: String
    let sourceKind: AnnotationSourceKind
    let source: String
    let itemId: String
    let title: String
    let detail: String
    let bookmarkedPage: Int?
    let highlights: [String]
    let updatedAt: Date
}

struct MyNotesView: View {
    @EnvironmentObject var appState: AppState
    @State private var annotationToDelete: AnnotationSummary?
    @State private var showPDFWorkspace = false

    private var summaries: [AnnotationSummary] {
        appState.documentAnnotations.compactMap { annotation in
            guard annotation.userId == appState.currentEmployeeId,
                  annotation.bookmarkedPage != nil || !annotation.highlights.isEmpty else { return nil }

            if let documentId = annotation.documentId.removingPrefix("manual-"),
               let document = appState.documents.first(where: { $0.id == documentId }),
               annotation.documentFingerprint == appState.documentFingerprint(for: document) {
                return AnnotationSummary(
                    id: annotation.id,
                    sourceKind: .manual,
                    source: "Manual",
                    itemId: document.id,
                    title: document.title,
                    detail: document.aircraftDisplayName,
                    bookmarkedPage: annotation.bookmarkedPage,
                    highlights: annotation.highlights,
                    updatedAt: annotation.updatedAt
                )
            }

            if let circularId = annotation.documentId.removingPrefix("circular-"),
               let circular = appState.circulars.first(where: { $0.id == circularId }),
               annotation.documentFingerprint == appState.documentFingerprint(for: circular) {
                return AnnotationSummary(
                    id: annotation.id,
                    sourceKind: .circular,
                    source: circular.type,
                    itemId: circular.id,
                    title: circular.title,
                    detail: circular.refNumber,
                    bookmarkedPage: annotation.bookmarkedPage,
                    highlights: annotation.highlights,
                    updatedAt: annotation.updatedAt
                )
            }

            if let companyDocId = annotation.documentId.removingPrefix("company-doc-"),
               let companyDoc = appState.companyDocs.first(where: { $0.id == companyDocId }),
               annotation.documentFingerprint == appState.documentFingerprint(for: companyDoc) {
                return AnnotationSummary(
                    id: annotation.id,
                    sourceKind: .companyDoc,
                    source: "Company Doc",
                    itemId: companyDoc.id,
                    title: companyDoc.title,
                    detail: companyDoc.category,
                    bookmarkedPage: annotation.bookmarkedPage,
                    highlights: annotation.highlights,
                    updatedAt: annotation.updatedAt
                )
            }

            return nil
        }
        .sorted { $0.updatedAt > $1.updatedAt }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Color.black.ignoresSafeArea()

                if summaries.isEmpty {
                    VStack(spacing: 12) {
                        Image(systemName: "bookmark")
                            .font(.system(size: 46))
                            .foregroundColor(.white.opacity(0.3))
                        Text("No saved notes")
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundColor(.white)
                        Text("Bookmarks and highlights you add in manuals, circulars and company documents will appear here.")
                            .font(.system(size: 14))
                            .foregroundColor(.white.opacity(0.5))
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 34)
                    }
                } else {
                    ScrollView(showsIndicators: false) {
                        LazyVStack(spacing: 12) {
                            ForEach(summaries) { summary in
                                AnnotationSummaryCard(
                                    summary: summary,
                                    onOpen: { openSource(for: summary) },
                                    onClearBookmark: { appState.clearBookmark(annotationId: summary.id) },
                                    onRemoveHighlight: { highlight in
                                        appState.removeHighlight(highlight, annotationId: summary.id)
                                    },
                                    onDeleteAll: { annotationToDelete = summary }
                                )
                            }
                        }
                        .padding(16)
                        .padding(.bottom, 32)
                    }
                }
            }
            .navigationTitle("My Notes")
            .navigationBarTitleDisplayMode(.large)
            .toolbarColorScheme(.dark, for: .navigationBar)
            .toolbarBackground(Color.black, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .alert("Delete Saved Note?", isPresented: deleteAlertBinding) {
                Button("Delete", role: .destructive) {
                    if let annotationToDelete {
                        appState.removeAnnotation(annotationId: annotationToDelete.id)
                    }
                    annotationToDelete = nil
                }
                Button("Cancel", role: .cancel) {
                    annotationToDelete = nil
                }
            } message: {
                if let annotationToDelete {
                    Text("Remove the bookmark, notes and highlights saved for \"\(annotationToDelete.title)\"?")
                }
            }
            .fullScreenCover(isPresented: $showPDFWorkspace) {
                PDFWorkspaceView()
                    .environmentObject(appState)
            }
        }
    }

    private var deleteAlertBinding: Binding<Bool> {
        Binding(
            get: { annotationToDelete != nil },
            set: { if !$0 { annotationToDelete = nil } }
        )
    }

    private func openSource(for summary: AnnotationSummary) {
        switch summary.sourceKind {
        case .manual:
            if let document = appState.documents.first(where: { $0.id == summary.itemId }) {
                appState.openPDFTab(for: document)
                showPDFWorkspace = true
            }
        case .circular:
            if let circular = appState.circulars.first(where: { $0.id == summary.itemId }) {
                appState.openPDFTab(for: circular)
                showPDFWorkspace = true
            }
        case .companyDoc:
            if let companyDoc = appState.companyDocs.first(where: { $0.id == summary.itemId }) {
                appState.openPDFTab(for: companyDoc)
                showPDFWorkspace = true
            }
        }
    }
}

struct AnnotationSummaryCard: View {
    let summary: AnnotationSummary
    let onOpen: () -> Void
    let onClearBookmark: () -> Void
    let onRemoveHighlight: (String) -> Void
    let onDeleteAll: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Button(action: onOpen) {
                HStack(alignment: .top, spacing: 12) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 10)
                            .fill(Color(hex: "1C2B4A"))
                            .frame(width: 42, height: 42)
                        Image(systemName: iconName)
                            .font(.system(size: 18))
                            .foregroundColor(Color(hex: "7BB4E8"))
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        Text(summary.title)
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundColor(.white)
                            .lineLimit(2)
                        Text("\(summary.source) · \(summary.detail)")
                            .font(.system(size: 12))
                            .foregroundColor(.white.opacity(0.45))
                    }

                    Spacer()

                    Image(systemName: "chevron.right")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(.white.opacity(0.28))
                        .padding(.top, 4)
                }
            }
            .buttonStyle(.plain)

            if let bookmarkedPage = summary.bookmarkedPage {
                HStack(spacing: 8) {
                    Image(systemName: "bookmark.fill")
                        .foregroundColor(Color(hex: "2564AA"))
                    Text("Page \(bookmarkedPage)")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(.white.opacity(0.8))
                    Spacer()
                    Button(action: onClearBookmark) {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 17))
                            .foregroundColor(Color(hex: "FCA5A5"))
                    }
                    .accessibilityLabel("Remove bookmark")
                }
                .padding(10)
                .background(RoundedRectangle(cornerRadius: 10).fill(Color(hex: "2564AA").opacity(0.12)))
            }

            if !summary.highlights.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(summary.highlights, id: \.self) { highlight in
                        HStack(alignment: .top, spacing: 8) {
                            Text(highlight)
                                .font(.system(size: 13))
                                .foregroundColor(.white.opacity(0.82))
                                .lineLimit(3)
                                .frame(maxWidth: .infinity, alignment: .leading)

                            Button {
                                onRemoveHighlight(highlight)
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .font(.system(size: 17))
                                    .foregroundColor(Color(hex: "FCA5A5"))
                            }
                            .accessibilityLabel("Remove saved highlight")
                        }
                        .padding(10)
                        .background(RoundedRectangle(cornerRadius: 10).fill(Color(hex: "F59E0B").opacity(0.12)))
                    }
                }
            }

            Button(action: onDeleteAll) {
                HStack(spacing: 7) {
                    Image(systemName: "trash")
                    Text("Remove All Saved Notes")
                }
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(Color(hex: "FCA5A5"))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 9)
                .background(RoundedRectangle(cornerRadius: 10).fill(Color(hex: "7F1D1D").opacity(0.22)))
            }
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 14)
                .fill(Color(hex: "111111"))
                .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(Color.white.opacity(0.08), lineWidth: 1))
        )
    }

    private var iconName: String {
        switch summary.sourceKind {
        case .manual: return "book.fill"
        case .companyDoc: return "briefcase.fill"
        case .circular: return "bell.fill"
        }
    }
}

struct MissingNoteSourceView: View {
    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            VStack(spacing: 12) {
                Image(systemName: "doc.badge.exclamationmark")
                    .font(.system(size: 44))
                    .foregroundColor(.white.opacity(0.35))
                Text("Document Not Found")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundColor(.white)
                Text("This saved note points to a document that is no longer available.")
                    .font(.system(size: 14))
                    .foregroundColor(.white.opacity(0.55))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 28)
            }
        }
        .navigationTitle("My Notes")
        .navigationBarTitleDisplayMode(.inline)
    }
}

private extension String {
    func removingPrefix(_ prefix: String) -> String? {
        guard hasPrefix(prefix) else { return nil }
        return String(dropFirst(prefix.count))
    }
}
