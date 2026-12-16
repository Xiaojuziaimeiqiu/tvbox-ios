import SwiftUI
import UIKit

struct SettingsView: View {

    @EnvironmentObject private var store: Store
    let onMenu: (() -> Void)?

    @State private var address = ""
    @State private var importing = false
    @State private var message: String?
    @State private var messageIsError = false
    @State private var refreshing = false

    var body: some View {
        VStack(spacing: 0) {
            PageHeader(title: "接口设置",
                       subtitle: "支持 TVBox 单仓（sites）与多仓（urls）配置",
                       onMenu: onMenu)

            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    importCard
                    if !store.sources.isEmpty { sourceList }
                    tips
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 30)
            }
        }
        .background(Theme.bg)
    }

    // MARK: 导入

    private var importCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("导入接口")
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(.white)

            HStack(spacing: 10) {
                TextField("https://example.com/tvbox/config.json", text: $address)
                    .font(.system(size: 14))
                    .foregroundColor(.white)
                    .accentColor(Theme.accent)
                    .autocapitalization(.none)
                    .disableAutocorrection(true)
                    .keyboardType(.URL)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 11)
                    .background(Theme.bg)
                    .cornerRadius(9)

                Button {
                    if let text = UIPasteboard.general.string {
                        address = text.trimmingCharacters(in: .whitespacesAndNewlines)
                    }
                } label: {
                    Text("粘贴")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(.white)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 11)
                        .background(Theme.cardHover)
                        .cornerRadius(9)
                }
                .buttonStyle(.plain)
            }

            HStack(spacing: 10) {
                Button {
                    Task { await runImport() }
                } label: {
                    HStack(spacing: 6) {
                        if importing {
                            ProgressView()
                                .progressViewStyle(.circular)
                                .scaleEffect(0.7)
                        }
                        Text(importing ? "导入中…" : "导入")
                            .font(.system(size: 14, weight: .semibold))
                    }
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 11)
                    .background(Theme.accent)
                    .cornerRadius(9)
                }
                .buttonStyle(.plain)
                .disabled(importing)

                if !store.sources.isEmpty {
                    Button {
                        Task { await refreshAll() }
                    } label: {
                        HStack(spacing: 6) {
                            if refreshing {
                                ProgressView()
                                    .progressViewStyle(.circular)
                                    .scaleEffect(0.7)
                            }
                            Text("刷新全部")
                                .font(.system(size: 14, weight: .medium))
                        }
                        .foregroundColor(.white)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 11)
                        .background(Theme.cardHover)
                        .cornerRadius(9)
                    }
                    .buttonStyle(.plain)
                    .disabled(refreshing)
                }
            }

            if let message = message {
                Text(message)
                    .font(.system(size: 12))
                    .foregroundColor(messageIsError ? .red : Theme.accent)
                    .lineSpacing(3)
            }
        }
        .padding(16)
        .background(Theme.card)
        .cornerRadius(12)
    }

    // MARK: 已导入

    private var sourceList: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("已导入接口")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(.white)
                Spacer()
                Text("共 \(store.allSites.count) 个可用站点")
                    .font(.system(size: 11.5))
                    .foregroundColor(Theme.sub)
            }

            ForEach(store.sources) { source in
                VStack(alignment: .leading, spacing: 6) {
                    HStack(alignment: .top) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(source.name)
                                .font(.system(size: 13.5, weight: .medium))
                                .foregroundColor(.white)
                                .lineLimit(1)
                            Text("\(source.supportedSites.count) 个站点 · \(source.url)")
                                .font(.system(size: 11))
                                .foregroundColor(Theme.sub)
                                .lineLimit(1)
                        }
                        Spacer(minLength: 8)
                        Button {
                            store.removeSource(source)
                            message = "已删除「\(source.name)」"
                            messageIsError = false
                        } label: {
                            Image(systemName: "trash")
                                .font(.system(size: 13))
                                .foregroundColor(.red.opacity(0.9))
                                .frame(width: 30, height: 30)
                                .background(Theme.bg)
                                .cornerRadius(8)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(12)
                .background(Theme.card)
                .cornerRadius(10)
            }
        }
    }

    // MARK: 说明

    private var tips: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("说明")
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(.white)
            Text("· 支持 type 0（苹果CMS XML）和 type 1（苹果CMS JSON）两类站点；type 3 的 jar 爬虫源在 iOS 上跑不了，会被自动跳过。\n· 安卓端 FongMi 影视用的接口地址可以直接粘过来。\n· 播放走系统 AVPlayer，HLS（m3u8）和 mp4 直链可以播；mkv、rmvb 这类容器不支持。\n· 数据都存在本机，卸载 App 会一起清掉。")
                .font(.system(size: 12))
                .foregroundColor(Theme.sub)
                .lineSpacing(5)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.card.opacity(0.6))
        .cornerRadius(12)
    }

    // MARK: 动作

    @MainActor
    private func runImport() async {
        let text = address.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else {
            message = "先填一个接口地址"
            messageIsError = true
            return
        }
        importing = true
        message = nil
        do {
            let sources = try await ConfigLoader.load(address: text)
            store.addSources(sources)
            let count = sources.reduce(0) { $0 + $1.supportedSites.count }
            if count == 0 {
                message = "接口里没有可用的站点（可能全是 jar 爬虫源）"
                messageIsError = true
            } else {
                message = "导入成功，共 \(count) 个站点"
                messageIsError = false
                address = ""
            }
        } catch {
            message = "导入失败：\((error as? LocalizedError)?.errorDescription ?? error.localizedDescription)"
            messageIsError = true
        }
        importing = false
    }

    @MainActor
    private func refreshAll() async {
        refreshing = true
        await store.refreshAll()
        refreshing = false
        message = "已刷新 \(store.sources.count) 个接口"
        messageIsError = false
    }
}