import SwiftUI
import Photos

/// 根据相册权限显示不同页面
struct RootView: View {
    @EnvironmentObject private var library: PhotoLibrary
    @Environment(\.openURL) private var openURL

    var body: some View {
        switch library.status {
        case .authorized, .limited:
            LibraryView()
        case .notDetermined:
            permissionView(
                text: "需要访问你的照片，才能筛选、整理和删除。\n所有处理都在手机本地完成，不会上传任何照片。",
                button: "允许访问照片"
            ) {
                Task { await library.requestAccess() }
            }
        default:
            permissionView(
                text: "没有照片访问权限。\n请到「设置 › 隐私与安全性 › 照片」中允许访问“完整照片图库”。",
                button: "打开设置"
            ) {
                if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
            }
        }
    }

    private func permissionView(text: String, button: String, action: @escaping () -> Void) -> some View {
        VStack(spacing: 24) {
            Image(systemName: "photo.on.rectangle.angled")
                .font(.system(size: 64))
                .foregroundStyle(.tint)
            Text("照片整理")
                .font(.largeTitle.bold())
            Text(text)
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
            Button(button, action: action)
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
        }
        .padding(32)
    }
}
