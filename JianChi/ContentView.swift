import SwiftUI

struct ContentView: View {
    @State private var progress: Double = 0
    @State private var loadError: String? = nil
    @State private var showSplash = true
    @State private var reloadToken = 0

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            WebView(progress: $progress, loadError: $loadError, reloadToken: reloadToken)
                .ignoresSafeArea(.container, edges: .bottom)

            if progress > 0.01 && progress < 0.99 {
                VStack {
                    ProgressView(value: progress)
                        .progressViewStyle(.linear)
                        .tint(Color(red: 1.0, green: 0.72, blue: 0.1))
                    Spacer()
                }
            }

            if let loadError {
                VStack(spacing: 16) {
                    Text("没连上").font(.title2.bold()).foregroundColor(.white)
                    Text(loadError).font(.footnote).foregroundColor(.gray)
                        .multilineTextAlignment(.center).padding(.horizontal, 32)
                    Button("重新加载") {
                        self.loadError = nil
                        reloadToken += 1
                    }
                    .padding(.horizontal, 28).padding(.vertical, 12)
                    .background(Color(red: 1.0, green: 0.72, blue: 0.1))
                    .foregroundColor(.black).cornerRadius(24)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color.black.opacity(0.92))
            }

            if showSplash {
                ZStack {
                    Color.black.ignoresSafeArea()
                    Image("SplashEye")
                        .resizable().scaledToFit()
                        .padding(.horizontal, 24)
                }
                .transition(.opacity)
                .onTapGesture { dismissSplash() }
            }
        }
        .onAppear {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) { dismissSplash() }
        }
    }

    private func dismissSplash() {
        withAnimation(.easeOut(duration: 0.35)) { showSplash = false }
    }
}
