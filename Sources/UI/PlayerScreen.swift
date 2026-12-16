import SwiftUI
import AVKit

// MARK: - 播放器持有者

final class PlayerHolder: ObservableObject {

    let player = AVPlayer()
    private var timeObserver: Any?
    private var endObserver: NSObjectProtocol?
    private(set) var currentTime: Double = 0

    var onEnded: (() -> Void)?

    func load(url: URL, startAt: Double = 0) {
        player.replaceCurrentItem(with: AVPlayerItem(url: url))
        if startAt > 3 {
            player.seek(to: CMTime(seconds: startAt, preferredTimescale: 600))
        }
        player.play()
        addObservers()
    }

    private func addObservers() {
        removeObservers()
        timeObserver = player.addPeriodicTimeObserver(
            forInterval: CMTime(seconds: 5, preferredTimescale: 1),
            queue: .main
        ) { [weak self] time in
            self?.currentTime = time.seconds
        }

        endObserver = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemDidPlayToEndTime,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.onEnded?()
        }
    }

    private func removeObservers() {
        if let timeObserver = timeObserver {
            player.removeTimeObserver(timeObserver)
            self.timeObserver = nil
        }
        if let endObserver = endObserver {
            NotificationCenter.default.removeObserver(endObserver)
            self.endObserver = nil
        }
    }

    deinit {
        removeObservers()
    }
}

// MARK: - AVPlayerViewController 包装

struct PlayerRepresentable: UIViewControllerRepresentable {

    let player: AVPlayer

    func makeUIViewController(context: Context) -> AVPlayerViewController {
        let controller = AVPlayerViewController()
        controller.player = player
        controller.showsPlaybackControls = true
        controller.allowsPictureInPicturePlayback = true
        controller.videoGravity = .resizeAspect
        return controller
    }

    func updateUIViewController(_ controller: AVPlayerViewController, context: Context) {
        if controller.player !== player {
            controller.player = player
        }
    }
}

// MARK: - 播放页

struct PlayerScreen: View {

    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss

    let request: PlayRequest
    let item: VodItem?

    @StateObject private var holder = PlayerHolder()

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            PlayerRepresentable(player: holder.player)
                .ignoresSafeArea()

            VStack {
                HStack(spacing: 10) {
                    Button {
                        save()
                        dismiss()
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: "chevron.left")
                                .font(.system(size: 13, weight: .semibold))
                            Text("返回")
                                .font(.system(size: 13, weight: .medium))
                        }
                        .foregroundColor(.white)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(Color.black.opacity(0.45))
                        .cornerRadius(9)
                    }
                    .buttonStyle(.plain)

                    VStack(alignment: .leading, spacing: 1) {
                        Text(request.title)
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(.white)
                            .lineLimit(1)
                        Text(request.episodeName)
                            .font(.system(size: 11))
                            .foregroundColor(.white.opacity(0.65))
                            .lineLimit(1)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(Color.black.opacity(0.45))
                    .cornerRadius(9)

                    Spacer()
                }
                .padding(.horizontal, 16)
                .padding(.top, 10)

                Spacer()
            }
        }
        .statusBar(hidden: true)
        .onAppear {
            configureAudioSession()
            guard let url = URL(string: request.url) else { return }
            var start: Double = 0
            if let item = item, let entry = store.historyEntry(for: item), entry.episodeIndex == request.episodeIndex {
                start = entry.position
            }
            holder.load(url: url, startAt: start)
        }
        .onDisappear {
            save()
        }
    }

    private func configureAudioSession() {
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .moviePlayback, options: [])
            try session.setActive(true)
        } catch {
            // 播放不受影响，只是后台音频可能失效
        }
    }

    private func save() {
        guard let item = item, !item.id.isEmpty else { return }
        store.record(item,
                     lineIndex: request.lineIndex,
                     episodeIndex: request.episodeIndex,
                     episodeName: request.episodeName,
                     position: holder.currentTime)
    }
}
