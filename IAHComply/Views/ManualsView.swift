import SwiftUI

struct ManualsView: View {
    @EnvironmentObject var appState: AppState

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            ScrollView(showsIndicators: false) {
                VStack(spacing: 14) {
                    ForEach(appState.aircraftFolders) { folder in
                        let docs = appState.documents(for: folder)
                        NavigationLink(destination: AircraftFolderView(folder: folder)) {
                            AircraftFolderCard(folder: folder, docCount: docs.count)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(16)
                .padding(.bottom, 32)
            }
        }
        .navigationTitle("Manuals")
        .navigationBarTitleDisplayMode(.large)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .toolbarBackground(Color(hex: "2564AA"), for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
    }
}

struct AircraftFolderCard: View {
    let folder: AircraftFolder
    let docCount: Int

    private let colors: [AircraftType: Color] = [
        .embraerLegacy:    Color(hex: "2564AA"),
        .gulfstream650:    Color(hex: "484CAA"),
        .bombardierGlobal: Color(hex: "5D2BAE"),
        .gulfstream700:    Color(hex: "3A59AA"),
    ]

    var body: some View {
        HStack(spacing: 16) {
            ZStack {
                RoundedRectangle(cornerRadius: 12)
                    .fill(folder.aircraftType.flatMap { colors[$0] } ?? Color(hex: "2564AA"))
                    .frame(width: 52, height: 52)
                Text(folder.shortCode)
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(.white)
            }

            VStack(alignment: .leading, spacing: 3) {
                Text(folder.displayName)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(.white)
                Text("\(docCount) document\(docCount == 1 ? "" : "s")")
                    .font(.system(size: 13))
                    .foregroundColor(.white.opacity(0.55))
            }

            Spacer()

            Image(systemName: "chevron.right")
                .font(.system(size: 14))
                .foregroundColor(.white.opacity(0.4))
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color(hex: "111111"))
                .overlay(
                    RoundedRectangle(cornerRadius: 16)
                        .strokeBorder(Color.white.opacity(0.08), lineWidth: 1)
                )
        )
    }
}

// MARK: - Aircraft Folder
struct AircraftFolderView: View {
    @EnvironmentObject var appState: AppState
    let folder: AircraftFolder

    var docs: [Document] { appState.documents(for: folder) }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            Group {
                if folder.aircraftType == .gulfstream700 {
                    G7RegistrationFoldersView()
                } else if docs.isEmpty {
                    EmptyManualsView(message: "No manuals have been uploaded for this aircraft yet.")
                } else {
                    DocumentsListView(docs: docs)
                }
            }
        }
        .navigationTitle(folder.displayName)
        .navigationBarTitleDisplayMode(.inline)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .toolbarBackground(Color(hex: "2564AA"), for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
    }
}

struct G7RegistrationFoldersView: View {
    @EnvironmentObject var appState: AppState
    @State private var showPDFWorkspace = false

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 14) {
                ForEach(G7AircraftRegistration.allCases) { registration in
                    NavigationLink(destination: G7RegistrationFolderView(registration: registration)) {
                        RegistrationFolderCard(
                            registration: registration,
                            docCount: appState.documents(for: registration).count
                        )
                    }
                    .buttonStyle(.plain)
                }

                if !appState.unassignedG7Documents.isEmpty {
                    Text("GENERAL G7 MANUALS")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(.white.opacity(0.4))
                        .tracking(1.0)
                        .padding(.top, 8)
                    ForEach(appState.unassignedG7Documents) { doc in
                        Button {
                            appState.openPDFTab(for: doc)
                            showPDFWorkspace = true
                        } label: {
                            DocumentRow(document: doc)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(16)
            .padding(.bottom, 32)
        }
        .fullScreenCover(isPresented: $showPDFWorkspace) {
            PDFWorkspaceView()
                .environmentObject(appState)
        }
    }
}

struct G7RegistrationFolderView: View {
    @EnvironmentObject var appState: AppState
    let registration: G7AircraftRegistration

    private var docs: [Document] { appState.documents(for: registration) }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            if docs.isEmpty {
                EmptyManualsView(message: "No manuals have been uploaded for \(registration.rawValue) yet.")
            } else {
                DocumentsListView(docs: docs)
            }
        }
        .navigationTitle(registration.rawValue)
        .navigationBarTitleDisplayMode(.inline)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .toolbarBackground(Color(hex: "2564AA"), for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
    }
}

struct RegistrationFolderCard: View {
    let registration: G7AircraftRegistration
    let docCount: Int

    var body: some View {
        HStack(spacing: 16) {
            ZStack {
                RoundedRectangle(cornerRadius: 12)
                    .fill(Color(hex: "1C2B4A"))
                    .frame(width: 52, height: 52)
                Image(systemName: "airplane")
                    .font(.system(size: 22))
                    .foregroundColor(Color(hex: "7BB4E8"))
            }

            VStack(alignment: .leading, spacing: 3) {
                Text(registration.rawValue)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(.white)
                Text("\(docCount) document\(docCount == 1 ? "" : "s")")
                    .font(.system(size: 13))
                    .foregroundColor(.white.opacity(0.55))
            }

            Spacer()

            Image(systemName: "chevron.right")
                .font(.system(size: 14))
                .foregroundColor(.white.opacity(0.4))
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color(hex: "111111"))
                .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(Color.white.opacity(0.08), lineWidth: 1))
        )
    }
}

struct DocumentsListView: View {
    @EnvironmentObject var appState: AppState
    @State private var showPDFWorkspace = false
    let docs: [Document]

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 10) {
                ForEach(docs) { doc in
                    Button {
                        appState.openPDFTab(for: doc)
                        showPDFWorkspace = true
                    } label: {
                        DocumentRow(document: doc)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(16)
            .padding(.bottom, 32)
        }
        .fullScreenCover(isPresented: $showPDFWorkspace) {
            PDFWorkspaceView()
                .environmentObject(appState)
        }
    }
}

struct EmptyManualsView: View {
    let message: String

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: "folder")
                .font(.system(size: 48))
                .foregroundColor(.white.opacity(0.3))
            Text("No documents")
                .font(.system(size: 18, weight: .semibold))
                .foregroundColor(.white)
            Text(message)
                .font(.system(size: 14))
                .foregroundColor(.white.opacity(0.5))
                .multilineTextAlignment(.center)
                .padding(.horizontal, 40)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

struct DocumentRow: View {
    let document: Document

    var body: some View {
        HStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 10)
                    .fill(Color(hex: "1C2B4A"))
                    .frame(width: 46, height: 46)
                Image(systemName: "doc.fill")
                    .font(.system(size: 20))
                    .foregroundColor(Color(hex: "2564AA"))
            }

            VStack(alignment: .leading, spacing: 3) {
                Text(document.title)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(.white)
                HStack(spacing: 8) {
                    Text(document.type)
                        .font(.system(size: 11, weight: .medium))
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(Color(hex: "2564AA").opacity(0.25))
                        .cornerRadius(5)
                        .foregroundColor(Color(hex: "7BB4E8"))
                    Text(document.fileSize)
                        .font(.system(size: 11))
                        .foregroundColor(.white.opacity(0.45))
                }
            }

            Spacer()

            Image(systemName: "chevron.right")
                .font(.system(size: 13))
                .foregroundColor(.white.opacity(0.35))
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 14)
                .fill(Color(hex: "111111"))
                .overlay(
                    RoundedRectangle(cornerRadius: 14)
                        .strokeBorder(Color.white.opacity(0.07), lineWidth: 1)
                )
        )
    }
}

struct TagBadge: View {
    let text: String
    let color: String
    var body: some View {
        Text(text)
            .font(.system(size: 11, weight: .medium))
            .foregroundColor(Color(hex: color))
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(Color(hex: color).opacity(0.2))
            .cornerRadius(6)
    }
}

struct InfoSection<Content: View>: View {
    let title: String
    @ViewBuilder let content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title.uppercased())
                .font(.system(size: 11, weight: .semibold))
                .foregroundColor(.white.opacity(0.4))
                .tracking(1.0)
            content()
        }
    }
}
