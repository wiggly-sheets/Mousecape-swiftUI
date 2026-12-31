import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct MainView: View {
    @EnvironmentObject private var state: AppState
    @State private var showingStore = false
    @Environment(\.openSettings) private var openSettings
    @ObservedObject private var settingsOpener = SettingsOpener.shared

    var body: some View {
        NavigationSplitView {
            List(selection: $state.selectedCapeID) {
                ForEach(state.filteredCapes) { cape in
                    HStack(spacing: 8) {
                        Image(systemName: cape.identifier == state.appliedIdentifier ? "checkmark.circle.fill" : "cursorarrow.rays")
                            .foregroundStyle(cape.identifier == state.appliedIdentifier ? Color.accentColor : Color.secondary)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(cape.name)
                                .lineLimit(1)
                            if !cape.author.isEmpty {
                                Text(cape.author)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }
                        }
                    }
                    .tag(cape.id)
                }
            }
            .navigationTitle("Capes")
            .searchable(text: $state.searchText, prompt: "Search capes")
            .navigationSplitViewColumnWidth(min: 288, ideal: 300, max: 360)
            .toolbar {
                ToolbarItem {
                    HStack(spacing: 4) {
                        Button(action: state.importPanel) {
                            Label("Import", systemImage: "square.and.arrow.down")
                                .labelStyle(.iconOnly)
                        }
                        .help("Import")
                        Button(action: state.reload) {
                            Label("Reload", systemImage: "arrow.clockwise")
                                .labelStyle(.iconOnly)
                        }
                        .help("Reload")
                        Button { showingStore = true } label: {
                            Label("Store", systemImage: "cart")
                                .labelStyle(.iconOnly)
                        }
                        .help("Store")
                    }
                }
            }
        } detail: {
            if let cape = state.selectedCape {
                HomeView(cape: cape)
            } else {
                ContentUnavailableView(
                    "No Capes",
                    systemImage: "cursorarrow.rays",
                    description: Text("Import a .cape file, a Windows cursor set, or a MaCursor theme to get started.")
                )
            }
        }
        .onOpenURL { url in
            state.handleOpen(url)
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            state.refreshPointerColorState()
        }
        .sheet(isPresented: $showingStore) {
            StoreView()
                .environmentObject(state)
        }
        .onDrop(of: [.fileURL], isTargeted: nil) { providers in
            handleDrop(providers)
        }
        .onChange(of: settingsOpener.count) { _, newCount in
            if newCount > 0 { openSettings() }
        }
        .alert(
            "Mousecape",
            isPresented: Binding(
                get: { state.alertMessage != nil },
                set: { if !$0 { state.alertMessage = nil } }
            )
        ) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(state.alertMessage ?? "")
        }
    }

    private func handleDrop(_ providers: [NSItemProvider]) -> Bool {
        let group = DispatchGroup()
        let collector = DroppedURLCollector()
        for provider in providers {
            group.enter()
            _ = provider.loadObject(ofClass: URL.self) { object, _ in
                if let url = object {
                    collector.append(url)
                }
                group.leave()
            }
        }
        group.notify(queue: .main) {
            for url in collector.urls {
                state.handleOpen(url)
            }
        }
        return true
    }
}

/// Thread-safe collector for dropped file URLs (provider callbacks run off-main).
private final class DroppedURLCollector: @unchecked Sendable {
    private var storage: [URL] = []
    private let lock = NSLock()

    func append(_ url: URL) {
        lock.lock()
        storage.append(url)
        lock.unlock()
    }

    var urls: [URL] {
        lock.lock()
        defer { lock.unlock() }
        return storage
    }
}
