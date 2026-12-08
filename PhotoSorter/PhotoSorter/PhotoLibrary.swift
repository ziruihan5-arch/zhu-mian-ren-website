import SwiftUI
import Photos

/// 相册数据与操作（读取、删除、收藏、加入相簿）
@MainActor
final class PhotoLibrary: NSObject, ObservableObject, PHPhotoLibraryChangeObserver {

    @Published private(set) var status: PHAuthorizationStatus = PHPhotoLibrary.authorizationStatus(for: .readWrite)
    @Published private(set) var assets: [PHAsset] = []
    @Published private(set) var isLoading = false
    @Published private(set) var counts: [PhotoCategory: Int] = [:]
    @Published private(set) var albums: [PHAssetCollection] = []
    @Published var errorMessage: String?

    @Published var options = FilterOptions() {
        didSet { if options != oldValue { reload() } }
    }

    let imageManager = PHCachingImageManager()
    private var loadTask: Task<Void, Never>?
    private var countTask: Task<Void, Never>?

    var isAuthorized: Bool { status == .authorized || status == .limited }

    override init() {
        super.init()
        PHPhotoLibrary.shared().register(self)
        if isAuthorized { refreshAll() }
    }

    deinit {
        PHPhotoLibrary.shared().unregisterChangeObserver(self)
    }

    // MARK: - 权限

    func requestAccess() async {
        status = await PHPhotoLibrary.requestAuthorization(for: .readWrite)
        if isAuthorized { refreshAll() }
    }

    // MARK: - 加载

    func refreshAll() {
        reload()
        reloadCounts()
        loadAlbums()
    }

    func reload() {
        guard isAuthorized else { return }
        loadTask?.cancel()
        let opts = options
        isLoading = true
        loadTask = Task {
            let result = await Task.detached(priority: .userInitiated) {
                PhotoQuery.fetch(opts)
            }.value
            guard !Task.isCancelled else { return }
            self.assets = result
            self.isLoading = false
        }
    }

    func reloadCounts() {
        guard isAuthorized else { return }
        countTask?.cancel()
        countTask = Task {
            let c = await Task.detached(priority: .utility) { () -> [PhotoCategory: Int] in
                var dict: [PhotoCategory: Int] = [:]
                for cat in PhotoCategory.allCases {
                    if let n = PhotoQuery.count(for: cat) { dict[cat] = n }
                }
                return dict
            }.value
            guard !Task.isCancelled else { return }
            self.counts = c
        }
    }

    func loadAlbums() {
        let result = PHAssetCollection.fetchAssetCollections(with: .album, subtype: .albumRegular, options: nil)
        var list: [PHAssetCollection] = []
        result.enumerateObjects { c, _, _ in list.append(c) }
        albums = list.sorted { ($0.localizedTitle ?? "") < ($1.localizedTitle ?? "") }
    }

    nonisolated func photoLibraryDidChange(_ changeInstance: PHChange) {
        Task { @MainActor in
            self.status = PHPhotoLibrary.authorizationStatus(for: .readWrite)
            self.refreshAll()
        }
    }

    // MARK: - 操作

    /// 删除（系统会弹窗确认，删除后进入“最近删除”，30 天内可恢复）
    @discardableResult
    func delete(_ items: [PHAsset]) async -> Bool {
        guard !items.isEmpty else { return false }
        return await perform {
            PHAssetChangeRequest.deleteAssets(items as NSArray)
        }
    }

    @discardableResult
    func setFavorite(_ items: [PHAsset], _ value: Bool) async -> Bool {
        await perform {
            for a in items where a.canPerform(.properties) {
                PHAssetChangeRequest(for: a).isFavorite = value
            }
        }
    }

    @discardableResult
    func add(_ items: [PHAsset], to album: PHAssetCollection) async -> Bool {
        await perform {
            PHAssetCollectionChangeRequest(for: album)?.addAssets(items as NSArray)
        }
    }

    @discardableResult
    func createAlbum(named title: String, with items: [PHAsset]) async -> Bool {
        await perform {
            let req = PHAssetCollectionChangeRequest.creationRequestForAssetCollection(withTitle: title)
            req.addAssets(items as NSArray)
        }
    }

    private func perform(_ changes: @escaping @Sendable () -> Void) async -> Bool {
        do {
            try await PHPhotoLibrary.shared().performChanges(changes)
            return true
        } catch {
            let ns = error as NSError
            // 用户在系统弹窗中点了“取消”，不算错误
            if !(ns.domain == NSCocoaErrorDomain && ns.code == NSUserCancelledError) {
                errorMessage = ns.localizedDescription
            }
            return false
        }
    }
}
