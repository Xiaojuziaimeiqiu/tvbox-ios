import SwiftUI

struct DetailView: View {

    @EnvironmentObject private var store: Store
    let item: VodItem
    let onBack: () -> Void
    let onPlay: (PlayRequest) -> Void

    @State private var detail: VodDetail?
    @State private var loading = true
    @State private var error: String?
    @State private var lineIndex = 0

    private let episodeColumns = [GridItem(.adaptive(minimum: 68, maximum: 96), spacing: 8, alignment: .leading)]

    var body: some View {
        VStack(spacing: 0) {
            header
            if loading {
                LoadingView()
            } else if let error = error, detail == nil {
                StatusView(text: error) {
                    Task { await load() }
                }
            } else {
                scrollBody
            }
        }
        .background(Theme.bg)
        .task { await load() }
    }

    // MARK: 顶栏

    private var header: some View {
        HStack(spacing: 10) {
            Button(action: onBack) {
                HStack(spacing: 5) {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 14, weight: .semibold))
                    Text("返回")
                        .font(.system(size: 14, weight: .medium))
                }
                .foregroundColor(.white)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(Theme.card)
                .cornerRadius(9)
            }
            .buttonStyle(.plain)

            Text(item.name)
                .font(.system(size: 16, weight: .semibold))
                .foregroundColor(.white)
                .lineLimit(1)

            Spacer()

            Button {
                store.toggleFavorite(item)
            } label: {
                Image(systemName: store.isFavorite(item) ? "heart.fill" : "heart")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(store.isFavorite(item) ? .pink : .white)
                    .frame(width: 34, height: 34)
                    .background(Theme.card)
                    .cornerRadius(9)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
    }

    // MARK: 主体

    private var scrollBody: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                infoBlock
                if let detail = detail, !detail.content.isEmpty {
                    Text(detail.content)
                        .font(.system(size: 13))
                        .foregroundColor(Theme.sub)
                        .lineSpacing(4)
                        .padding(.horizontal, 20)
                }
                if let detail = detail, !detail.lines.isEmpty {
                    lineBar(detail.lines)
                    episodeGrid(detail.lines)
                } else if detail != nil {
                    Text("这个站点没有给出播放地址，换一个站点试试")
                        .font(.system(size: 13))
                        .foregroundColor(Theme.sub)
                        .padding(.horizontal, 20)
                }
            }
            .padding(.bottom, 30)
        }
    }

    private var infoBlock: some View {
        HStack(alignment: .top, spacing: 16) {
            poster

            VStack(alignment: .leading, spacing: 8) {
                Text(item.name)
                    .font(.system(size: 22, weight: .bold))
                    .foregroundColor(.white)
                    .fixedSize(horizontal: false, vertical: true)

                if !item.remarks.isEmpty {
                    Text(item.remarks)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(Theme.accent)
                }

                HStack(spacing: 10) {
                    if !item.year.isEmpty { metaText(item.year) }
                    if !item.area.isEmpty { metaText(item.area) }
                    if let detail = detail, !detail.director.isEmpty {
                        metaText("导演 " + detail.director)
                    }
                }

                if let detail = detail, !detail.actors.isEmpty {
                    Text(detail.actors)
                        .font(.system(size: 12))
                        .foregroundColor(Theme.sub)
                        .lineLimit(2)
                }

                if let entry = store.historyEntry(for: item) {
                    Button {
                        resume(entry)
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "play.fill")
                                .font(.system(size: 11))
                            Text("继续观看 \(entry.episodeName)")
                                .font(.system(size: 12.5, weight: .medium))
                        }
                        .foregroundColor(.white)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(Theme.accent.opacity(0.85))
                        .cornerRadius(8)
                    }
                    .buttonStyle(.plain)
                    .padding(.top, 4)
                }

                Spacer(minLength: 0)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 20)
        .padding(.top, 4)
    }

    private func metaText(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 12))
            .foregroundColor(Theme.sub)
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .background(Theme.card)
            .cornerRadius(5)
    }

    private var poster: some View {
        Group {
            if let url = URL(string: item.pic), !item.pic.isEmpty {
                AsyncImage(url: url) { phase in
                    if case .success(let image) = phase {
                        image.resizable().aspectRatio(contentMode: .fill)
                    } else {
                        posterPlaceholder
                    }
                }
            } else {
                posterPlaceholder
            }
        }
        .frame(width: 150, height: 213)
        .clipped()
        .cornerRadius(12)
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.white.opacity(0.06), lineWidth: 1))
    }

    private var posterPlaceholder: some View {
        ZStack {
            Theme.card
            Text(item.name.prefix(2))
                .font(.system(size: 26, weight: .semibold))
                .foregroundColor(Theme.sub)
        }
    }

    // MARK: 线路

    private func lineBar(_ lines: [PlayLine]) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                Text("线路")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(Theme.sub)
                    .padding(.trailing, 2)

                ForEach(Array(lines.enumerated()), id: \.offset) { index, line in
                    TagChip(text: "\(line.name) · \(line.episodes.count)集", selected: index == lineIndex) {
                        lineIndex = index
                    }
                }
            }
            .padding(.horizontal, 20)
        }
    }

    private func episodeGrid(_ lines: [PlayLine]) -> some View {
        let line = lines[min(lineIndex, lines.count - 1)]
        return VStack(alignment: .leading, spacing: 10) {
            LazyVGrid(columns: episodeColumns, alignment: .leading, spacing: 8) {
                ForEach(Array(line.episodes.enumerated()), id: \.offset) { index, episode in
                    Button {
                        play(episode, index: index)
                    } label: {
                        Text(episode.name)
                            .font(.system(size: 12.5))
                            .foregroundColor(.white.opacity(0.9))
                            .lineLimit(1)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 8)
                            .background(Theme.card)
                            .cornerRadius(7)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 20)
        }
    }

    // MARK: 动作

    private func play(_ episode: Episode, index: Int) {
        let request = PlayRequest(title: item.name,
                                  episodeName: episode.name,
                                  url: episode.url,
                                  lineIndex: lineIndex,
                                  episodeIndex: index)
        onPlay(request)
    }

    private func resume(_ entry: HistoryEntry) {
        guard let detail = detail, entry.lineIndex < detail.lines.count else { return }
        let line = detail.lines[entry.lineIndex]
        guard entry.episodeIndex < line.episodes.count else { return }
        let episode = line.episodes[entry.episodeIndex]
        lineIndex = entry.lineIndex
        play(episode, index: entry.episodeIndex)
    }

    @MainActor
    private func load() async {
        guard let site = store.siteObject(item.siteKey) ?? store.currentSite else {
            error = "找不到这个影片对应的站点"
            loading = false
            return
        }
        loading = true
        error = nil
        do {
            let result = try await CMSClient(site: site).detail(id: item.id)
            detail = result
            if let entry = store.historyEntry(for: item), entry.lineIndex < result.lines.count {
                lineIndex = entry.lineIndex
            }
        } catch {
            self.error = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
        }
        loading = false
    }
}
