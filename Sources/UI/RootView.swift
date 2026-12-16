import SwiftUI

enum Section: String, CaseIterable, Identifiable {
    case home, search, favorites, history, settings

    var id: String { rawValue }

    var title: String {
        switch self {
        case .home: return "首页"
        case .search: return "搜索"
        case .favorites: return "收藏"
        case .history: return "观看记录"
        case .settings: return "接口设置"
        }
    }

    var icon: String {
        switch self {
        case .home: return "house.fill"
        case .search: return "magnifyingglass"
        case .favorites: return "heart.fill"
        case .history: return "clock.fill"
        case .settings: return "gearshape.fill"
        }
    }
}

struct RootView: View {

    @EnvironmentObject private var store: Store
    @Environment(\.horizontalSizeClass) private var sizeClass

    @State private var section: Section = .home
    @State private var detail: VodItem?
    @State private var player: PlayRequest?
    @State private var showSidebar = false

    private var isRegular: Bool { sizeClass == .regular }

    var body: some View {
        ZStack(alignment: .leading) {
            Theme.bg.ignoresSafeArea()

            HStack(spacing: 0) {
                if isRegular {
                    sidebar
                        .frame(width: 300)
                    Rectangle()
                        .fill(Theme.line)
                        .frame(width: 1)
                }
                content
            }

            if !isRegular && showSidebar {
                Color.black.opacity(0.45)
                    .ignoresSafeArea()
                    .onTapGesture { withAnimation(.easeOut(duration: 0.2)) { showSidebar = false } }
                    .transition(.opacity)
                sidebar
                    .frame(width: 300)
                    .background(Theme.bg)
                    .transition(.move(edge: .leading))
            }
        }
        .fullScreenCover(item: $player) { request in
            PlayerScreen(request: request, item: detail)
        }
        .preferredColorScheme(.dark)
        .onAppear {
            if store.sources.isEmpty && section == .home {
                section = .settings
            }
        }
    }

    private var sidebar: some View {
        SidebarView(section: $section,
                    selectedSiteKey: store.selectedSiteKey,
                    sources: store.sources,
                    onSelect: { picked in
                        section = picked
                        detail = nil
                        withAnimation(.easeOut(duration: 0.2)) { showSidebar = false }
                    },
                    onPickSite: { site in
                        store.selectedSiteKey = site.key
                        section = .home
                        detail = nil
                        withAnimation(.easeOut(duration: 0.2)) { showSidebar = false }
                    })
    }

    private var menuAction: (() -> Void)? {
        isRegular ? nil : { withAnimation(.easeOut(duration: 0.2)) { showSidebar = true } }
    }

    @ViewBuilder
    private var content: some View {
        ZStack {
            VStack(spacing: 0) {
                switch section {
                case .home:
                    HomeView(onMenu: menuAction, onOpen: { item in
                        withAnimation(.easeOut(duration: 0.22)) { detail = item }
                    })
                case .search:
                    SearchView(onMenu: menuAction, onOpen: { item in
                        withAnimation(.easeOut(duration: 0.22)) { detail = item }
                    })
                case .favorites:
                    LibraryView(mode: .favorites, onMenu: menuAction, onOpen: { item in
                        withAnimation(.easeOut(duration: 0.22)) { detail = item }
                    })
                case .history:
                    LibraryView(mode: .history, onMenu: menuAction, onOpen: { item in
                        withAnimation(.easeOut(duration: 0.22)) { detail = item }
                    })
                case .settings:
                    SettingsView(onMenu: menuAction)
                }
            }

            if let item = detail {
                DetailView(item: item,
                           onBack: { withAnimation(.easeOut(duration: 0.2)) { detail = nil } },
                           onPlay: { request in player = request })
                    .background(Theme.bg)
                    .transition(.move(edge: .trailing))
                    .zIndex(2)
            }
        }
    }
}

// MARK: - 侧栏

struct SidebarView: View {

    @Binding var section: Section
    let selectedSiteKey: String?
    let sources: [Source]
    let onSelect: (Section) -> Void
    let onPickSite: (Site) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 10) {
                ZStack {
                    RoundedRectangle(cornerRadius: 9)
                        .fill(Theme.accent.opacity(0.18))
                    Image(systemName: "play.tv.fill")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(Theme.accent)
                }
                .frame(width: 30, height: 30)

                VStack(alignment: .leading, spacing: 1) {
                    Text("影视")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(.white)
                    Text("TVBox 接口客户端")
                        .font(.system(size: 10))
                        .foregroundColor(Theme.sub)
                }
                Spacer()
            }
            .padding(.horizontal, 18)
            .padding(.top, 20)
            .padding(.bottom, 16)

            ForEach(Section.allCases) { item in
                Button {
                    onSelect(item)
                } label: {
                    HStack(spacing: 11) {
                        Image(systemName: item.icon)
                            .font(.system(size: 13))
                            .frame(width: 18)
                        Text(item.title)
                            .font(.system(size: 13.5, weight: section == item ? .semibold : .regular))
                        Spacer()
                    }
                    .foregroundColor(section == item ? .white : Theme.sub)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 9)
                    .background(section == item ? Theme.cardHover : Color.clear)
                    .cornerRadius(8)
                }
                .buttonStyle(.plain)
                .padding(.horizontal, 10)
            }

            Divider()
                .background(Theme.line)
                .padding(.horizontal, 18)
                .padding(.vertical, 12)

            Text("接口站点")
                .font(.system(size: 11, weight: .semibold))
                .foregroundColor(Theme.sub)
                .padding(.horizontal, 20)
                .padding(.bottom, 6)

            if sources.isEmpty {
                Text("还没有加载接口\n到「接口设置」里导入")
                    .font(.system(size: 12))
                    .foregroundColor(Theme.sub)
                    .lineSpacing(3)
                    .padding(.horizontal, 20)
                    .padding(.top, 4)
                Spacer()
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 2) {
                        ForEach(sources) { source in
                            Text(source.name)
                                .font(.system(size: 10.5, weight: .semibold))
                                .foregroundColor(Theme.sub.opacity(0.8))
                                .padding(.horizontal, 20)
                                .padding(.top, 8)
                                .padding(.bottom, 2)

                            ForEach(source.supportedSites) { site in
                                Button {
                                    onPickSite(site)
                                } label: {
                                    HStack(spacing: 8) {
                                        Circle()
                                            .fill(selectedSiteKey == site.key ? Theme.accent : Color.white.opacity(0.18))
                                            .frame(width: 5, height: 5)
                                        Text(site.name)
                                            .font(.system(size: 13, weight: selectedSiteKey == site.key ? .semibold : .regular))
                                            .foregroundColor(selectedSiteKey == site.key ? .white : Theme.sub)
                                            .lineLimit(1)
                                        Spacer()
                                    }
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 7)
                                    .background(selectedSiteKey == site.key ? Theme.card : Color.clear)
                                    .cornerRadius(7)
                                }
                                .buttonStyle(.plain)
                                .padding(.horizontal, 10)
                            }
                        }
                    }
                    .padding(.bottom, 12)
                }
            }
        }
        .frame(maxHeight: .infinity, alignment: .top)
        .background(Theme.bg)
    }
}