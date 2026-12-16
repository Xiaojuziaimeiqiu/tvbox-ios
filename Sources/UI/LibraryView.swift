import SwiftUI

enum LibraryMode {
    case favorites
    case history

    var title: String {
        switch self {
        case .favorites: return "收藏"
        case .history: return "观看记录"
        }
    }
}

struct LibraryView: View {

    @EnvironmentObject private var store: Store
    let mode: LibraryMode
    let onMenu: (() -> Void)?
    let onOpen: (VodItem) -> Void

    private let columns = [GridItem(.adaptive(minimum: 116, maximum: 150), spacing: 16, alignment: .top)]

    var body: some View {
        VStack(spacing: 0) {
            PageHeader(title: mode.title,
                       subtitle: subtitle,
                       onMenu: onMenu) {
                if mode == .history && !store.history.isEmpty {
                    Button {
                        store.clearHistory()
                    } label: {
                        Text("清空")
                            .font(.system(size: 12.5, weight: .medium))
                            .foregroundColor(.white)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(Theme.card)
                            .cornerRadius(9)
                    }
                    .buttonStyle(.plain)
                }
            }

            if mode == .favorites {
                favoritesBody
            } else {
                historyBody
            }
        }
        .background(Theme.bg)
    }

    private var subtitle: String {
        switch mode {
        case .favorites: return store.favorites.isEmpty ? "还没有收藏" : "共 \(store.favorites.count) 部"
        case .history: return store.history.isEmpty ? "还没有播放记录" : "共 \(store.history.count) 条"
        }
    }

    // MARK: 收藏

    @ViewBuilder
    private var favoritesBody: some View {
        if store.favorites.isEmpty {
            StatusView(text: "在详情页点右上角的心形收藏")
        } else {
            ScrollView {
                LazyVGrid(columns: columns, alignment: .leading, spacing: 18) {
                    ForEach(store.favorites) { item in
                        PosterCard(item: item, width: 118) { onOpen(item) }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 30)
            }
        }
    }

    // MARK: 记录

    @ViewBuilder
    private var historyBody: some View {
        if store.history.isEmpty {
            StatusView(text: "播放过的影片会出现在这里")
        } else {
            ScrollView {
                VStack(spacing: 10) {
                    ForEach(store.history) { entry in
                        historyRow(entry)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 30)
            }
        }
    }

    private func historyRow(_ entry: HistoryEntry) -> some View {
        Button {
            onOpen(entry.item)
        } label: {
            HStack(spacing: 12) {
                poster(entry.item)

                VStack(alignment: .leading, spacing: 5) {
                    Text(entry.item.name)
                        .font(.system(size: 14, weight: .medium))
                        .foregroundColor(.white)
                        .lineLimit(1)
                    Text(entry.episodeName + (entry.position > 5 ? " · 看到 \(timeText(entry.position))" : ""))
                        .font(.system(size: 11.5))
                        .foregroundColor(Theme.sub)
                        .lineLimit(1)
                    Text(dateText(entry.date))
                        .font(.system(size: 10.5))
                        .foregroundColor(Theme.sub.opacity(0.7))
                }

                Spacer(minLength: 0)

                Button {
                    store.removeHistory(entry)
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(Theme.sub)
                        .frame(width: 26, height: 26)
                        .background(Theme.bg)
                        .cornerRadius(7)
                }
                .buttonStyle(.plain)
            }
            .padding(10)
            .background(Theme.card)
            .cornerRadius(10)
        }
        .buttonStyle(.plain)
    }

    private func poster(_ item: VodItem) -> some View {
        Group {
            if let url = URL(string: item.pic), !item.pic.isEmpty {
                AsyncImage(url: url) { phase in
                    if case .success(let image) = phase {
                        image.resizable().aspectRatio(contentMode: .fill)
                    } else {
                        Color.black.opacity(0.3)
                    }
                }
            } else {
                Color.black.opacity(0.3)
            }
        }
        .frame(width: 46, height: 65)
        .clipped()
        .cornerRadius(6)
    }

    private func timeText(_ seconds: Double) -> String {
        let total = Int(seconds)
        let hour = total / 3600
        let minute = (total % 3600) / 60
        let second = total % 60
        if hour > 0 {
            return String(format: "%d:%02d:%02d", hour, minute, second)
        }
        return String(format: "%02d:%02d", minute, second)
    }

    private func dateText(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "MM-dd HH:mm"
        return formatter.string(from: date)
    }
}
