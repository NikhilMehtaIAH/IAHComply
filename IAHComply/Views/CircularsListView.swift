import SwiftUI

enum CircularFilter: String, CaseIterable {
    case all = "All", pending = "Pending", signed = "Signed"
}

struct CircularsListView: View {
    @EnvironmentObject var appState: AppState
    @State private var filter: CircularFilter = .all
    @State private var showPDFWorkspace = false

    var filtered: [Circular] {
        switch filter {
        case .all:     return appState.circulars
        case .pending: return appState.circulars.filter { $0.requiresSignature && !appState.hasSignedCircular($0.id) }
        case .signed:  return appState.circulars.filter { $0.requiresSignature && appState.hasSignedCircular($0.id) }
        }
    }

    var pendingCount: Int { appState.circulars.filter { $0.requiresSignature && !appState.hasSignedCircular($0.id) }.count }
    var signedCount:  Int { appState.circulars.filter { $0.requiresSignature && appState.hasSignedCircular($0.id) }.count }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            VStack(spacing: 0) {
                // Stats bar
                HStack(spacing: 10) {
                    StatPill(label: "Total",   value: appState.circulars.count, accent: "FFFFFF")
                    StatPill(label: "Pending", value: pendingCount,             accent: "FCA5A5")
                    StatPill(label: "Signed",  value: signedCount,              accent: "86EFAC")
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .background(Color(hex: "5D2BAE"))

                // Filter pills
                HStack(spacing: 8) {
                    ForEach(CircularFilter.allCases, id: \.self) { f in
                        Button {
                            withAnimation(.easeInOut(duration: 0.2)) { filter = f }
                        } label: {
                            Text(f == .pending && pendingCount > 0 ? "\(f.rawValue) (\(pendingCount))" : f.rawValue)
                                .font(.system(size: 13, weight: .medium))
                                .foregroundColor(filter == f ? .white : .white.opacity(0.6))
                                .padding(.horizontal, 16)
                                .padding(.vertical, 7)
                                .background(
                                    Capsule()
                                        .fill(filter == f ? Color(hex: "5D2BAE") : Color.white.opacity(0.1))
                                )
                        }
                    }
                    Spacer()
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 12)

                Divider().background(Color.white.opacity(0.08))

                if filtered.isEmpty {
                    Spacer()
                    VStack(spacing: 10) {
                        Image(systemName: "checkmark.circle")
                            .font(.system(size: 44))
                            .foregroundColor(.white.opacity(0.3))
                        Text("All clear")
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundColor(.white)
                        Text("No \(filter.rawValue.lowercased()) circulars or bulletins.")
                            .font(.system(size: 14))
                            .foregroundColor(.white.opacity(0.5))
                    }
                    Spacer()
                } else {
                    ScrollView(showsIndicators: false) {
                        LazyVStack(spacing: 10) {
                            ForEach(filtered) { circular in
                                Button {
                                    appState.openPDFTab(for: circular)
                                    showPDFWorkspace = true
                                } label: {
                                    CircularRow(
                                        circular: circular,
                                        signed: appState.hasSignedCircular(circular.id)
                                    )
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
        .navigationTitle("Circulars & Bulletins")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .toolbarBackground(Color(hex: "5D2BAE"), for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .fullScreenCover(isPresented: $showPDFWorkspace) {
            PDFWorkspaceView()
                .environmentObject(appState)
        }
    }
}

struct StatPill: View {
    let label: String
    let value: Int
    let accent: String
    var body: some View {
        VStack(spacing: 2) {
            Text("\(value)")
                .font(.system(size: 20, weight: .bold))
                .foregroundColor(Color(hex: accent))
            Text(label)
                .font(.system(size: 11))
                .foregroundColor(Color(hex: accent).opacity(0.8))
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
        .background(Color.white.opacity(0.1))
        .cornerRadius(10)
    }
}

struct CircularRow: View {
    let circular: Circular
    let signed: Bool

    private let dateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        return formatter
    }()

    private var priorityColor: Color {
        switch circular.priority {
        case .normal:  return Color(hex: "2564AA")
        case .high:    return .orange
        case .urgent:  return .red
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Text(circular.type.uppercased())
                    .font(.system(size: 10, weight: .bold))
                    .foregroundColor(priorityColor)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(priorityColor.opacity(0.15))
                    .cornerRadius(5)

                if circular.priority != .normal {
                    Text(circular.priority.rawValue.uppercased())
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(priorityColor)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(priorityColor.opacity(0.15))
                        .cornerRadius(5)
                }

                Spacer()

                Image(systemName: statusIcon)
                    .font(.system(size: 14))
                    .foregroundColor(statusColor)
            }

            Text(circular.title)
                .font(.system(size: 16, weight: .semibold))
                .foregroundColor(.white)
                .lineLimit(2)

            HStack {
                Text(circular.refNumber)
                    .font(.system(size: 12))
                    .foregroundColor(.white.opacity(0.45))
                Text(circular.fileSize)
                    .font(.system(size: 12))
                    .foregroundColor(.white.opacity(0.35))
                Spacer()
                Text(dateFormatter.string(from: circular.issuedDate))
                    .font(.system(size: 12))
                    .foregroundColor(.white.opacity(0.45))
            }
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color(hex: "111111"))
                .overlay(
                    RoundedRectangle(cornerRadius: 16)
                        .strokeBorder(
                            borderColor,
                            lineWidth: 1
                        )
                )
        )
    }

    private var statusIcon: String {
        guard circular.requiresSignature else { return "doc.text.fill" }
        return signed ? "checkmark.seal.fill" : "clock.fill"
    }

    private var statusColor: Color {
        guard circular.requiresSignature else { return Color(hex: "7BB4E8") }
        return signed ? Color(hex: "86EFAC") : Color(hex: "FCA5A5")
    }

    private var borderColor: Color {
        guard circular.requiresSignature else { return Color(hex: "7BB4E8").opacity(0.2) }
        return signed ? Color(hex: "86EFAC").opacity(0.3) : Color(hex: "FCA5A5").opacity(0.3)
    }
}
