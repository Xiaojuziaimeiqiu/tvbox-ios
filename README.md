# 影视 iOS 版（TVBox 接口原生客户端）

安卓那套 FongMi 影视（`com.fongmi.android.tv`）是纯 Kotlin/Java + ExoPlayer 的 Android 工程，官方没有 iOS 分支，源码不能直接编出 IPA。所以这里是按 **TVBox 接口协议**重新写的原生 iOS 客户端：SwiftUI + AVPlayer，零第三方依赖，**iOS 15 起可用**（巨魔主力系统都能装），iPad 分栏布局。

产物是未签名 IPA，用巨魔（TrollStore）安装。

---

## 支持与不支持

能用的：

- 导入 TVBox 接口：单仓 `{"sites":[...]}`、多仓 `{"urls":[...]}` 都认，多仓会展开成多个源
- 站点类型 **type 1（苹果CMS JSON）** 和 **type 0（苹果CMS XML）**
- 分类浏览、分页加载、多站点并行搜索、详情页线路切换、选集
- AVPlayer 播放：HLS（m3u8）、mp4 直链；支持画中画、AirPlay、后台音频
- 收藏、观看记录、断点续播
- iPad 分栏（左侧导航 + 站点列表，右侧内容区），四方向横竖屏，分屏/台前调度自适应

暂不支持（技术上做不了或暂未实现）：

- **type 3 的 jar 爬虫源**：整个爬虫引擎跑在 JVM 上，iOS 没有 JVM，这类站点导入时会被自动过滤
- **需要网页嗅探的解析**（`parses` 那套）：部分站点给的是网页地址，要靠浏览器嗅探真实流地址，当前版本没做
- **mkv / rmvb / avi 等容器**：AVPlayer 不吃，只有 HLS 和 mp4 能播（要全格式得接 VLCKit，会把编译链搞复杂，暂时没接）
- 直播源（`lives`）：暂未实现

## 一、出包（不需要 Mac）

1. 建一个 **Public** 仓库（Public 的 macOS 编译时长免费不限量）。
2. 把本目录所有文件（含 `.github`）推上去：

   ```
   git init -b main
   git add -A
   git commit -m "init"
   git remote add origin https://github.com/<你的账号>/<仓库名>.git
   git push -u origin main
   ```

3. 仓库 **Actions** → `Build IPA` → **Run workflow**。
4. 3–5 分钟，进入运行记录底部下载 `TVBox-ipa.zip`，里面两个包：
   - `TVBox-adhoc.ipa` ← 优先装这个
   - `TVBox-unsigned.ipa` ← 上面装不上再试这个

## 二、装到 iPad

AirDrop 传到 iPad → 「文件」App 长按 → 共享 → **TrollStore**。或打开 TrollStore 右上角 `+` 选文件。

## 三、使用

1. 首次打开会直接停在「接口设置」。
2. 把你在安卓端用的接口地址粘进去 → 导入（安卓 App 里的接口地址可以直接搬）。
3. 左侧点站点 → 右侧选分类看片；搜索页会同时对多个站点并发搜。
4. 详情页右上角心形收藏，`继续观看` 会从上次的位置接着播。

## 四、工程结构

```
project.yml            XcodeGen 描述文件（CI 会据此生成 TVBox.xcodeproj）
Sources/
  App.swift            入口
  Models.swift         数据模型（站点、影片、剧集、线路、历史）
  Networking.swift     HTTP、JSON/XML 解析、极简 XML 树
  CMSClient.swift      苹果CMS JSON/XML 两套接口实现
  Store.swift          接口加载、本地持久化、收藏与历史
  UI/
    Theme.swift        配色与通用组件（海报卡、状态页、页头）
    RootView.swift     分栏骨架 + 侧栏
    HomeView.swift     站点分类与影片网格
    DetailView.swift   详情、线路、选集
    SearchView.swift   多站点并行搜索
    LibraryView.swift  收藏 / 观看记录
    SettingsView.swift 接口导入与管理
    PlayerScreen.swift AVPlayer 播放页
Resources/Assets.xcassets   App 图标
.github/workflows/build.yml CI：编译 + 打未签名/ad-hoc IPA
```

改图标换 `Resources/Assets.xcassets/AppIcon.appiconset/icon-1024.png`（1024×1024 PNG，不要透明底）；改包名版本看 `project.yml`。

## 五、编译报错怎么办

把 Actions 日志里 `Build (no code signing)` 那一步的报错贴出来，按文件行号修即可。工程没用任何第三方包，报错只会出在代码本身，改起来很快。