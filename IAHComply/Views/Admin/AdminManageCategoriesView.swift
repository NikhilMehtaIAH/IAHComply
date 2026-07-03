import SwiftUI

struct AdminManageCategoriesView: View {
    @EnvironmentObject var appState: AppState
    @State private var newCatName = ""
    @State private var editingCat: String? = nil
    @State private var editingName = ""
    @State private var catToDelete: String? = nil
    @State private var showDeleteAlert = false

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            VStack(spacing: 0) {
                // Add new category
                HStack(spacing: 10) {
                    TextField("", text: $newCatName)
                        .placeholder(when: newCatName.isEmpty) {
                            Text("New category name…").foregroundColor(.white.opacity(0.35))
                        }
                        .font(.system(size: 14)).foregroundColor(.white)
                        .padding(.horizontal, 12).padding(.vertical, 10)
                        .background(RoundedRectangle(cornerRadius: 10).fill(Color.white.opacity(0.07))
                            .overlay(RoundedRectangle(cornerRadius: 10)
                                .strokeBorder(Color.white.opacity(0.1), lineWidth: 1)))
                        .submitLabel(.done)
                        .onSubmit { addCategory() }

                    Button { addCategory() } label: {
                        Image(systemName: "plus")
                            .font(.system(size: 16, weight: .bold)).foregroundColor(.white)
                            .frame(width: 40, height: 40)
                            .background(RoundedRectangle(cornerRadius: 10)
                                .fill(newCatName.isEmpty ? Color.white.opacity(0.1) : Color(hex: "484CAA")))
                    }
                    .disabled(newCatName.isEmpty)
                }
                .padding(.horizontal, 16).padding(.vertical, 14)

                Divider().background(Color.white.opacity(0.08))

                List {
                    ForEach(appState.companyDocCategories, id: \.self) { cat in
                        let docCount = appState.companyDocs.filter { $0.category == cat }.count
                        let isDefault = DEFAULT_CATEGORIES.contains(cat)

                        HStack(spacing: 12) {
                            if editingCat == cat {
                                TextField("", text: $editingName)
                                    .font(.system(size: 14, weight: .semibold)).foregroundColor(.white)
                                    .submitLabel(.done).onSubmit { commitRename(cat) }
                                Spacer()
                                Button { commitRename(cat) } label: {
                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundColor(Color(hex: "484CAA"))
                                }
                            } else {
                                VStack(alignment: .leading, spacing: 3) {
                                    HStack(spacing: 6) {
                                        Text(cat).font(.system(size: 14, weight: .semibold)).foregroundColor(.white)
                                        if isDefault {
                                            Text("Default").font(.system(size: 10, weight: .medium))
                                                .foregroundColor(Color(hex: "484CAA"))
                                                .padding(.horizontal, 5).padding(.vertical, 2)
                                                .background(Color(hex: "484CAA").opacity(0.2)).cornerRadius(4)
                                        }
                                    }
                                    Text("\(docCount) doc\(docCount == 1 ? "" : "s")")
                                        .font(.system(size: 12)).foregroundColor(.white.opacity(0.4))
                                }
                                Spacer()
                                // Rename
                                Button {
                                    editingCat = cat
                                    editingName = cat
                                } label: {
                                    Image(systemName: "pencil").foregroundColor(.white.opacity(0.5))
                                }
                                // Delete
                                Button {
                                    catToDelete = cat
                                    showDeleteAlert = true
                                } label: {
                                    Image(systemName: "trash").foregroundColor(.red.opacity(0.7))
                                }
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
        .navigationTitle("Manage Categories")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .toolbarBackground(Color(hex: "484CAA"), for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .alert("Delete Category?", isPresented: $showDeleteAlert, presenting: catToDelete) { cat in
            Button("Delete", role: .destructive) {
                appState.removeCategory(cat)
                catToDelete = nil
            }
            Button("Cancel", role: .cancel) {}
        } message: { cat in
            let count = appState.companyDocs.filter { $0.category == cat }.count
            if count > 0 {
                Text("Are you sure you want to delete \"\(cat)\"? \(count) document\(count == 1 ? "" : "s") use this category.")
            } else {
                Text("Are you sure you want to delete \"\(cat)\"? This cannot be undone.")
            }
        }
    }

    private func addCategory() {
        let trimmed = newCatName.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return }
        appState.addCategory(trimmed)
        newCatName = ""
    }

    private func commitRename(_ old: String) {
        let trimmed = editingName.trimmingCharacters(in: .whitespaces)
        if !trimmed.isEmpty && trimmed != old {
            appState.renameCategory(from: old, to: trimmed)
        }
        editingCat = nil
    }
}

