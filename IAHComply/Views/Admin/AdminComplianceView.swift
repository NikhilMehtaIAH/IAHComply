import SwiftUI

struct AdminComplianceView: View {
    @EnvironmentObject var appState: AppState

    private var requiredCirculars: [Circular] {
        appState.circulars.filter { $0.requiresSignature }
    }
    private var totalCirculars: Int { requiredCirculars.count }
    private var fullyCompliant: Int {
        requiredCirculars.filter { c in
            MOCK_EMPLOYEES.allSatisfy { e in c.signatures.contains { $0.employeeId == e.id } }
        }.count
    }
    private var totalPending: Int {
        requiredCirculars.reduce(0) { acc, c in
            acc + MOCK_EMPLOYEES.filter { e in !c.signatures.contains { $0.employeeId == e.id } }.count
        }
    }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            ScrollView(showsIndicators: false) {
                VStack(spacing: 16) {
                    // Summary
                    HStack(spacing: 10) {
                        ComplianceStat(label: "Circulars", value: "\(totalCirculars)", accent: "2564AA")
                        ComplianceStat(label: "Compliant", value: "\(fullyCompliant)", accent: "86EFAC")
                        ComplianceStat(label: "Pending Sigs", value: "\(totalPending)", accent: "FCA5A5")
                    }

                    if requiredCirculars.isEmpty {
                        VStack(spacing: 10) {
                            Image(systemName: "chart.bar").font(.system(size: 44)).foregroundColor(.white.opacity(0.3))
                            Text("No signature requirements").font(.system(size: 18, weight: .semibold)).foregroundColor(.white)
                            Text("Issue a circular with compliance required to track signatures.")
                                .font(.system(size: 14)).foregroundColor(.white.opacity(0.5))
                        }
                        .padding(.top, 40)
                    } else {
                        ForEach(requiredCirculars) { circular in
                            ComplianceCircularCard(circular: circular)
                        }
                    }
                }
                .padding(16).padding(.bottom, 32)
            }
        }
        .navigationTitle("Compliance Report")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .toolbarBackground(Color(hex: "3A59AA"), for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
    }
}

struct ComplianceCircularCard: View {
    @EnvironmentObject var appState: AppState
    let circular: Circular
    @State private var expanded = false
    @State private var showDeleteConfirm = false
    @State private var showRemindAll = false
    @State private var remindedEmployee: Employee? = nil

    private var signed: [Employee] { MOCK_EMPLOYEES.filter { e in circular.signatures.contains { $0.employeeId == e.id } } }
    private var unsigned: [Employee] { MOCK_EMPLOYEES.filter { e in !circular.signatures.contains { $0.employeeId == e.id } } }
    private var pct: Double { Double(signed.count) / Double(max(MOCK_EMPLOYEES.count, 1)) }

    var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack(alignment: .top, spacing: 10) {
                Button { withAnimation(.easeInOut(duration: 0.25)) { expanded.toggle() } } label: {
                    VStack(spacing: 12) {
                        HStack {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(circular.refNumber)
                                    .font(.system(size: 12)).foregroundColor(.white.opacity(0.5))
                                Text(circular.title)
                                    .font(.system(size: 15, weight: .semibold)).foregroundColor(.white)
                                    .multilineTextAlignment(.leading)
                            }
                            Spacer()
                            Image(systemName: expanded ? "chevron.up" : "chevron.down")
                                .font(.system(size: 13)).foregroundColor(.white.opacity(0.4))
                        }
                        // Progress
                        HStack(spacing: 10) {
                            GeometryReader { geo in
                                ZStack(alignment: .leading) {
                                    RoundedRectangle(cornerRadius: 3).fill(Color.white.opacity(0.1)).frame(height: 6)
                                    RoundedRectangle(cornerRadius: 3)
                                        .fill(pct == 1 ? Color(hex: "16A34A") : Color(hex: "2564AA"))
                                        .frame(width: geo.size.width * CGFloat(pct), height: 6)
                                }
                            }
                            .frame(height: 6)
                            Text("\(Int(pct * 100))%")
                                .font(.system(size: 12, weight: .semibold)).foregroundColor(.white.opacity(0.7))
                                .frame(minWidth: 36, alignment: .trailing)
                        }
                        HStack {
                            Text("\(signed.count)/\(MOCK_EMPLOYEES.count) signed")
                                .font(.system(size: 12)).foregroundColor(.white.opacity(0.5))
                            Spacer()
                        }
                    }
                    .padding(.leading, 16)
                    .padding(.vertical, 16)
                }
                .buttonStyle(.plain)

                Button { showDeleteConfirm = true } label: {
                    Image(systemName: "trash")
                        .font(.system(size: 14))
                        .foregroundColor(Color(hex: "DC2626"))
                        .frame(width: 34, height: 34)
                        .background(Color(hex: "FCA5A5").opacity(0.18))
                        .cornerRadius(9)
                }
                .padding(.top, 16)
                .padding(.trailing, 16)
                .accessibilityLabel("Delete circular")
            }

            // Expanded body
            if expanded {
                VStack(spacing: 10) {
                    // Unsigned
                    if !unsigned.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack(spacing: 6) {
                                Image(systemName: "exclamationmark.circle.fill")
                                    .foregroundColor(Color(hex: "DC2626"))
                                Text("Pending — \(unsigned.count) employee\(unsigned.count == 1 ? "" : "s")")
                                    .font(.system(size: 12, weight: .semibold)).foregroundColor(Color(hex: "DC2626"))
                                Spacer()
                                Button {
                                    showRemindAll = true
                                } label: {
                                    HStack(spacing: 4) {
                                        Image(systemName: "paperplane.fill").font(.system(size: 10))
                                        Text("Remind All").font(.system(size: 11, weight: .semibold))
                                    }
                                    .foregroundColor(Color(hex: "DC2626"))
                                    .padding(.horizontal, 8).padding(.vertical, 4)
                                    .background(Color(hex: "FCA5A5").opacity(0.25)).cornerRadius(7)
                                }
                            }
                            ForEach(unsigned) { emp in
                                HStack(spacing: 8) {
                                    ZStack {
                                        Circle().fill(Color(hex: "FCA5A5").opacity(0.25)).frame(width: 32, height: 32)
                                        Text(String(emp.name.prefix(1)))
                                            .font(.system(size: 13, weight: .bold)).foregroundColor(Color(hex: "DC2626"))
                                    }
                                    VStack(alignment: .leading, spacing: 1) {
                                        Text(emp.name).font(.system(size: 13, weight: .semibold)).foregroundColor(Color(hex: "7F1D1D"))
                                        Text(emp.role).font(.system(size: 11)).foregroundColor(Color(hex: "B91C1C"))
                                    }
                                    Spacer()
                                    Button { remindedEmployee = emp } label: {
                                        Image(systemName: "paperplane.fill")
                                            .font(.system(size: 13)).foregroundColor(Color(hex: "DC2626"))
                                            .frame(width: 30, height: 30)
                                            .background(Color(hex: "FCA5A5").opacity(0.25)).cornerRadius(8)
                                    }
                                }
                            }
                        }
                        .padding(12)
                        .background(RoundedRectangle(cornerRadius: 10).fill(Color(hex: "FFF5F5").opacity(0.06))
                            .overlay(RoundedRectangle(cornerRadius: 10)
                                .strokeBorder(Color(hex: "FCA5A5").opacity(0.3), lineWidth: 1)))
                    }

                    // Signed
                    if !signed.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack(spacing: 6) {
                                Image(systemName: "checkmark.circle.fill").foregroundColor(Color(hex: "16A34A"))
                                Text("Signed — \(signed.count) employee\(signed.count == 1 ? "" : "s")")
                                    .font(.system(size: 12, weight: .semibold)).foregroundColor(Color(hex: "16A34A"))
                            }
                            ForEach(signed) { emp in
                                HStack(spacing: 8) {
                                    ZStack {
                                        Circle().fill(Color(hex: "86EFAC").opacity(0.2)).frame(width: 32, height: 32)
                                        Text(String(emp.name.prefix(1)))
                                            .font(.system(size: 13, weight: .bold)).foregroundColor(Color(hex: "16A34A"))
                                    }
                                    VStack(alignment: .leading, spacing: 1) {
                                        Text(emp.name).font(.system(size: 13, weight: .semibold)).foregroundColor(Color(hex: "14532D"))
                                        Text(emp.role).font(.system(size: 11)).foregroundColor(Color(hex: "166534"))
                                    }
                                    Spacer()
                                    Image(systemName: "checkmark.seal.fill").foregroundColor(Color(hex: "86EFAC"))
                                }
                            }
                        }
                        .padding(12)
                        .background(RoundedRectangle(cornerRadius: 10).fill(Color(hex: "F0FDF4").opacity(0.04))
                            .overlay(RoundedRectangle(cornerRadius: 10)
                                .strokeBorder(Color(hex: "86EFAC").opacity(0.3), lineWidth: 1)))
                    }
                }
                .padding(.horizontal, 12).padding(.bottom, 14)
            }
        }
        .background(
            RoundedRectangle(cornerRadius: 16).fill(Color(hex: "111111"))
                .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(Color.white.opacity(0.08), lineWidth: 1))
        )
        .alert("Delete Circular?", isPresented: $showDeleteConfirm) {
            Button("Delete", role: .destructive) {
                Task {
                    if !(await appState.deleteSharePointItem(itemId: circular.sharePointItemId)) {
                        appState.removeCircular(id: circular.id)
                    }
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Are you sure you want to delete \"\(circular.refNumber)\"? This cannot be undone.")
        }
        .alert("Reminders Sent", isPresented: $showRemindAll) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Reminder notifications sent to \(unsigned.count) employee\(unsigned.count == 1 ? "" : "s") for \"\(circular.refNumber)\".")
        }
        .alert("Reminder Sent", isPresented: Binding(
            get: { remindedEmployee != nil },
            set: { if !$0 { remindedEmployee = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            if let emp = remindedEmployee {
                Text("A reminder has been sent to \(emp.name) for \"\(circular.refNumber)\".")
            }
        }
    }
}

struct ComplianceStat: View {
    let label: String
    let value: String
    let accent: String

    var body: some View {
        VStack(spacing: 4) {
            Text(value).font(.system(size: 24, weight: .bold)).foregroundColor(Color(hex: accent))
            Text(label).font(.system(size: 11)).foregroundColor(Color(hex: accent).opacity(0.7))
        }
        .frame(maxWidth: .infinity).padding(12)
        .background(Color(hex: "111111"))
        .cornerRadius(12)
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Color(hex: accent).opacity(0.25), lineWidth: 1))
    }
}
