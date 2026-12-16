import SwiftUI

struct SearchGroup: Identifiable {
    let site: Site
    let items: [VodItem]
    var id: String { site.key }
}

struct SearchView: View {

    @EnvironmentObject private var store: Store
    let onMenu: (() -> Void)?
    let onOpen: (VodItem) -> Void

    @State private var query = ""
    @State private var groups: [SearchGroup] = []
    @State private var searching = false
    @State private var searched = false
    @State private var error: String?

    private let columns = [GridItem(.adaptive(minimum: 116, maximum: 150), spacing: 16, alignment: .top)]

    var body: some View {
        VStack(spacing: 0) {
            PageHeader(title: "搜索",
                       subtitle: "同时搜索 \(store.searchableSites.count) 个站点",
                       onMenu: onMenu)

            searchBar

            if searching {
                LoadingView(text: "正在并行搜索…")
            } else if let error = error {
                StatusView(text: error)
            } else if groups.isEmpty {
                StatusView(text: searched ? "没有找到相关内容\n换个关键词再试，或者检查接口站点是否可用" : "输入片名开始搜索")
            } else {
                results
            }
        }
        .background(Theme.bg)
    }

    private var searchBar: some View {
        HStack(spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 14))
                    .foregroundColor(Theme.sub)
                TextField("搜电影、剧集、动漫…", text: $query)
                    .font(.system(size: 15))
                    .foregroundColor(.white)
                    .accentColor(Theme.accent)
                    .autocapitalization(.none)
                    .disableAutocorrection(true)
                    .onSubmit { startSearch() }
                if !query.isEmpty {
                    Button {
                        query = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundColor(Theme.sub)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(Theme.card)
            .cornerRadius(10)

            Button(action: startSearch) {
                Text("搜索")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 10)
                    .background(Theme.accent)
                    .cornerRadius(10)
            }
            .buttonStyle(.plain)
            .disabled(searching)
            .opacity(searching ? 0.5 : 1)
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 12)
    }

    private var results: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                ForEach(groups) { group in
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(spacing: 8) {
                            Text(group.site.name)
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundColor(.white)
                            Text("\(group.items.count)")
                                .font(.system(size: 11))
                                .foregroundColor(Theme.sub)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Theme.card)
                                .cornerRadius(4)
                        }
                        .padding(.horizontal, 20)

                        LazyVGrid(columns: columns, alignment: .leading, spacing: 18) {
                            ForEach(group.items) { item in
                                PosterCard(item: item, width: 118) { onOpen(item) }
                            }
                        }
                        .padding(.horizontal, 20)
                    }
                }
            }
            .padding(.top, 4)
            .padding(.bottom, 30)
        }
    }

    private func startSearch() {
        let keyword = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !keyword.isEmpty else { return }
        Task { await run(keyword) }
    }

    @MainActor
    private func run(_ keyword: String) async {
        let sites = Array(store.searchableSites.prefix(40))
        guard !sites.isEmpty else {
            error = "当前接口里没有可搜索的站点"
            return
        }

        searching = true
        searched = true
        error = nil
        groups = []

        var collected: [SearchGroup] = []
        await withTaskGroup(of: SearchGroup?.self) { group in
            for site in sites {
                group.addTask {
                    guard let items = try? await CMSClient(site: site).search(keyword), !items.isEmpty else {
                        return nil
                    }
                    return SearchGroup(site: site, items: items)
                }
            }
            for await result in group {
                if let result = result { collected.append(result) }
            }
        }

        collected.sort { $0.items.count > $1.items.count }
        groups = collected
        searching = false
    }
}
