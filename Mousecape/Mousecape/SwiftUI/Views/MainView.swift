import SwiftUI

struct MainView: View {
    @EnvironmentObject private var state: AppState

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
            .toolbar {
                ToolbarItem {
                    Button(action: state.importPanel) {
                        Label("Import", systemImage: "square.and.arrow.down")
                    }
                }
                ToolbarItem {
                    Button(action: state.reload) {
                        Label("Reload", systemImage: "arrow.clockwise")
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
}
