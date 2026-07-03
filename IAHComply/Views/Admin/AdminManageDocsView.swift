import SwiftUI

struct AdminManageDocsView: View {
    @EnvironmentObject var appState: AppState
    @State private var selectedFolder = AircraftFolder(aircraftType: .embraerLegacy)
    @State private var docToDelete: Document? = nil
    @State private var showDeleteConfirm = false

    var currentDocs: [Document] { appState.documents(for: selectedFolder) }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            VStack(spacing: 0) {
                // Aircraft picker
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(appState.aircraftFolders) { folder in
                            Button {
                                withAnimation(.easeInOut(duration: 0.2)) { selectedFolder = folder }
                            } label: {
                                Text(folder.shortCode)
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundColor(selectedFolder == folder ? .white : .white.opacity(0.55))
                                    .padding(.horizontal, 14).padding(.vertical, 7)
                                    .background(Capsule().fill(selectedFolder == folder
                                                               ? Color(hex: "2564AA")
                                                               : Color.white.opacity(0.08)))
                            }
                        }
                    }
                    .padding(.horizontal, 14).padding(.vertical, 12)
                }

                Divider().background(Color.white.opacity(0.08))

                if currentDocs.isEmpty {
                    Spacer()
                    VStack(spacing: 10) {
                        Image(systemName: "folder").font(.system(size: 44)).foregroundColor(.white.opacity(0.3))
                        Text("No documents").font(.system(size: 18, weight: .semibold)).foregroundColor(.white)
                        Text("No manuals uploaded for \(selectedFolder.displayName) yet.")
                            .font(.system(size: 14)).foregroundColor(.white.opacity(0.5)).multilineTextAlignment(.center)
                    }
                    Spacer()
                } else {
                    List {
                        ForEach(currentDocs) { doc in
                            HStack(spacing: 12) {
                                Image(systemName: "doc.fill")
                                    .foregroundColor(Color(hex: "2564AA"))
                                    .frame(width: 20)
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(doc.title).font(.system(size: 14, weight: .semibold)).foregroundColor(.white)
                                    Text(docMeta(for: doc)).font(.system(size: 12)).foregroundColor(.white.opacity(0.45))
                                }
                                Spacer()
                                Button {
                                    docToDelete = doc
                                    showDeleteConfirm = true
                                } label: {
                                    Image(systemName: "trash").foregroundColor(.red.opacity(0.8))
                                }
                            }
                            .listRowBackground(Color(hex: "111111"))
                            .listRowSeparatorTint(Color.white.opacity(0.06))
                        }
                    }
                    .listStyle(.plain)
                    .scrollContentBackground(.hidden)
                }
            }
        }
        .navigationTitle("Manage Documents")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .toolbarBackground(Color(hex: "484CAA"), for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .onAppear { validateSelectedFolder() }
        .onChange(of: appState.aircraftFolders) { _, _ in validateSelectedFolder() }
        .alert("Delete Document?",
               isPresented: $showDeleteConfirm,
               presenting: docToDelete) { doc in
            Button("Delete", role: .destructive) {
                Task {
                    if !(await appState.deleteSharePointItem(itemId: doc.sharePointItemId)) {
                        appState.removeDocument(id: doc.id)
                    }
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: { doc in
            Text("Are you sure you want to delete \"\(doc.title)\"? This cannot be undone.")
        }
    }

    private func validateSelectedFolder() {
        guard !appState.aircraftFolders.contains(selectedFolder), let first = appState.aircraftFolders.first else { return }
        selectedFolder = first
    }

    private func docMeta(for doc: Document) -> String {
        var parts = [doc.type, doc.fileSize]
        if let registration = doc.aircraftRegistration {
            parts.append(registration.rawValue)
        }
        return parts.joined(separator: " · ")
    }
}
