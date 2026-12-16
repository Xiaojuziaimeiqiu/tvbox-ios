import SwiftUI

struct HomeView: View {

    @EnvironmentObject private var store: Store
    let onMenu: (() -> Void)?
    let onOpen: (VodItem) -> Void

    @State private var categories: [Category] = []
    @State private var selectedCategory: String = ""
    @State private var items: [VodItem] = []
    @State private var loading = false
    @State private var loadingMore = false
    @State private var error: String?
    @State private var page = 1

    private var site: Site? { store.currentSite }

    private let columns = [GridItem(.adaptive(minimum: 116, maximum: 150), spacing: 16, alignment: .top)]

    var body: some View {
        VStack(spacing: 0) {
            PageHeader(title: site?.name ?? "首页",
                       subtitle: site.map { "\($0.type == 0 ? "XML" : "JSON") · \($0.api)" } ?? "先在「接口设置」里导入接口",
                       onMenu: onMenu) {
                Button {
                    Task { await loadCategories() }
                } label: {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(.white)
                        .frame(width: 34, height: 34)
                        .background(Theme.card)
                        .cornerRadius(9)
                }
                .buttonStyle(.plain)
            }

            if site == nil {
                StatusView(text: "还没有可用接口\n先去「接口设置」粘贴一个 TVBox 接口地址")
            } else {
                if !categories.isEmpty {
                    categoryBar
                }
                content
            }
        }
        .background(Theme.bg)
        .task(id: site?.key) {
            await loadCategories()
        }
    }

    // MARK: 分类条

    private var categoryBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(categories) { category in
                    TagChip(text: category.name, selected: category.id == selectedCategory) {
                        guard category.id != selectedCategory else { return }
                        selectedCategory = category.id
                        Task { await loadItems(reset: true, categoryId: category.id) }
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 10)
        }
    }

    // MARK: 内容

    @ViewBuilder
    private var content: some View {
        if loading && items.isEmpty {
            LoadingView()
        } else if let error = error, items.isEmpty {
            StatusView(text: error) {
                Task { await loadItems(reset: true) }
            }
        } else if items.isEmpty {
            StatusView(text: "这个分类下暂时没有内容")
        } else {
            ScrollView {
                LazyVGrid(columns: columns, alignment: .leading, spacing: 18) {
                    ForEach(items) { item in
                        PosterCard(item: item, width: 118) { onOpen(item) }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 12)

                if loadingMore {
                    ProgressView()
                        .padding(.vertical, 16)
                } else {
                    Button {
                        Task {
                            page += 1
                            await loadItems(reset: false)
                        }
                    } label: {
                        Text("加载更多")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundColor(Theme.accent)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(Theme.card)
                            .cornerRadius(10)
                    }
                    .buttonStyle(.plain)
                    .padding(.horizontal, 20)
                    .padding(.bottom, 20)
                }
            }
        }
    }

    // MARK: 数据

    @MainActor
    private func loadCategories() async {
        guard let site = site else { return }
        loading = true
        error = nil
        do {
            let cats = try await CMSClient(site: site).categories()
            categories = cats
            let first = cats.first?.id ?? ""
            selectedCategory = first
            await loadItems(reset: true, categoryId: first)
        } catch {
            categories = []
            selectedCategory = ""
            await loadItems(reset: true, categoryId: "")
        }
    }

    @MainActor
    private func loadItems(reset: Bool, categoryId: String? = nil) async {
        guard let site = site else { return }
        let category = categoryId ?? selectedCategory
        if reset {
            page = 1
            loading = true
            items = []
            error = nil
        } else {
            loadingMore = true
        }

        do {
            let result = try await CMSClient(site: site).videos(categoryId: category, page: page)
            if reset {
                items = result
            } else {
                let existing = Set(items.map { $0.id })
                items += result.filter { !existing.contains($0.id) }
            }
        } catch {
            if reset {
                self.error = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
            }
        }

        loading = false
        loadingMore = false
    }
}
