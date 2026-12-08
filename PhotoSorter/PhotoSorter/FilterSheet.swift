import SwiftUI

/// 高级筛选：日期、收藏、位置、方向、视频时长、排序
struct FilterSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var draft: FilterOptions
    private let onApply: (FilterOptions) -> Void

    init(options: FilterOptions, onApply: @escaping (FilterOptions) -> Void) {
        _draft = State(initialValue: options)
        self.onApply = onApply
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("排序") {
                    Picker("排序", selection: $draft.sort) {
                        ForEach(SortOrder.allCases) { Text($0.title).tag($0) }
                    }
                    .pickerStyle(.segmented)
                }

                Section("拍摄日期") {
                    Toggle("按日期筛选", isOn: $draft.useDateRange)
                    if draft.useDateRange {
                        DatePicker("开始", selection: $draft.startDate, displayedComponents: .date)
                        DatePicker("结束", selection: $draft.endDate, displayedComponents: .date)
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack {
                                quick("今天", days: 0)
                                quick("近 7 天", days: 6)
                                quick("近 30 天", days: 29)
                                quick("近一年", days: 364)
                                Button("今年") {
                                    let cal = Calendar.current
                                    draft.startDate = cal.date(from: cal.dateComponents([.year], from: Date())) ?? Date()
                                    draft.endDate = Date()
                                }
                                Button("一年以前") {
                                    draft.startDate = Date(timeIntervalSince1970: 0)
                                    draft.endDate = Calendar.current.date(byAdding: .year, value: -1, to: Date()) ?? Date()
                                }
                            }
                            .buttonStyle(.bordered)
                            .font(.footnote)
                        }
                    }
                }

                Section("属性") {
                    Toggle("只看收藏", isOn: $draft.favoritesOnly)
                    Picker("地理位置", selection: $draft.location) {
                        ForEach(LocationFilter.allCases) { Text($0.title).tag($0) }
                    }
                    Picker("画面方向", selection: $draft.orientation) {
                        ForEach(OrientationFilter.allCases) { Text($0.title).tag($0) }
                    }
                }

                Section {
                    Picker("视频最短时长", selection: $draft.minVideoDuration) {
                        Text("不限").tag(0.0)
                        Text("10 秒以上").tag(10.0)
                        Text("30 秒以上").tag(30.0)
                        Text("1 分钟以上").tag(60.0)
                        Text("5 分钟以上").tag(300.0)
                        Text("10 分钟以上").tag(600.0)
                    }
                } header: {
                    Text("视频")
                } footer: {
                    Text("设置后只显示达到时长的视频，适合找出占空间的长视频。")
                }

                Section {
                    Button("重置所有筛选", role: .destructive) {
                        let category = draft.category
                        draft = FilterOptions()
                        draft.category = category
                    }
                }
            }
            .navigationTitle("筛选")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("应用") {
                        onApply(draft)
                        dismiss()
                    }
                    .bold()
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private func quick(_ title: String, days: Int) -> some View {
        Button(title) {
            draft.endDate = Date()
            draft.startDate = Calendar.current.date(byAdding: .day, value: -days, to: Date()) ?? Date()
        }
    }
}
