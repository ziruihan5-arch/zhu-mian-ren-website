import SwiftUI
import Photos

/// 主界面：分类标签 + 照片网格 + 批量操作
struct LibraryView: View {
    @EnvironmentObject private var library: PhotoLibrary

    @State private var isSelecting = false
    @State private var selection = Set<String>()
    @State private var showFilters = false
    @State private var showQuickSort = false
    @State private var showDeleteConfirm = false
    @State private var showNewAlbum = false
    @State private var newAlbumName = ""
    @State private var path: [String] = []

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 2), count: 4)

    private var selectedAssets: [PHAsset] {
        library.assets.filter { selection.contains($0.localIdentifier) }
    }

    var body: some View {
        NavigationStack(path: $path) {
            VStack(spacing: 0) {
                categoryBar
                Divider()
                summaryBar
                grid
            }
            .navigationTitle("照片整理")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbarContent }
            .safeAreaInset(edge: .bottom) {
                if isSelecting { selectionBar }
            }
            .navigationDestination(for: String.self) { id in
                if let asset = library.assets.first(where: { $0.localIdentifier == id })
                    ?? PHAsset.fetchAssets(withLocalIdentifiers: [id], options: nil).firstObject {
                    AssetDetailView(asset: asset)
                } else {
                    Text("这张照片已被删除").foregroundStyle(.secondary)
                }
            }
            .sheet(isPresented: $showFilters) {
                FilterSheet(options: library.options) { library.options = $0 }
            }
            .fullScreenCover(isPresented: $showQuickSort) {
                QuickSortView(assets: library.assets)
                    .environmentObject(library)
            }
            .confirmationDialog(
                "删除 \(selection.count) 项？",
                isPresented: $showDeleteConfirm,
                titleVisibility: .visible
            ) {
                Button("删除 \(selection.count) 项", role: .destructive) {
                    let items = selectedAssets
                    Task {
                        if await library.delete(items) { exitSelection() }
                    }
                }
            } message: {
                Text("删除的项目会移到「最近删除」，30 天内可以恢复。")
            }
            .alert("新建相簿", isPresented: $showNewAlbum) {
                TextField("相簿名称", text: $newAlbumName)
                Button("取消", role: .cancel) {}
                Button("创建并加入") {
                    let name = newAlbumName.trimmingCharacters(in: .whitespaces)
                    let items = selectedAssets
                    guard !name.isEmpty else { return }
                    Task {
                        if await library.createAlbum(named: name, with: items) { exitSelection() }
                    }
                }
            }
            .alert("操作失败", isPresented: Binding(
                get: { library.errorMessage != nil },
                set: { if !$0 { library.errorMessage = nil } }
            )) {
                Button("好") { library.errorMessage = nil }
            } message: {
                Text(library.errorMessage ?? "")
            }
        }
    }

    // MARK: - 分类标签

    private var categoryBar: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(PhotoCategory.allCases) { cat in
                        let active = library.options.category == cat
                        Button {
                            library.options.category = cat
                            selection.removeAll()
                            withAnimation { proxy.scrollTo(cat.id, anchor: .center) }
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: cat.icon)
                                Text(cat.title)
                                if let n = library.counts[cat] {
                                    Text("\(n)")
                                        .font(.caption2.monospacedDigit())
                                        .foregroundStyle(active ? Color.white.opacity(0.8) : Color.secondary)
                                }
                            }
                            .font(.subheadline)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(active ? Color.accentColor : Color(.secondarySystemBackground), in: Capsule())
                            .foregroundStyle(active ? Color.white : Color.primary)
                        }
                        .buttonStyle(.plain)
                        .id(cat.id)
                    }
                }
                .padding(.horizontal)
                .padding(.vertical, 8)
            }
        }
    }

    private var summaryBar: some View {
        HStack {
            if library.isLoading {
                ProgressView().controlSize(.small)
                Text("正在读取…")
            } else {
                Text("共 \(library.assets.count) 项")
            }
            if library.options.hasExtraFilters {
                Text("· 已应用筛选")
                    .foregroundStyle(.tint)
                Button("清除") {
                    var o = FilterOptions()
                    o.category = library.options.category
                    o.sort = library.options.sort
                    library.options = o
                }
                .font(.footnote.bold())
            }
            Spacer()
            if isSelecting {
                Text("已选 \(selection.count)").foregroundStyle(.tint)
            }
        }
        .font(.footnote)
        .foregroundStyle(.secondary)
        .padding(.horizontal)
        .padding(.vertical, 6)
    }

    // MARK: - 网格

    private var grid: some View {
        ScrollView {
            if library.assets.isEmpty && !library.isLoading {
                VStack(spacing: 12) {
                    Image(systemName: "photo.on.rectangle")
                        .font(.largeTitle)
                    Text(library.options.category == .duplicates ? "没有发现疑似重复的照片" : "没有符合条件的项目")
                }
                .foregroundStyle(.secondary)
                .padding(.top, 120)
            }
            LazyVGrid(columns: columns, spacing: 2) {
                ForEach(library.assets, id: \.localIdentifier) { asset in
                    let id = asset.localIdentifier
                    ThumbnailView(
                        asset: asset,
                        manager: library.imageManager,
                        isSelected: selection.contains(id),
                        isSelecting: isSelecting
                    )
                    .onTapGesture {
                        if isSelecting { toggle(id) } else { path.append(id) }
                    }
                    .onLongPressGesture {
                        if !isSelecting { isSelecting = true }
                        toggle(id)
                    }
                }
            }
        }
    }

    private func toggle(_ id: String) {
        if selection.contains(id) { selection.remove(id) } else { selection.insert(id) }
    }

    private func exitSelection() {
        selection.removeAll()
        isSelecting = false
    }

    // MARK: - 工具栏

    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        ToolbarItem(placement: .navigationBarLeading) {
            Button {
                showFilters = true
            } label: {
                Image(systemName: library.options.hasExtraFilters
                      ? "line.3.horizontal.decrease.circle.fill"
                      : "line.3.horizontal.decrease.circle")
            }
            .accessibilityLabel("筛选")
        }
        ToolbarItem(placement: .navigationBarTrailing) {
            Button {
                showQuickSort = true
            } label: {
                Image(systemName: "rectangle.stack")
            }
            .disabled(library.assets.isEmpty)
            .accessibilityLabel("快速整理")
        }
        ToolbarItem(placement: .navigationBarTrailing) {
            Button(isSelecting ? "完成" : "选择") {
                if isSelecting { exitSelection() } else { isSelecting = true }
            }
        }
    }

    // MARK: - 批量操作栏

    private var selectionBar: some View {
        VStack(spacing: 8) {
            HStack {
                let allSelected = !library.assets.isEmpty && selection.count == library.assets.count
                Button(allSelected ? "取消全选" : "全选") {
                    if allSelected {
                        selection.removeAll()
                    } else {
                        selection = Set(library.assets.map(\.localIdentifier))
                    }
                }
                if library.options.category == .duplicates {
                    Button("选中多余重复项") { selectDuplicateExtras() }
                }
                Spacer()
            }
            .font(.subheadline)

            HStack(spacing: 0) {
                barButton("收藏", "heart") {
                    let items = selectedAssets
                    Task { await library.setFavorite(items, true) }
                }
                barButton("取消收藏", "heart.slash") {
                    let items = selectedAssets
                    Task { await library.setFavorite(items, false) }
                }
                Menu {
                    Button {
                        newAlbumName = ""
                        showNewAlbum = true
                    } label: {
                        Label("新建相簿…", systemImage: "plus")
                    }
                    if !library.albums.isEmpty {
                        Divider()
                        ForEach(library.albums, id: \.localIdentifier) { album in
                            Button(album.localizedTitle ?? "未命名") {
                                let items = selectedAssets
                                Task {
                                    if await library.add(items, to: album) { exitSelection() }
                                }
                            }
                        }
                    }
                } label: {
                    barLabel("加入相簿", "rectangle.stack.badge.plus")
                }
                .frame(maxWidth: .infinity)
                barButton("删除", "trash", role: .destructive) {
                    showDeleteConfirm = true
                }
            }
            .disabled(selection.isEmpty)
        }
        .padding(.horizontal)
        .padding(.vertical, 10)
        .background(.bar)
    }

    private func barButton(_ title: String, _ icon: String, role: ButtonRole? = nil, action: @escaping () -> Void) -> some View {
        Button(role: role, action: action) {
            barLabel(title, icon)
        }
        .frame(maxWidth: .infinity)
        .tint(role == .destructive ? .red : nil)
    }

    private func barLabel(_ title: String, _ icon: String) -> some View {
        VStack(spacing: 2) {
            Image(systemName: icon).font(.title3)
            Text(title).font(.caption2)
        }
    }

    /// 每组重复照片保留第一张，选中其余的
    private func selectDuplicateExtras() {
        let groups = PhotoQuery.duplicateGroups(in: library.assets)
        selection = Set(groups.flatMap { $0.dropFirst().map(\.localIdentifier) })
    }
}
