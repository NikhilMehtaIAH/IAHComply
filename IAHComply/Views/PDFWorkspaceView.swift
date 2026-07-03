import SwiftUI

private enum PDFLibrarySection: String, CaseIterable {
    case open = "Open"
    case manuals = "Manuals"
    case circulars = "Circulars"
    case companyDocs = "Company Docs"

    var iconName: String {
        switch self {
        case .open: return "rectangle.stack.fill"
        case .manuals: return "book.fill"
        case .circulars: return "bell.fill"
        case .companyDocs: return "briefcase.fill"
        }
    }
}

struct PDFWorkspaceView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ZStack {
                Color.black.ignoresSafeArea()

                if appState.openPDFTabs.isEmpty {
                    emptyState
                } else {
                    HStack(spacing: 0) {
                        if !appState.isPDFTabRailCollapsed {
                            PDFTabRailView()
                                .frame(width: 286)
                                .transition(.move(edge: .leading).combined(with: .opacity))
                        }

                        VStack(spacing: 0) {
                            PDFHorizontalTabBar()
                            activeViewer
                        }
                    }
                }

            }
            .navigationTitle("PDF Tabs")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarColorScheme(.dark, for: .navigationBar)
            .toolbarBackground(Color.black, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            appState.setPDFTabRailCollapsed(!appState.isPDFTabRailCollapsed)
                        }
                    } label: {
                        Image(systemName: appState.isPDFTabRailCollapsed ? "sidebar.left" : "sidebar.left.hide")
                    }
                    .disabled(appState.openPDFTabs.isEmpty)
                    .accessibilityLabel(appState.isPDFTabRailCollapsed ? "Show PDF tabs" : "Minimize PDF tabs")
                }

                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var activeViewer: some View {
        if let activeTab = appState.activePDFTab,
           let context = appState.pdfViewerContext(for: activeTab) {
            PDFViewerView(
                title: context.title,
                sourceURL: context.sourceURL,
                annotation: context.annotation,
                circular: context.circular,
                cacheKey: activeTab.id,
                sourceRemoteModifiedAt: context.remoteModifiedAt
            )
            .id(activeTab.id)
        } else {
            MissingPDFTabView()
        }
    }

    private var emptyState: some View {
        VStack(spacing: 14) {
            Image(systemName: "rectangle.stack")
                .font(.system(size: 46))
                .foregroundColor(.white.opacity(0.35))
            Text("No Open PDFs")
                .font(.system(size: 20, weight: .semibold))
                .foregroundColor(.white)
            Text("Open a manual, circular or company document to start a PDF tab.")
                .font(.system(size: 14))
                .foregroundColor(.white.opacity(0.55))
                .multilineTextAlignment(.center)
                .padding(.horizontal, 34)
            Button("Close") {
                dismiss()
            }
            .font(.system(size: 15, weight: .semibold))
            .foregroundColor(.white)
            .padding(.horizontal, 18)
            .padding(.vertical, 10)
            .background(RoundedRectangle(cornerRadius: 10).fill(Color(hex: "2564AA")))
        }
    }
}

private struct PDFTabRailView: View {
    @EnvironmentObject private var appState: AppState
    @State private var selectedSection: PDFLibrarySection = .open

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("PDF NAVIGATOR")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(.white.opacity(0.45))
                    .tracking(1.0)
                Spacer()
                Button {
                    appState.closeAllPDFTabs()
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "xmark.circle")
                        Text("Close All")
                    }
                    .font(.system(size: 12, weight: .semibold))
                }
                .foregroundColor(.white.opacity(0.6))
                .accessibilityLabel("Close all PDF tabs")
            }
            .padding(.horizontal, 14)
            .padding(.top, 14)

            PDFRailSectionPicker(selectedSection: $selectedSection)
                .padding(.horizontal, 10)

            ScrollView(showsIndicators: false) {
                LazyVStack(spacing: 8) {
                    content
                }
                .padding(.horizontal, 10)
                .padding(.bottom, 14)
            }
        }
        .background(Color(hex: "0B0B0B"))
        .overlay(alignment: .trailing) {
            Rectangle()
                .fill(Color.white.opacity(0.08))
                .frame(width: 1)
        }
    }

    @ViewBuilder
    private var content: some View {
        switch selectedSection {
        case .open:
            if appState.openPDFTabs.isEmpty {
                PDFRailEmptyText(text: "No PDFs are currently open.")
            } else {
                ForEach(appState.openPDFTabs) { tab in
                    PDFRailTabButton(
                        tab: tab,
                        isActive: tab.id == appState.activePDFTab?.id
                    )
                }
            }
        case .manuals:
            ForEach(appState.documents) { document in
                PDFRailLibraryButton(
                    title: document.title,
                    subtitle: document.aircraftDisplayName,
                    iconName: PDFLibrarySection.manuals.iconName,
                    isOpen: appState.openPDFTabs.contains { $0.id == "manual-\(document.id)" }
                ) {
                    appState.openPDFTab(for: document)
                }
            }
        case .circulars:
            ForEach(appState.circulars) { circular in
                PDFRailLibraryButton(
                    title: circular.title,
                    subtitle: circular.refNumber,
                    iconName: PDFLibrarySection.circulars.iconName,
                    isOpen: appState.openPDFTabs.contains { $0.id == "circular-\(circular.id)" }
                ) {
                    appState.openPDFTab(for: circular)
                }
            }
        case .companyDocs:
            ForEach(appState.companyDocs) { companyDoc in
                PDFRailLibraryButton(
                    title: companyDoc.title,
                    subtitle: companyDoc.category,
                    iconName: PDFLibrarySection.companyDocs.iconName,
                    isOpen: appState.openPDFTabs.contains { $0.id == "companyDoc-\(companyDoc.id)" }
                ) {
                    appState.openPDFTab(for: companyDoc)
                }
            }
        }
    }
}

private struct PDFRailSectionPicker: View {
    @Binding var selectedSection: PDFLibrarySection

    var body: some View {
        VStack(spacing: 6) {
            ForEach(PDFLibrarySection.allCases, id: \.self) { section in
                Button {
                    selectedSection = section
                } label: {
                    HStack(spacing: 9) {
                        Image(systemName: section.iconName)
                            .font(.system(size: 13, weight: .semibold))
                            .frame(width: 18)
                        Text(section.rawValue)
                            .font(.system(size: 12, weight: .semibold))
                            .lineLimit(1)
                        Spacer()
                    }
                    .foregroundColor(selectedSection == section ? .white : .white.opacity(0.58))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 8)
                    .background(
                        RoundedRectangle(cornerRadius: 9)
                            .fill(selectedSection == section ? Color(hex: "2564AA") : Color.white.opacity(0.06))
                    )
                }
                .buttonStyle(.plain)
            }
        }
    }
}

private struct PDFRailLibraryButton: View {
    let title: String
    let subtitle: String
    let iconName: String
    let isOpen: Bool
    let onOpen: () -> Void

    var body: some View {
        Button(action: onOpen) {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: iconName)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(Color(hex: "7BB4E8"))
                    .frame(width: 24, height: 24)
                    .background(Circle().fill(Color.white.opacity(0.08)))

                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(.white)
                        .lineLimit(2)
                    Text(subtitle)
                        .font(.system(size: 11))
                        .foregroundColor(.white.opacity(0.45))
                        .lineLimit(1)
                }

                Spacer(minLength: 4)

                Image(systemName: isOpen ? "checkmark.circle.fill" : "plus.circle")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(isOpen ? Color(hex: "86EFAC") : .white.opacity(0.55))
                    .padding(.top, 2)
            }
            .padding(10)
            .background(
                RoundedRectangle(cornerRadius: 10)
                    .fill(Color.white.opacity(0.05))
                    .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Color.white.opacity(0.06), lineWidth: 1))
            )
        }
        .buttonStyle(.plain)
    }
}

private struct PDFRailEmptyText: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.system(size: 13))
            .foregroundColor(.white.opacity(0.45))
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(12)
            .background(RoundedRectangle(cornerRadius: 10).fill(Color.white.opacity(0.05)))
    }
}

private struct PDFRailTabButton: View {
    @EnvironmentObject private var appState: AppState
    let tab: OpenPDFTab
    let isActive: Bool

    var body: some View {
        Button {
            appState.selectPDFTab(tab.id)
        } label: {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: iconName)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(isActive ? .white : Color(hex: "7BB4E8"))
                    .frame(width: 24, height: 24)
                    .background(Circle().fill(isActive ? Color(hex: "2564AA") : Color.white.opacity(0.08)))

                VStack(alignment: .leading, spacing: 3) {
                    Text(tab.title)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(.white)
                        .lineLimit(2)
                    Text("\(tab.sourceKind.label) · \(tab.subtitle)")
                        .font(.system(size: 11))
                        .foregroundColor(.white.opacity(0.45))
                        .lineLimit(1)
                }

                Spacer(minLength: 4)

                Button {
                    appState.closePDFTab(tab.id)
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(.white.opacity(0.55))
                        .frame(width: 24, height: 24)
                }
                .accessibilityLabel("Close PDF tab")
            }
            .padding(10)
            .background(
                RoundedRectangle(cornerRadius: 10)
                    .fill(isActive ? Color(hex: "1C2B4A") : Color.white.opacity(0.05))
                    .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(isActive ? Color(hex: "2564AA").opacity(0.6) : Color.white.opacity(0.06), lineWidth: 1))
            )
        }
        .buttonStyle(.plain)
    }

    private var iconName: String {
        switch tab.sourceKind {
        case .manual: return "book.fill"
        case .circular: return "bell.fill"
        case .companyDoc: return "briefcase.fill"
        }
    }
}

private struct PDFHorizontalTabBar: View {
    @EnvironmentObject private var appState: AppState

    var body: some View {
        HStack(spacing: 8) {
            Button {
                withAnimation(.easeInOut(duration: 0.2)) {
                    appState.setPDFTabRailCollapsed(!appState.isPDFTabRailCollapsed)
                }
            } label: {
                Image(systemName: appState.isPDFTabRailCollapsed ? "sidebar.left" : "sidebar.left.hide")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(.white)
                    .frame(width: 44, height: 36)
                    .background(
                        RoundedRectangle(cornerRadius: 10)
                            .fill(Color(hex: "2564AA"))
                            .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Color.white.opacity(0.18), lineWidth: 1))
                    )
            }
            .accessibilityLabel(appState.isPDFTabRailCollapsed ? "Expand PDF tabs" : "Minimize PDF tabs")

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(appState.openPDFTabs) { tab in
                        HStack(spacing: 8) {
                            Button {
                                appState.selectPDFTab(tab.id)
                            } label: {
                                Text(tab.title)
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundColor(tab.id == appState.activePDFTab?.id ? .white : .white.opacity(0.58))
                                    .lineLimit(1)
                                    .frame(maxWidth: 180, alignment: .leading)
                            }

                            Button {
                                appState.closePDFTab(tab.id)
                            } label: {
                                Image(systemName: "xmark")
                                    .font(.system(size: 10, weight: .bold))
                                    .foregroundColor(.white.opacity(0.55))
                            }
                            .accessibilityLabel("Close PDF tab")
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(
                            Capsule()
                                .fill(tab.id == appState.activePDFTab?.id ? Color(hex: "2564AA") : Color.white.opacity(0.08))
                        )
                    }
                }
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 10)
        .background(Color.black)
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(Color.white.opacity(0.08))
                .frame(height: 1)
        }
    }
}

private struct MissingPDFTabView: View {
    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: "doc.badge.exclamationmark")
                .font(.system(size: 44))
                .foregroundColor(.white.opacity(0.35))
            Text("PDF Not Available")
                .font(.system(size: 18, weight: .semibold))
                .foregroundColor(.white)
            Text("This tab points to a document that is no longer available.")
                .font(.system(size: 14))
                .foregroundColor(.white.opacity(0.55))
                .multilineTextAlignment(.center)
                .padding(.horizontal, 28)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.black)
    }
}
