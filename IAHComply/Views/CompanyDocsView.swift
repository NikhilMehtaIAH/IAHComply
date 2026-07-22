import SwiftUI

struct CompanyDocsView: View {
    @EnvironmentObject var appState: AppState
    @State private var selectedCategory = "Operations"
    @State private var showPDFWorkspace = false

    var categories: [String] { appState.companyDocCategories }

    var filtered: [CompanyDoc] {
        appState.companyDocs.filter { $0.category == selectedCategory }
    }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            VStack(spacing: 0) {
                // Category filter scroll
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(categories, id: \.self) { cat in
                            Button {
                                withAnimation(.easeInOut(duration: 0.2)) { selectedCategory = cat }
                            } label: {
                                Text(cat)
                                    .font(.system(size: 13, weight: .medium))
                                    .foregroundColor(selectedCategory == cat ? .white : .white.opacity(0.6))
                                    .padding(.horizontal, 14)
                                    .padding(.vertical, 7)
                                    .background(
                                        Capsule()
                                            .fill(selectedCategory == cat
                                                  ? Color(hex: "3A59AA")
                                                  : Color.white.opacity(0.1))
                                    )
                            }
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 12)
                }

                Divider().background(Color.white.opacity(0.08))

                if filtered.isEmpty {
                    Spacer()
                    VStack(spacing: 10) {
                        Image(systemName: "folder")
                            .font(.system(size: 44))
                            .foregroundColor(.white.opacity(0.3))
                        Text("No documents")
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundColor(.white)
                        Text("No documents in this category yet.")
                            .font(.system(size: 14))
                            .foregroundColor(.white.opacity(0.5))
                    }
                    Spacer()
                } else {
                    ScrollView(showsIndicators: false) {
                        LazyVStack(spacing: 10) {
                            ForEach(filtered) { doc in
                                Button {
                                    appState.openPDFTab(for: doc)
                                    showPDFWorkspace = true
                                } label: {
                                    CompanyDocRow(doc: doc)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(14)
                        .padding(.bottom, 32)
                    }
                }
            }
        }
        .navigationTitle("Company Documents")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .toolbarBackground(Color(hex: "3A59AA"), for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .onAppear(perform: ensureSelectedCategoryIsVisible)
        .onChange(of: appState.companyDocCategories) {
            ensureSelectedCategoryIsVisible()
        }
        .fullScreenCover(isPresented: $showPDFWorkspace) {
            PDFWorkspaceView()
                .environmentObject(appState)
        }
    }

    private func ensureSelectedCategoryIsVisible() {
        guard !categories.isEmpty else { return }
        if !categories.contains(selectedCategory) {
            selectedCategory = categories[0]
        }
    }
}

struct CompanyDocRow: View {
    let doc: CompanyDoc

    var body: some View {
        HStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 10)
                    .fill(Color(hex: "1A2545"))
                    .frame(width: 46, height: 46)
                Image(systemName: "doc.richtext.fill")
                    .font(.system(size: 20))
                    .foregroundColor(Color(hex: "3A59AA"))
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(doc.title)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(.white)
                    .lineLimit(2)
                HStack(spacing: 8) {
                    Text(doc.category)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(Color(hex: "3A59AA"))
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(Color(hex: "3A59AA").opacity(0.2))
                        .cornerRadius(5)
                    Text(doc.fileSize)
                        .font(.system(size: 11))
                        .foregroundColor(.white.opacity(0.4))
                }
            }

            Spacer()

            Image(systemName: "chevron.right")
                .font(.system(size: 13))
                .foregroundColor(.white.opacity(0.3))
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
