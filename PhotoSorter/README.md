# 照片整理（PhotoSorter）

一个 iPhone 原生 App（SwiftUI + PhotoKit），用来按类型筛选相册、快速检索、批量整理和删除照片。
所有操作都在手机本地完成，不联网、不上传。

## 功能

**按类型筛选**（顶部标签，带数量）
全部 · 照片 · 视频 · 截屏 · 实况 · 人像 · 自拍 · 全景 · 连拍 · 动图 · 慢动作 · 延时 · 收藏 · 疑似重复

**高级检索**（左上角筛选按钮）
- 拍摄日期范围（今天 / 近 7 天 / 近 30 天 / 近一年 / 今年 / 一年以前，或自选日期）
- 只看收藏
- 有无地理位置
- 横图 / 竖图 / 方图
- 视频最短时长（找出占空间的长视频）
- 最新 / 最早排序

**批量整理**（右上角「选择」，或长按任意照片）
- 全选 / 取消全选
- 批量收藏、取消收藏
- 加入已有相簿，或新建相簿
- 批量删除
- 在「疑似重复」里一键「选中多余重复项」（每组保留一张）

**快速整理模式**（右上角卡片图标）
一张一张地看：左滑或点 🗑 标记删除，右滑或点 ✓ 保留，♥ 收藏，可撤销。
看完后统一删除，只需确认一次。

**详情页**：查看大图 / 播放视频，查看文件名、类型、拍摄时间、尺寸、大小、位置，收藏或删除。

> 删除的照片会进入系统相册的「最近删除」，30 天内都能恢复。
> 每次删除，iOS 都会弹出系统确认框，这是苹果的安全机制，无法跳过。

## 安装到 iPhone

需要一台 Mac，安装 Xcode 15 或更新版本；iPhone 需要 iOS 16 或更新版本。免费的 Apple ID 就能装到自己手机上（每 7 天需要重新安装一次；付费开发者账号则为一年）。

### 方法 A：XcodeGen（推荐）

```bash
brew install xcodegen
cd PhotoSorter
xcodegen generate
open PhotoSorter.xcodeproj
```

### 方法 B：手动新建工程

1. Xcode → File → New → Project → iOS **App**，Interface 选 **SwiftUI**，名称填 `PhotoSorter`。
2. 删除自动生成的 `ContentView.swift` 和 `PhotoSorterApp.swift`。
3. 把本目录 `PhotoSorter/` 下的所有 `.swift` 文件拖进工程（勾选 “Copy items if needed”）。
4. 选中 Target → **Info** 标签，添加一行：
   `Privacy - Photo Library Usage Description`，值填 `需要访问照片以便整理`。
5. Target → General → Minimum Deployments 设为 iOS 16.0。

### 运行

1. 用数据线连接 iPhone，在 Xcode 顶部选择你的手机。
2. Target → **Signing & Capabilities** → Team 选你的 Apple ID（没有就点 Add Account 登录），
   如果提示 Bundle Identifier 冲突，把 `com.example.photosorter` 改成你自己的，比如 `com.你的名字.photosorter`。
3. 点 ▶ 运行。第一次运行时，在 iPhone 的「设置 › 通用 › VPN与设备管理」里信任你的开发者证书。
4. 打开 App 时选择 **“允许完整访问”**（如果只允许部分照片，就只能整理被选中的那些）。

## 代码结构

| 文件 | 作用 |
| --- | --- |
| `PhotoSorterApp.swift` | App 入口 |
| `Models.swift` | 分类、排序、筛选条件 |
| `PhotoQuery.swift` | 根据条件查询相册、疑似重复检测 |
| `PhotoLibrary.swift` | 权限、加载、删除、收藏、加入相簿，监听相册变化 |
| `RootView.swift` | 权限引导页 |
| `LibraryView.swift` | 主界面：分类标签、照片网格、批量操作栏 |
| `FilterSheet.swift` | 高级筛选面板 |
| `ThumbnailView.swift` | 网格缩略图 |
| `AssetDetailView.swift` | 详情页、大图/视频预览 |
| `QuickSortView.swift` | 快速整理（左右滑动） |

## 说明

- 「疑似重复」按“拍摄时间（精确到秒）+ 尺寸 + 类型”相同来判断，能找出保存了多次的同一张图，
  但不会识别“内容相似但不完全一样”的照片。
- 详情页里的文件大小使用了系统未公开的字段，个别情况下可能不显示；如果要上架 App Store，建议去掉这一项。
