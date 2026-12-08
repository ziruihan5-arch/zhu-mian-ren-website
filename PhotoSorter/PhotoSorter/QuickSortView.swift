import SwiftUI
import Photos

/// 快速整理：一张一张看，左滑删除、右滑保留，最后统一删除
struct QuickSortView: View {
    let assets: [PHAsset]

    @EnvironmentObject private var library: PhotoLibrary
    @Environment(\.dismiss) private var dismiss

    private enum Decision { case keep, delete }

    @State private var index = 0
    @State private var history: [(Int, Decision)] = []
    @State private var toDelete: [PHAsset] = []
    @State private var drag: CGSize = .zero
    @State private var favorites = Set<String>()
    @State private var showFinishConfirm = false

    private var current: PHAsset? { index < assets.count ? assets[index] : nil }

    var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                header
                if let asset = current {
                    card(asset)
                    controls(asset)
                } else {
                    finishedView
                }
            }
            .padding()
            .navigationTitle("快速整理")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("关闭") {
                        if toDelete.isEmpty { dismiss() } else { showFinishConfirm = true }
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") {
                        if toDelete.isEmpty { dismiss() } else { showFinishConfirm = true }
                    }
                    .bold()
                }
            }
            .confirmationDialog("删除标记的 \(toDelete.count) 项？", isPresented: $showFinishConfirm, titleVisibility: .visible) {
                Button("删除 \(toDelete.count) 项", role: .destructive) { commit() }
                Button("放弃标记并关闭") { dismiss() }
                Button("继续整理", role: .cancel) {}
            } message: {
                Text("删除的项目会移到「最近删除」，30 天内可以恢复。")
            }
        }
    }

    private var header: some View {
        HStack {
            Text("\(min(index + 1, assets.count)) / \(assets.count)")
                .monospacedDigit()
            Spacer()
            Label("待删除 \(toDelete.count)", systemImage: "trash")
                .foregroundStyle(toDelete.isEmpty ? Color.secondary : Color.red)
        }
        .font(.subheadline)
    }

    private func card(_ asset: PHAsset) -> some View {
        AssetPreview(asset: asset)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color.black, in: RoundedRectangle(cornerRadius: 16))
            .clipShape(RoundedRectangle(cornerRadius: 16))
            .overlay(alignment: .topLeading) { stamp("删除", .red, visible: drag.width < -40) }
            .overlay(alignment: .topTrailing) { stamp("保留", .green, visible: drag.width > 40) }
            .overlay(alignment: .bottomLeading) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(dateString(asset.creationDate))
                    Text(typeDescription(asset) + (asset.mediaType == .video ? " · \(formatDuration(asset.duration))" : ""))
                }
                .font(.caption)
                .foregroundStyle(.white)
                .padding(8)
                .background(.black.opacity(0.4), in: RoundedRectangle(cornerRadius: 8))
                .padding(10)
            }
            .offset(x: drag.width, y: drag.height * 0.2)
            .rotationEffect(.degrees(Double(drag.width) / 25))
            .gesture(
                DragGesture()
                    .onChanged { drag = $0.translation }
                    .onEnded { v in
                        if v.translation.width < -120 {
                            decide(.delete)
                        } else if v.translation.width > 120 {
                            decide(.keep)
                        } else {
                            withAnimation(.spring()) { drag = .zero }
                        }
                    }
            )
            .id(asset.localIdentifier)
    }

    private func stamp(_ text: String, _ color: Color, visible: Bool) -> some View {
        Text(text)
            .font(.title.bold())
            .foregroundStyle(color)
            .padding(.horizontal, 12)
            .padding(.vertical, 4)
            .overlay(RoundedRectangle(cornerRadius: 8).stroke(color, lineWidth: 3))
            .rotationEffect(.degrees(-12))
            .padding(20)
            .opacity(visible ? 1 : 0)
    }

    private func controls(_ asset: PHAsset) -> some View {
        let fav = favorites.contains(asset.localIdentifier) || asset.isFavorite
        return HStack(spacing: 28) {
            circleButton("trash", .red, size: 64) { decide(.delete) }
            circleButton("arrow.uturn.backward", .gray, size: 48) { undo() }
                .disabled(history.isEmpty)
                .opacity(history.isEmpty ? 0.4 : 1)
            circleButton(fav ? "heart.fill" : "heart", .pink, size: 48) {
                let id = asset.localIdentifier
                Task {
                    if await library.setFavorite([asset], !fav) {
                        if fav { favorites.remove(id) } else { favorites.insert(id) }
                    }
                }
            }
            circleButton("checkmark", .green, size: 64) { decide(.keep) }
        }
        .padding(.bottom, 8)
    }

    private func circleButton(_ icon: String, _ color: Color, size: CGFloat, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: size * 0.4, weight: .semibold))
                .foregroundStyle(color)
                .frame(width: size, height: size)
                .background(Color(.secondarySystemBackground), in: Circle())
        }
        .buttonStyle(.plain)
    }

    private var finishedView: some View {
        VStack(spacing: 16) {
            Spacer()
            Image(systemName: "checkmark.seal.fill")
                .font(.system(size: 60))
                .foregroundStyle(.green)
            Text("已全部看完")
                .font(.title2.bold())
            if toDelete.isEmpty {
                Text("没有标记要删除的项目").foregroundStyle(.secondary)
                Button("关闭") { dismiss() }.buttonStyle(.borderedProminent)
            } else {
                Button("删除标记的 \(toDelete.count) 项", role: .destructive) { commit() }
                    .buttonStyle(.borderedProminent)
                    .tint(.red)
                Button("撤销上一步") { undo() }
            }
            Spacer()
        }
    }

    // MARK: - 逻辑

    private func decide(_ d: Decision) {
        guard let asset = current else { return }
        let generator = UIImpactFeedbackGenerator(style: .light)
        generator.impactOccurred()
        withAnimation(.easeIn(duration: 0.18)) {
            drag = CGSize(width: d == .delete ? -600 : 600, height: 0)
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.18) {
            if d == .delete { toDelete.append(asset) }
            history.append((index, d))
            index += 1
            drag = .zero
        }
    }

    private func undo() {
        guard let last = history.popLast() else { return }
        let (i, d) = last
        if d == .delete, let marked = toDelete.last, marked.localIdentifier == assets[i].localIdentifier {
            toDelete.removeLast()
        }
        index = i
        drag = .zero
    }

    private func commit() {
        let items = toDelete
        Task {
            if await library.delete(items) { dismiss() }
        }
    }
}
