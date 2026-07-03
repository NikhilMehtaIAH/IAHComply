import SwiftUI

struct MicrosoftSignInView: View {
    @EnvironmentObject private var appState: AppState
    @State private var isSigningIn = false

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            VStack(spacing: 0) {
                Spacer()

                VStack(spacing: 10) {
                    Image("iah-logo")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 74, height: 74)

                    Text("IAH Comply")
                        .font(.system(size: 30, weight: .bold))
                        .foregroundColor(.white)

                    Text("Sign in with your Microsoft account")
                        .font(.system(size: 14))
                        .foregroundColor(.white.opacity(0.55))
                }

                Spacer()

                VStack(spacing: 18) {
                    ZStack {
                        Circle()
                            .fill(Color(hex: "1C2B4A"))
                            .frame(width: 66, height: 66)
                        Image(systemName: "person.crop.circle.badge.checkmark")
                            .font(.system(size: 31, weight: .semibold))
                            .foregroundColor(Color(hex: "7BB4E8"))
                    }

                    VStack(spacing: 6) {
                        Text("Microsoft Sign In Required")
                            .font(.system(size: 21, weight: .bold))
                            .foregroundColor(.white)

                        Text(appState.microsoftAuthMessage ?? "Use your company Microsoft account to access SharePoint documents and offline PDF sync.")
                            .font(.system(size: 14))
                            .foregroundColor(.white.opacity(0.58))
                            .multilineTextAlignment(.center)
                            .lineSpacing(3)
                    }

                    Button(action: signIn) {
                        HStack(spacing: 9) {
                            if isSigningIn {
                                ProgressView()
                                    .tint(.white)
                            } else {
                                Image(systemName: "key.fill")
                            }
                            Text(isSigningIn ? "Signing In..." : "Sign In With Microsoft")
                                .font(.system(size: 16, weight: .semibold))
                        }
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 15)
                        .background(RoundedRectangle(cornerRadius: 12).fill(Color(hex: "2564AA")))
                    }
                    .disabled(isSigningIn)
                }
                .padding(24)
                .background(
                    RoundedRectangle(cornerRadius: 18)
                        .fill(Color(hex: "111111"))
                        .overlay(RoundedRectangle(cornerRadius: 18).strokeBorder(Color.white.opacity(0.1), lineWidth: 1))
                )
                .padding(.horizontal, 26)

                Spacer()

                Text("Documents are loaded from IAH Comply SharePoint after sign in.")
                    .font(.system(size: 12))
                    .foregroundColor(.white.opacity(0.35))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 32)
                    .padding(.bottom, 26)
            }
        }
    }

    private func signIn() {
        guard !isSigningIn else { return }
        isSigningIn = true
        Task {
            await appState.signInToMicrosoft()
            await MainActor.run {
                isSigningIn = false
            }
        }
    }
}
