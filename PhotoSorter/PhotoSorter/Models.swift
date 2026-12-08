import Foundation
import Photos

/// 照片分类（顶部的分类标签）
enum PhotoCategory: String, CaseIterable, Identifiable {
    case all, photos, videos, screenshots, livePhotos, portraits, selfies
    case panoramas, bursts, animated, slomo, timelapse, favorites, duplicates

    var id: String { rawValue }

    var title: String {
        switch self {
        case .all: return "全部"
        case .photos: return "照片"
        case .videos: return "视频"
        case .screenshots: return "截屏"
        case .livePhotos: return "实况"
        case .portraits: return "人像"
        case .selfies: return "自拍"
        case .panoramas: return "全景"
        case .bursts: return "连拍"
        case .animated: return "动图"
        case .slomo: return "慢动作"
        case .timelapse: return "延时"
        case .favorites: return "收藏"
        case .duplicates: return "疑似重复"
        }
    }

    var icon: String {
        switch self {
        case .all: return "square.grid.2x2"
        case .photos: return "photo"
        case .videos: return "video"
        case .screenshots: return "camera.viewfinder"
        case .livePhotos: return "livephoto"
        case .portraits: return "cube"
        case .selfies: return "person.crop.square"
        case .panoramas: return "pano"
        case .bursts: return "square.stack.3d.down.right"
        case .animated: return "square.stack.3d.forward.dottedline"
        case .slomo: return "slowmo"
        case .timelapse: return "timelapse"
        case .favorites: return "heart"
        case .duplicates: return "square.on.square"
        }
    }

    /// 需要通过系统“智能相簿”获取的分类
    var smartAlbum: PHAssetCollectionSubtype? {
        switch self {
        case .selfies: return .smartAlbumSelfPortraits
        case .bursts: return .smartAlbumBursts
        case .animated: return .smartAlbumAnimated
        default: return nil
        }
    }
}

enum SortOrder: String, CaseIterable, Identifiable {
    case newest, oldest
    var id: String { rawValue }
    var title: String { self == .newest ? "最新在前" : "最早在前" }
}

enum LocationFilter: String, CaseIterable, Identifiable {
    case any, with, without
    var id: String { rawValue }
    var title: String {
        switch self {
        case .any: return "不限"
        case .with: return "有位置"
        case .without: return "无位置"
        }
    }
}

enum OrientationFilter: String, CaseIterable, Identifiable {
    case any, portrait, landscape, square
    var id: String { rawValue }
    var title: String {
        switch self {
        case .any: return "不限"
        case .portrait: return "竖图"
        case .landscape: return "横图"
        case .square: return "方图"
        }
    }
}

/// 所有筛选条件
struct FilterOptions: Equatable {
    var category: PhotoCategory = .all
    var sort: SortOrder = .newest
    var useDateRange = false
    var startDate: Date = Calendar.current.date(byAdding: .month, value: -1, to: Date()) ?? Date()
    var endDate: Date = Date()
    var favoritesOnly = false
    var location: LocationFilter = .any
    var orientation: OrientationFilter = .any
    /// 视频最短时长（秒），0 表示不限
    var minVideoDuration: Double = 0

    /// 除分类和排序外，是否设置了其它筛选条件
    var hasExtraFilters: Bool {
        useDateRange || favoritesOnly || location != .any || orientation != .any || minVideoDuration > 0
    }
}
