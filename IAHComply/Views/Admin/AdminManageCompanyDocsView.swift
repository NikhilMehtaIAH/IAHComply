import SwiftUI

struct AdminManageCompanyDocsView: View {
    @EnvironmentObject var appState: AppState
    @State private var selectedCategory = "All"
    @State private var docToDelete: CompanyDoc? = nil
    @State private var showDeleteConfirm = false

    private var categories: [String] { ["All"] + appState.companyDocCategories }

    private var currentDocs: [CompanyDoc] {
        selectedCategory == "All"
            ? appState.companyDocs
            : appState.companyDocs.filter { $0.category == selectedCategory }
    }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            VStack(spacing: 0) {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(categories, id: \.self) { category in
                            Button {
                                withAnimation(.easeInOut(duration: 0.2)) { selectedCategory = category }
                            } label: {
                                Text(category)
                                    .font(.system(size: 13, weight: .medium))
                                    .foregroundColor(selectedCategory == category ? .white : .white.opacity(0.6))
                                    .padding(.horizontal, 14)
                                    .padding(.vertical, 7)
                                    .background(
                                        Capsule()
                                            .fill(selectedCategory == category
                                                  ? Color(hex: "16A34A")
                                                  : Color.white.opacity(0.1))
                                    )
                            }
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 12)
                }

                Divider().background(Color.white.opacity(0.08))

                if currentDocs.isEmpty {
                    Spacer()
                    VStack(spacing: 10) {
                        Image(systemName: "doc.text.magnifyingglass")
                            .font(.system(size: 44))
                            .foregroundColor(.white.opacity(0.3))
                        Text("No company documents")
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundColor(.white)
                        Text(selectedCategory == "All"
                             ? "Add company documents before managing them."
                             : "No documents in this category yet.")
                            .font(.system(size: 14))
                            .foregroundColor(.white.opacity(0.5))
                            .multilineTextAlignment(.center)
                    }
                    .padding(.horizontal, 24)
                    Spacer()
                } else {
                    List {
                        ForEach(currentDocs) { doc in
                            HStack(spacing: 12) {
                                Image(systemName: "doc.richtext.fill")
                                    .foregroundColor(Color(hex: "16A34A"))
                                    .frame(width: 22)

                                VStack(alignment: .leading, spacing: 4) {
                                    Text(doc.title)
                                        .font(.system(size: 14, weight: .semibold))
                                        .foregroundColor(.white)
                                        .lineLimit(2)
                                    HStack(spacing: 8) {
                                        Text(doc.category)
                                            .font(.system(size: 11, weight: .medium))
                                            .foregroundColor(Color(hex: "16A34A"))
                                        Text(doc.fileSize)
                                            .font(.system(size: 11))
                                            .foregroundColor(.white.opacity(0.45))
                                    }
                                }

                                Spacer()

                                Button {
                                    docToDelete = doc
                                    showDeleteConfirm = true
                                } label: {
                                    Image(systemName: "trash")
                                        .font(.system(size: 14))
                                        .foregroundColor(Color(hex: "DC2626"))
                                        .frame(width: 34, height: 34)
                                        .background(Color(hex: "FCA5A5").opacity(0.18))
                                        .cornerRadius(9)
                                }
                                .accessibilityLabel("Delete company document")
                            }
                            .padding(.vertical, 4)
                            .listRowBackground(Color(hex: "111111"))
                            .listRowSeparatorTint(Color.white.opacity(0.06))
                        }
                    }
                    .listStyle(.plain)
                    .scrollContentBackground(.hidden)
                }
            }
        }
        .navigationTitle("Manage Company Docs")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .toolbarBackground(Color(hex: "16A34A").opacity(0.8), for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .alert("Delete Company Document?",
               isPresented: $showDeleteConfirm,
               presenting: docToDelete) { doc in
            Button("Delete", role: .destructive) {
                Task {
                    if !(await appState.deleteSharePointItem(itemId: doc.sharePointItemId)) {
                        appState.removeCompanyDoc(id: doc.id)
                    }
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: { doc in
            Text("Are you sure you want to delete \"\(doc.title)\"? This cannot be undone.")
        }
    }
}
