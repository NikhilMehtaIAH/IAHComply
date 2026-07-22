import SwiftUI
import PDFKit

struct PDFViewerView: View {
    @EnvironmentObject private var appState: AppState

    let title: String
    let sourceURL: URL?
    let annotation: DocumentAnnotation
    let circular: Circular?
    let cacheKey: String
    let sourceRemoteModifiedAt: Date?

    @State private var controller = PDFViewerController()
    @State private var localURL: URL?
    @State private var statusMessage: String?
    @State private var noteText = ""
    @State private var showNoteSheet = false
    @State private var showSignConfirmation = false
    @State private var isHorizontalScrolling = false
    @State private var isPageByPage = true

    private var pdfDisplayMode: PDFDisplayMode {
        isPageByPage ? .singlePage : .singlePageContinuous
    }

    private var pdfDisplayDirection: PDFDisplayDirection {
        isHorizontalScrolling ? .horizontal : .vertical
    }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            if let localURL {
                PDFKitRepresentedView(
                    url: localURL,
                    bookmarkPage: annotation.bookmarkedPage,
                    displayMode: pdfDisplayMode,
                    displayDirection: pdfDisplayDirection,
                    controller: controller
                )
                .ignoresSafeArea(edges: .bottom)
            } else {
                emptyState
            }
        }
        .safeAreaInset(edge: .bottom) {
            if localURL != nil {
                VStack(spacing: 0) {
                    if let circular, circular.requiresSignature {
                        complianceToolbar(for: circular)
                    }
                    annotationToolbar
                }
            }
        }
        .overlay(alignment: .top) {
            if let statusMessage {
                Text(statusMessage)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(.white)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 9)
                    .background(Color.black.opacity(0.75))
                    .cornerRadius(14)
                    .padding(.top, 8)
            }
        }
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .toolbarBackground(Color.black, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .task { prepareLocalPDF() }
        .sheet(isPresented: $showNoteSheet) {
            NavigationStack {
                ZStack {
                    Color.black.ignoresSafeArea()
                    VStack(alignment: .leading, spacing: 12) {
                        Text("PDF Note")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(.white.opacity(0.65))

                        TextEditor(text: $noteText)
                            .scrollContentBackground(.hidden)
                            .foregroundColor(.white)
                            .padding(10)
                            .frame(minHeight: 160)
                            .background(Color.white.opacity(0.08))
                            .cornerRadius(12)

                        Spacer()
                    }
                    .padding(20)
                }
                .navigationTitle("Add Note")
                .navigationBarTitleDisplayMode(.inline)
                .toolbarColorScheme(.dark, for: .navigationBar)
                .toolbarBackground(Color.black, for: .navigationBar)
                .toolbarBackground(.visible, for: .navigationBar)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel") {
                            noteText = ""
                            showNoteSheet = false
                        }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Add") {
                            addNote()
                        }
                        .disabled(noteText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                }
            }
        }
    }

    init(title: String,
         sourceURL: URL?,
         annotation: DocumentAnnotation,
         circular: Circular? = nil,
         cacheKey: String? = nil,
         sourceRemoteModifiedAt: Date? = nil) {
        self.title = title
        self.sourceURL = sourceURL
        self.annotation = annotation
        self.circular = circular
        self.cacheKey = cacheKey ?? annotation.documentId
        self.sourceRemoteModifiedAt = sourceRemoteModifiedAt
    }

    private var emptyState: some View {
        VStack(spacing: 14) {
            Image(systemName: sourceURL == nil ? "doc.badge.exclamationmark" : "arrow.down.doc.fill")
                .font(.system(size: 44))
                .foregroundColor(.white.opacity(0.35))

            Text(sourceURL == nil ? "No PDF Attached" : "Preparing PDF")
                .font(.system(size: 19, weight: .semibold))
                .foregroundColor(.white)

            Text(statusMessage ?? "Attach, bundle, download, or sync a PDF before opening it in the viewer.")
                .font(.system(size: 14))
                .foregroundColor(.white.opacity(0.55))
                .multilineTextAlignment(.center)
                .padding(.horizontal, 28)
        }
    }

    private var annotationToolbar: some View {
        HStack(spacing: 14) {
            toolbarIconButton(
                label: isHorizontalScrolling ? "Vertical scrolling" : "Horizontal scrolling",
                systemImage: isHorizontalScrolling ? "arrow.up.and.down" : "arrow.left.and.right",
                isActive: isHorizontalScrolling,
                action: toggleScrollDirection
            )

            toolbarIconButton(
                label: isPageByPage ? "Continuous scrolling" : "Page by page",
                systemImage: isPageByPage ? "rectangle.stack" : "doc.plaintext",
                isActive: isPageByPage,
                action: togglePageMode
            )

            toolbarIconButton(label: "Bookmark", systemImage: "bookmark", action: bookmarkCurrentPage)
            toolbarIconButton(label: "Highlight", systemImage: "highlighter", action: highlightSelection)

            toolbarIconButton(label: "Note", systemImage: "square.and.pencil") {
                showNoteSheet = true
            }

            toolbarIconButton(label: "Save", systemImage: "square.and.arrow.down", action: savePDF)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity)
        .background(.ultraThinMaterial)
    }

    private func toggleScrollDirection() {
        withAnimation(.easeInOut(duration: 0.2)) {
            isHorizontalScrolling.toggle()
        }
        showStatus(isHorizontalScrolling ? "Horizontal scrolling enabled" : "Vertical scrolling enabled")
    }

    private func togglePageMode() {
        withAnimation(.easeInOut(duration: 0.2)) {
            isPageByPage.toggle()
        }
        showStatus(isPageByPage ? "Page-by-page enabled" : "Continuous scrolling enabled")
    }

    private func toolbarIconButton(label: String,
                                   systemImage: String,
                                   isActive: Bool = false,
                                   action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 19, weight: .semibold))
                .foregroundColor(.white)
                .frame(width: 46, height: 42)
                .background(
                    RoundedRectangle(cornerRadius: 10)
                        .fill(isActive ? Color(hex: "2564AA").opacity(0.95) : Color.white.opacity(0.10))
                )
        }
        .accessibilityLabel(label)
    }

    private func complianceToolbar(for circular: Circular) -> some View {
        let signed = appState.hasSignedCircular(circular.id)

        return HStack(spacing: 12) {
            Image(systemName: signed ? "checkmark.seal.fill" : "signature")
                .font(.system(size: 18, weight: .semibold))
                .foregroundColor(signed ? Color(hex: "86EFAC") : .white)

            VStack(alignment: .leading, spacing: 2) {
                Text(signed ? "Compliance Accepted" : "Accept Compliance")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(.white)
                Text(signed ? "You have signed this circular." : "Confirm you have read this circular.")
                    .font(.system(size: 11))
                    .foregroundColor(.white.opacity(0.55))
            }

            Spacer()

            if !signed {
                Button {
                    showSignConfirmation = true
                } label: {
                    Text("Sign")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(.white)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                        .background(Capsule().fill(Color(hex: "5D2BAE")))
                }
                .alert("Accept Compliance?", isPresented: $showSignConfirmation) {
                    Button("Accept & Sign") {
                        Task {
                            await appState.signCircular(circular.id)
                            showStatus(appState.pendingComplianceRecords.isEmpty ? "Compliance accepted and sent to Excel" : "Compliance accepted; Excel update pending")
                        }
                    }
                    Button("Cancel", role: .cancel) {}
                } message: {
                    Text("By signing, you confirm you have read and understood \"\(circular.title)\".")
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(Color.black.opacity(0.88))
    }

    private func prepareLocalPDF() {
        guard let sourceURL else {
            statusMessage = "This document record does not have a PDF file path or URL yet."
            return
        }

        do {
            let cachedURL = try appState.cachedPDFURL(
                for: cacheKey,
                sourceURL: sourceURL,
                remoteModifiedAt: sourceRemoteModifiedAt
            )
            localURL = try appState.localAnnotatedPDFURL(for: cachedURL, annotation: annotation)
            statusMessage = nil
        } catch {
            statusMessage = "Unable to prepare a local PDF copy."
        }
    }

    private func bookmarkCurrentPage() {
        guard let pageNumber = controller.currentPageNumber() else {
            showStatus("No page selected")
            return
        }

        var updated = currentAnnotation()
        updated.bookmarkedPage = pageNumber
        updated.updatedAt = Date()
        appState.updateAnnotation(updated)
        showStatus("Bookmarked page \(pageNumber)")
    }

    private func highlightSelection() {
        guard let selectedText = controller.highlightSelection() else {
            showStatus("Select text in the PDF first")
            return
        }

        var updated = currentAnnotation()
        if !updated.highlights.contains(selectedText) {
            updated.highlights.append(selectedText)
        }
        updated.updatedAt = Date()
        appState.updateAnnotation(updated)

        savePDF()
        showStatus("Highlight saved locally")
    }

    private func addNote() {
        let trimmed = noteText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        guard controller.addTextNote(trimmed) else {
            showStatus("Open a page before adding a note")
            return
        }

        var updated = currentAnnotation()
        let noteSummary = "Note: \(trimmed)"
        if !updated.highlights.contains(noteSummary) {
            updated.highlights.append(noteSummary)
        }
        updated.updatedAt = Date()
        appState.updateAnnotation(updated)

        noteText = ""
        showNoteSheet = false
        savePDF()
        showStatus("Note saved locally")
    }

    private func currentAnnotation() -> DocumentAnnotation {
        appState.documentAnnotations.first(where: { $0.id == annotation.id }) ?? annotation
    }

    private func savePDF() {
        guard let localURL else { return }
        if controller.save(to: localURL) {
            showStatus("Saved locally")
        } else {
            showStatus("Unable to save PDF")
        }
    }

    private func showStatus(_ message: String) {
        statusMessage = message
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
            if statusMessage == message {
                statusMessage = nil
            }
        }
    }
}

final class PDFViewerController {
    weak var pdfView: PDFView?
    private var cachedSelection: PDFSelection?

    func currentPageNumber() -> Int? {
        guard let pdfView, let document = pdfView.document, let page = pdfView.currentPage else { return nil }
        return document.index(for: page) + 1
    }

    func cacheCurrentSelection() {
        guard let selection = pdfView?.currentSelection,
              let selectedText = selection.string?.trimmingCharacters(in: .whitespacesAndNewlines),
              !selectedText.isEmpty else { return }
        cachedSelection = selection
    }

    func clearCachedSelection() {
        cachedSelection = nil
    }

    func highlightSelection() -> String? {
        guard let pdfView,
              let selection = pdfView.currentSelection ?? cachedSelection,
              let selectedText = selection.string?.trimmingCharacters(in: .whitespacesAndNewlines),
              !selectedText.isEmpty else { return nil }

        let lineSelections = selection.selectionsByLine()
        let selections = lineSelections.isEmpty ? [selection] : lineSelections
        var didHighlight = false

        for selectedLine in selections {
            for page in selectedLine.pages {
                let bounds = selectedLine.bounds(for: page)
                guard !bounds.isNull, !bounds.isEmpty else { continue }

                let highlight = PDFAnnotation(bounds: bounds, forType: .highlight, withProperties: nil)
                highlight.color = UIColor.systemYellow.withAlphaComponent(0.45)
                page.addAnnotation(highlight)
                didHighlight = true
            }
        }

        if didHighlight {
            pdfView.clearSelection()
            clearCachedSelection()
            return selectedText
        }

        return nil
    }

    func addTextNote(_ text: String) -> Bool {
        guard let pdfView, let page = pdfView.currentPage else { return false }
        let pageBounds = page.bounds(for: .cropBox)
        let noteBounds = CGRect(
            x: pageBounds.minX + 36,
            y: pageBounds.maxY - 120,
            width: min(240, pageBounds.width - 72),
            height: 72
        )
        let note = PDFAnnotation(bounds: noteBounds, forType: .freeText, withProperties: nil)
        note.contents = text
        note.font = UIFont.systemFont(ofSize: 13)
        note.fontColor = .black
        note.color = UIColor.systemYellow.withAlphaComponent(0.85)
        page.addAnnotation(note)
        return true
    }

    func save(to url: URL) -> Bool {
        pdfView?.document?.write(to: url) ?? false
    }
}

struct PDFKitRepresentedView: UIViewRepresentable {
    let url: URL
    let bookmarkPage: Int?
    let displayMode: PDFDisplayMode
    let displayDirection: PDFDisplayDirection
    let controller: PDFViewerController

    func makeUIView(context: Context) -> PDFView {
        let pdfView = PDFView()
        configure(pdfView)
        controller.pdfView = pdfView
        context.coordinator.observeSelectionChanges(in: pdfView, controller: controller)
        return pdfView
    }

    func updateUIView(_ pdfView: PDFView, context: Context) {
        controller.pdfView = pdfView
        configure(pdfView)

        guard context.coordinator.loadedURL != url else { return }
        context.coordinator.loadedURL = url
        controller.clearCachedSelection()
        pdfView.document = PDFDocument(url: url)

        if let bookmarkPage,
           let document = pdfView.document,
           bookmarkPage > 0,
           bookmarkPage <= document.pageCount,
           let page = document.page(at: bookmarkPage - 1) {
            pdfView.go(to: page)
        }
    }

    private func configure(_ pdfView: PDFView) {
        pdfView.autoScales = true
        pdfView.displayMode = displayMode
        pdfView.displayDirection = displayDirection
        pdfView.backgroundColor = .black
    }

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    final class Coordinator {
        var loadedURL: URL?
        private var selectionObserver: NSObjectProtocol?

        func observeSelectionChanges(in pdfView: PDFView, controller: PDFViewerController) {
            if let selectionObserver {
                NotificationCenter.default.removeObserver(selectionObserver)
            }

            selectionObserver = NotificationCenter.default.addObserver(
                forName: .PDFViewSelectionChanged,
                object: pdfView,
                queue: .main
            ) { [weak controller] _ in
                controller?.cacheCurrentSelection()
            }
        }

        deinit {
            if let selectionObserver {
                NotificationCenter.default.removeObserver(selectionObserver)
            }
        }
    }
}
