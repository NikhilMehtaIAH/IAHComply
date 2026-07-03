import SwiftUI

struct AccessGateView: View {
    @EnvironmentObject var adminState: AdminState
    @State private var code = ""
    @State private var showError = false
    @State private var isLoading = false
    @State private var shake = false

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            VStack(spacing: 0) {
                Spacer()

                // Logo
                VStack(spacing: 8) {
                    Image("iah-logo")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 72, height: 72)
                    Text("IAH Comply")
                        .font(.system(size: 28, weight: .bold))
                        .foregroundColor(.white)
                    Text("Document Management Portal")
                        .font(.system(size: 13))
                        .foregroundColor(.white.opacity(0.5))
                }

                Spacer()

                // Card
                VStack(spacing: 16) {
                    ZStack {
                        Circle()
                            .fill(Color(hex: "E8EDF6"))
                            .frame(width: 64, height: 64)
                        Image(systemName: "shield.fill")
                            .font(.system(size: 28))
                            .foregroundColor(Color(hex: "2564AA"))
                    }

                    Text("Restricted Access")
                        .font(.system(size: 20, weight: .bold))
                        .foregroundColor(.white)

                    Text("This app is for authorised IAH personnel only.\nEnter your access code to continue.")
                        .font(.system(size: 13))
                        .foregroundColor(.white.opacity(0.55))
                        .multilineTextAlignment(.center)
                        .lineSpacing(4)

                    // Input
                    TextField("", text: $code)
                        .placeholder(when: code.isEmpty) {
                            Text("Enter access code")
                                .foregroundColor(.white.opacity(0.4))
                        }
                        .font(.system(size: 16, weight: .medium))
                        .foregroundColor(.white)
                        .multilineTextAlignment(.center)
                        .tracking(4)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.characters)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 14)
                        .background(
                            RoundedRectangle(cornerRadius: 12)
                                .fill(Color.white.opacity(0.08))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 12)
                                        .strokeBorder(showError ? Color.red : Color.white.opacity(0.15), lineWidth: 1.5)
                                )
                        )
                        .offset(x: shake ? -8 : 0)
                        .animation(shake ? .easeInOut(duration: 0.05).repeatCount(6, autoreverses: true) : .default, value: shake)
                        .submitLabel(.go)
                        .onSubmit { attempt() }

                    if showError {
                        Text("Invalid access code. Please try again.")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundColor(Color(hex: "F87171"))
                    }

                    Button(action: attempt) {
                        HStack(spacing: 8) {
                            if isLoading {
                                ProgressView()
                                    .tint(.white)
                                    .scaleEffect(0.8)
                                Text("Verifying...")
                                    .font(.system(size: 16, weight: .semibold))
                                    .foregroundColor(.white)
                            } else {
                                Text("Access App")
                                    .font(.system(size: 16, weight: .semibold))
                                    .foregroundColor(.white)
                                Image(systemName: "arrow.right")
                                    .foregroundColor(.white)
                            }
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 15)
                        .background(
                            RoundedRectangle(cornerRadius: 12)
                                .fill(code.isEmpty ? Color.white.opacity(0.1) : Color(hex: "2564AA"))
                        )
                    }
                    .disabled(code.isEmpty || isLoading)
                }
                .padding(24)
                .background(
                    RoundedRectangle(cornerRadius: 20)
                        .fill(Color(hex: "111111"))
                        .overlay(
                            RoundedRectangle(cornerRadius: 20)
                                .strokeBorder(Color.white.opacity(0.1), lineWidth: 1)
                        )
                )
                .padding(.horizontal, 28)

                Spacer()

                Text("Contact your system administrator if you have not received an access code.")
                    .font(.system(size: 12))
                    .foregroundColor(.white.opacity(0.35))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 32)
                    .padding(.bottom, 24)
            }
        }
    }

    private func attempt() {
        guard !code.isEmpty else { return }
        isLoading = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
            let ok = adminState.grantAccess(code: code)
            isLoading = false
            if !ok {
                showError = true
                shake = true
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { shake = false }
                DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) { showError = false }
            }
        }
    }
}

// MARK: - Helpers
extension View {
    func placeholder<Content: View>(when shouldShow: Bool, @ViewBuilder placeholder: () -> Content) -> some View {
        ZStack(alignment: .center) {
            placeholder().opacity(shouldShow ? 1 : 0)
            self
        }
    }
}
