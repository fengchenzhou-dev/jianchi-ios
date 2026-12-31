import SwiftUI
import AVFoundation

@main
struct JianChiApp: App {
    init() {
        // 音乐播放不被静音键误杀
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .default)
        try? AVAudioSession.sharedInstance().setActive(true)
    }
    var body: some Scene {
        WindowGroup {
            ContentView()
                .preferredColorScheme(.dark)
        }
    }
}
