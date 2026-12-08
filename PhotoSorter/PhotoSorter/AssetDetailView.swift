import SwiftUI
import Photos
import AVKit

/// 单张照片 / 视频详情
struct AssetDetailView: View {
    let asset: PHAsset

    @EnvironmentObject private var library: PhotoLibrary
    @Environment(\.dismiss) private var dismiss

    @State private var isFavorite = false
    @State private var showInfo = false
    @State private var fileName = ""
    @State private var fileSize: Int64?

    var body: some View {
        AssetPreview(asset: asset, playVideo: true)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color.black)
            .navigationTitle(dateString(asset.creationDate))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItemGroup(placement: .bottomBar) {
                    Button {
                        Task {
                            if await library.setFavorite([asset], !isFavorite) { isFavorite.toggle() }
                        }
                    } label: {
                        Image(systemName: isFavorite ? "heart.fill" : "heart")
                    }
                    Spacer()
                    Button {
                        showInfo = true
                    } label: {
                        Image(systemName: "info.circle")
                    }
                    Spacer()
                    Button(role: .destructive) {
                        Task {
                            if await library.delete([asset]) { dismiss() }
                        }
                    } label: {
                        Image(systemName: "trash")
                    }
                    .tint(.red)
                }
            }
            .onAppear {
                isFavorite = asset.isFavorite
                loadResourceInfo()
            }
            .sheet(isPresented: $showInfo) { infoSheet }
    }

    private var infoSheet: some View {
        NavigationStack {
            List {
                row("文件名", fileName.isEmpty ? "—" : fileName)
                row("类型", typeDescription(asset))
                row("拍摄时间", dateString(asset.creationDate, long: true))
                row("尺寸", "\(asset.pixelWidth) × \(asset.pixelHeight)")
                if let fileSize {
                    row("大小", ByteCountFormatter.string(fromByteCount: fileSize, countStyle: .file))
                }
                if asset.mediaType == .video {
                    row("时长", formatDuration(asset.duration))
                }
                if let loc = asset.location {
                    row("位置", String(format: "%.5f, %.5f", loc.coordinate.latitude, loc.coordinate.longitude))
                } else {
                    row("位置", "无")
                }
                row("收藏", isFavorite ? "是" : "否")
            }
            .navigationTitle("信息")
            .navigationBarTitleDisplayMode(.inline)
        }
        .presentationDetents([.medium])
    }

    private func row(_ k: String, _ v: String) -> some View {
        HStack {
            Text(k).foregroundStyle(.secondary)
            Spacer()
            Text(v).multilineTextAlignment(.trailing)
        }
    }

    private func loadResourceInfo() {
        let resources = PHAssetResource.assetResources(for: asset)
        guard let main = resources.first else { return }
        fileName = main.originalFilename
        // fileSize 不是公开 API，取不到时不显示
        if let n = main.value(forKey: "fileSize") as? Int64 {
            fileSize = n
        } else if let n = main.value(forKey: "fileSize") as? NSNumber {
            fileSize = n.int64Value
        }
    }
}

/// 大图 / 视频预览（详情页和快速整理共用）
struct AssetPreview: View {
    let asset: PHAsset
    var playVideo = false

    @State private var image: UIImage?
    @State private var player: AVPlayer?

    var body: some View {
        ZStack {
            if let player {
                VideoPlayer(player: player)
            } else if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
            } else {
                ProgressView().tint(.white)
            }
        }
        .task(id: asset.localIdentifier) { await load() }
        .onDisappear { player?.pause() }
    }

    private func load() async {
        image = nil
        player = nil
        let opts = PHImageRequestOptions()
        opts.deliveryMode = .opportunistic
        opts.isNetworkAccessAllowed = true
        let id = asset.localIdentifier
        PHImageManager.default().requestImage(
            for: asset,
            targetSize: CGSize(width: 1600, height: 1600),
            contentMode: .aspectFit,
            options: opts
        ) { img, _ in
            if let img, id == asset.localIdentifier { self.image = img }
        }

        if playVideo && asset.mediaType == .video {
            let vOpts = PHVideoRequestOptions()
            vOpts.isNetworkAccessAllowed = true
            vOpts.deliveryMode = .automatic
            PHImageManager.default().requestPlayerItem(forVideo: asset, options: vOpts) { item, _ in
                guard let item else { return }
                DispatchQueue.main.async { self.player = AVPlayer(playerItem: item) }
            }
        }
    }
}

// MARK: - 文本工具

func dateString(_ date: Date?, long: Bool = false) -> String {
    guard let date else { return "未知日期" }
    let f = DateFormatter()
    f.locale = Locale(identifier: "zh_CN")
    f.dateFormat = long ? "yyyy年M月d日 HH:mm:ss" : "yyyy年M月d日"
    return f.string(from: date)
}

func typeDescription(_ a: PHAsset) -> String {
    var tags: [String] = []
    let s = a.mediaSubtypes
    if a.mediaType == .video {
        tags.append("视频")
        if s.contains(.videoHighFrameRate) { tags.append("慢动作") }
        if s.contains(.videoTimelapse) { tags.append("延时摄影") }
    } else {
        tags.append("照片")
        if s.contains(.photoScreenshot) { tags.append("截屏") }
        if s.contains(.photoLive) { tags.append("实况") }
        if s.contains(.photoDepthEffect) { tags.append("人像") }
        if s.contains(.photoPanorama) { tags.append("全景") }
        if s.contains(.photoHDR) { tags.append("HDR") }
    }
    if a.representsBurst { tags.append("连拍") }
    return tags.joined(separator: " · ")
}
