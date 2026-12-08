import Foundation
import Photos

/// 根据筛选条件从相册中查询资源（在后台线程运行）
enum PhotoQuery {

    static func fetch(_ o: FilterOptions) -> [PHAsset] {
        let result = fetchResult(category: o.category, options: o)
        guard let result else { return [] }

        var out: [PHAsset] = []
        out.reserveCapacity(result.count)
        result.enumerateObjects { asset, _, _ in
            if passesInMemoryFilters(asset, o) { out.append(asset) }
        }

        if o.category == .duplicates {
            out = duplicateGroups(in: out).flatMap { $0 }
        }
        return out
    }

    /// 只统计数量（用于分类标签上的数字），不做内存中的过滤
    static func count(for category: PhotoCategory) -> Int? {
        guard category != .duplicates else { return nil }
        return fetchResult(category: category, options: FilterOptions(category: category))?.count
    }

    // MARK: - 内部实现

    private static func fetchResult(category: PhotoCategory, options o: FilterOptions) -> PHFetchResult<PHAsset>? {
        let fo = PHFetchOptions()
        // 查重时需要按时间排序以便分组展示
        fo.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: o.sort == .oldest)]

        var preds: [NSPredicate] = []
        switch category {
        case .photos: preds.append(mediaType(.image))
        case .videos: preds.append(mediaType(.video))
        case .screenshots: preds.append(subtype(.photoScreenshot))
        case .livePhotos: preds.append(subtype(.photoLive))
        case .portraits: preds.append(subtype(.photoDepthEffect))
        case .panoramas: preds.append(subtype(.photoPanorama))
        case .slomo: preds.append(subtype(.videoHighFrameRate))
        case .timelapse: preds.append(subtype(.videoTimelapse))
        case .favorites: preds.append(NSPredicate(format: "favorite == YES"))
        case .all, .selfies, .bursts, .animated, .duplicates: break
        }

        if o.favoritesOnly && category != .favorites {
            preds.append(NSPredicate(format: "favorite == YES"))
        }
        if o.useDateRange {
            let cal = Calendar.current
            let start = cal.startOfDay(for: min(o.startDate, o.endDate))
            let endDay = cal.startOfDay(for: max(o.startDate, o.endDate))
            let end = cal.date(byAdding: .day, value: 1, to: endDay) ?? endDay
            preds.append(NSPredicate(format: "creationDate >= %@ AND creationDate < %@", start as NSDate, end as NSDate))
        }
        if o.minVideoDuration > 0 {
            preds.append(NSPredicate(format: "duration >= %@", NSNumber(value: o.minVideoDuration)))
        }

        if !preds.isEmpty {
            fo.predicate = NSCompoundPredicate(andPredicateWithSubpredicates: preds)
        }

        if let sub = category.smartAlbum {
            guard let album = PHAssetCollection.fetchAssetCollections(with: .smartAlbum, subtype: sub, options: nil).firstObject else {
                return nil
            }
            return PHAsset.fetchAssets(in: album, options: fo)
        }
        return PHAsset.fetchAssets(with: fo)
    }

    private static func mediaType(_ t: PHAssetMediaType) -> NSPredicate {
        NSPredicate(format: "mediaType == %@", NSNumber(value: t.rawValue))
    }

    private static func subtype(_ s: PHAssetMediaSubtype) -> NSPredicate {
        NSPredicate(format: "(mediaSubtypes & %@) != 0", NSNumber(value: s.rawValue))
    }

    private static func passesInMemoryFilters(_ a: PHAsset, _ o: FilterOptions) -> Bool {
        switch o.orientation {
        case .any: break
        case .portrait: if a.pixelHeight <= a.pixelWidth { return false }
        case .landscape: if a.pixelWidth <= a.pixelHeight { return false }
        case .square: if a.pixelWidth != a.pixelHeight { return false }
        }
        switch o.location {
        case .any: break
        case .with: if a.location == nil { return false }
        case .without: if a.location != nil { return false }
        }
        return true
    }

    // MARK: - 疑似重复

    /// 拍摄时间（精确到秒）、尺寸、类型都相同的视为疑似重复
    static func duplicateKey(_ a: PHAsset) -> String {
        let t = Int(a.creationDate?.timeIntervalSince1970 ?? 0)
        return "\(t)-\(a.pixelWidth)x\(a.pixelHeight)-\(a.mediaType.rawValue)-\(Int(a.duration))"
    }

    /// 返回所有重复组（每组至少 2 项），组内保持原顺序
    static func duplicateGroups(in assets: [PHAsset]) -> [[PHAsset]] {
        var order: [String] = []
        var groups: [String: [PHAsset]] = [:]
        for a in assets where a.creationDate != nil {
            let k = duplicateKey(a)
            if groups[k] == nil { order.append(k) }
            groups[k, default: []].append(a)
        }
        return order.compactMap { k in
            let g = groups[k]!
            return g.count > 1 ? g : nil
        }
    }
}
