import SwiftUI

enum Theme {
    static let bg = Color(red: 0.055, green: 0.062, blue: 0.078)
    static let card = Color(red: 0.11, green: 0.12, blue: 0.145)
    static let cardHover = Color(red: 0.15, green: 0.16, blue: 0.19)
    static let sub = Color.white.opacity(0.55)
    static let line = Color.white.opacity(0.08)
    static let accent = Color(red: 0.30, green: 0.65, blue: 1.0)
}

// MARK: - 海报卡片

struct PosterCard: View {
    let item: VodItem
    var width: CGFloat = 128
    var onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            VStack(alignment: .leading, spacing: 6) {
                ZStack(alignment: .bottomTrailing) {
                    posterImage
                        .frame(width: width, height: width * 1.42)
                        .clipped()
                        .cornerRadius(10)
                        .overlay(
                            RoundedRectangle(cornerRadius: 10)
                                .stroke(Color.white.opacity(0.06), lineWidth: 1)
                        )

                    if !item.remarks.isEmpty {
                        Text(item.remarks)
                            .font(.system(size: 10, weight: .medium))
                            .foregroundColor(.white)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 3)
                            .background(Color.black.opacity(0.65))
                            .cornerRadius(5)
                            .padding(6)
                    }
                }

                Text(item.name)
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundColor(.white.opacity(0.92))
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                    .frame(width: width, alignment: .leading)
            }
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private var posterImage: some View {
        if let url = URL(string: item.pic), !item.pic.isEmpty {
            AsyncImage(url: url) { phase in
                switch phase {
                case .success(let image):
                    image.resizable().aspectRatio(contentMode: .fill)
                default:
                    placeholder
                }
            }
        } else {
            placeholder
        }
    }

    private var placeholder: some View {
        ZStack {
            Theme.card
            Text(item.name.prefix(2))
                .font(.system(size: 20, weight: .semibold))
                .foregroundColor(Theme.sub)
        }
    }
}

// MARK: - 小标签

struct TagChip: View {
    let text: String
    var selected: Bool = false
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(text)
                .font(.system(size: 13, weight: selected ? .semibold : .regular))
                .foregroundColor(selected ? .white : Theme.sub)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(selected ? Theme.accent.opacity(0.85) : Theme.card)
                .cornerRadius(8)
        }
        .buttonStyle(.plain)
    }
}

// MARK: - 状态视图

struct StatusView: View {
    let text: String
    var retry: (() -> Void)?

    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: "antenna.radiowaves.left.and.right.slash")
                .font(.system(size: 28))
                .foregroundColor(Theme.sub)
            Text(text)
                .font(.system(size: 14))
                .foregroundColor(Theme.sub)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 40)
            if let retry = retry {
                Button("重试", action: retry)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundColor(Theme.accent)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

struct LoadingView: View {
    var text: String = "加载中…"

    var body: some View {
        VStack(spacing: 12) {
            ProgressView()
                .progressViewStyle(.circular)
            Text(text)
                .font(.system(size: 13))
                .foregroundColor(Theme.sub)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

// MARK: - 页面顶栏

struct PageHeader: View {
    let title: String
    var subtitle: String?
    var onMenu: (() -> Void)?
    var trailing: AnyView?

    init(title: String, subtitle: String? = nil, onMenu: (() -> Void)? = nil) {
        self.title = title
        self.subtitle = subtitle
        self.onMenu = onMenu
        self.trailing = nil
    }

    init<T: View>(title: String, subtitle: String? = nil, onMenu: (() -> Void)? = nil, @ViewBuilder trailing: () -> T) {
        self.title = title
        self.subtitle = subtitle
        self.onMenu = onMenu
        self.trailing = AnyView(trailing())
    }

    var body: some View {
        HStack(spacing: 12) {
            if let onMenu = onMenu {
                Button(action: onMenu) {
                    Image(systemName: "line.3.horizontal")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundColor(.white)
                        .frame(width: 34, height: 34)
                        .background(Theme.card)
                        .cornerRadius(9)
                }
                .buttonStyle(.plain)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 22, weight: .bold))
                    .foregroundColor(.white)
                    .lineLimit(1)
                if let subtitle = subtitle, !subtitle.isEmpty {
                    Text(subtitle)
                        .font(.system(size: 12))
                        .foregroundColor(Theme.sub)
                        .lineLimit(1)
                }
            }

            Spacer(minLength: 8)
            if let trailing = trailing { trailing }
        }
        .padding(.horizontal, 20)
        .padding(.top, 14)
        .padding(.bottom, 10)
    }
}