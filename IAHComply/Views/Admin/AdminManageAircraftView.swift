import SwiftUI

struct AdminManageAircraftView: View {
    @EnvironmentObject var appState: AppState
    @State private var aircraftName = ""
    @State private var showAdded = false
    @State private var aircraftToDelete: AircraftFolder? = nil
    @State private var showDeleteConfirm = false

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            ScrollView(showsIndicators: false) {
                VStack(spacing: 20) {
                    FormCard {
                        FormField(label: "Aircraft Name", required: true) {
                            AdminTextField(text: $aircraftName, placeholder: "e.g. Gulfstream G800")
                        }
                    }

                    Button { addAircraft() } label: {
                        HStack(spacing: 8) {
                            Image(systemName: showAdded ? "checkmark" : "airplane.circle.fill")
                            Text(showAdded ? "Added!" : "Add Aircraft")
                                .font(.system(size: 16, weight: .semibold))
                        }
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 15)
                        .background(
                            RoundedRectangle(cornerRadius: 12)
                                .fill(aircraftName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                                      ? Color.white.opacity(0.1)
                                      : Color(hex: "2564AA"))
                        )
                    }
                    .disabled(aircraftName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

                    VStack(alignment: .leading, spacing: 0) {
                        SectionHeader("CURRENT AIRCRAFT")
                        VStack(spacing: 10) {
                            ForEach(appState.aircraftFolders) { folder in
                                HStack(spacing: 12) {
                                    ZStack {
                                        RoundedRectangle(cornerRadius: 10)
                                            .fill(Color(hex: "1C2B4A"))
                                            .frame(width: 42, height: 42)
                                        Text(folder.shortCode)
                                            .font(.system(size: 12, weight: .bold))
                                            .foregroundColor(.white)
                                    }

                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(folder.displayName)
                                            .font(.system(size: 14, weight: .semibold))
                                            .foregroundColor(.white)
                                        Text(folder.aircraftType == nil ? "Custom aircraft" : "Built-in aircraft")
                                            .font(.system(size: 11))
                                            .foregroundColor(.white.opacity(0.45))
                                    }

                                    Spacer()

                                    Button {
                                        aircraftToDelete = folder
                                        showDeleteConfirm = true
                                    } label: {
                                        Image(systemName: "trash")
                                            .font(.system(size: 14))
                                            .foregroundColor(Color(hex: "DC2626"))
                                            .frame(width: 34, height: 34)
                                            .background(Color(hex: "FCA5A5").opacity(0.18))
                                            .cornerRadius(9)
                                    }
                                    .accessibilityLabel("Delete aircraft")
                                }
                                .padding(14)
                                .background(
                                    RoundedRectangle(cornerRadius: 14)
                                        .fill(Color(hex: "111111"))
                                        .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(Color.white.opacity(0.07), lineWidth: 1))
                                )
                            }
                        }
                    }
                }
                .padding(16)
                .padding(.bottom, 32)
            }
        }
        .navigationTitle("Manage Aircraft")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .toolbarBackground(Color(hex: "2564AA"), for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .alert("Delete Aircraft?",
               isPresented: $showDeleteConfirm,
               presenting: aircraftToDelete) { folder in
            Button("Delete", role: .destructive) { appState.removeAircraft(folder) }
            Button("Cancel", role: .cancel) {}
        } message: { folder in
            Text("Are you sure you want to delete \"\(folder.displayName)\"? Its manuals will also be removed. This cannot be undone.")
        }
    }

    private func addAircraft() {
        appState.addAircraft(name: aircraftName)
        aircraftName = ""
        withAnimation { showAdded = true }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { showAdded = false }
    }
}
