import CryptoKit
import SwiftUI

private struct StoreCatalog: Decodable {
    let version: Int
    let themes: [StoreTheme]
}

private struct StoreTheme: Decodable, Identifiable {
    let name: String
    let identifier: String
    let author: String
    let file: String
    let sha256: String
    let bytes: Int
    let preview: String?

    var id: String { identifier }
}

struct StoreView: View {
    @EnvironmentObject private var state: AppState
    @Environment(\.dismiss) private var dismiss

    @State private var themes: [StoreTheme] = []
    @State private var loading = true
    @State private var errorMessage: String?
    @State private var downloadingID: String?
    @State private var searchText = ""

    private let catalogURL = URL(string: "https://raw.githubusercontent.com/wiggly-sheets/mousecape-themes/main/index.json")!

    private var installedStems: Set<String> { Set(state.capes.map(\.fileStem)) }

    private var visibleThemes: [StoreTheme] {
        guard !searchText.isEmpty else { return themes }
        return themes.filter {
            $0.name.localizedCaseInsensitiveContains(searchText)
                || $0.author.localizedCaseInsensitiveContains(searchText)
                || $0.identifier.localizedCaseInsensitiveContains(searchText)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("Store").font(.title3.weight(.semibold))
                Spacer()
                Link("Open Repository", destination: URL(string: "https://github.com/wiggly-sheets/mousecape-themes")!)
                Button("Done") { dismiss() }
                    .keyboardShortcut(.defaultAction)
            }
            .padding()
            Divider()
            TextField("Search themes", text: $searchText)
                .textFieldStyle(.roundedBorder)
                .padding(.horizontal)
                .padding(.top, 10)
            if loading {
                ProgressView("Loading themes\u{2026}")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if let errorMessage, themes.isEmpty {
                ContentUnavailableView {
                    Label("Themes Unavailable", systemImage: "wifi.slash")
                } description: {
                    Text(errorMessage)
                } actions: {
                    Button("Retry") { Task { await loadCatalog() } }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                List(visibleThemes) { theme in
                    HStack {
                        previewImage(theme)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(theme.name).lineLimit(1)
                            Text(theme.author.isEmpty ? theme.identifier : theme.author)
                                .font(.caption).foregroundStyle(.secondary).lineLimit(1)
                        }
                        Spacer()
                        if installedStems.contains(theme.identifier) {
                            Label("Installed", systemImage: "checkmark")
                                .foregroundStyle(.secondary)
                        } else {
                            Button(downloadingID == theme.identifier ? "Downloading\u{2026}" : "Download") {
                                Task { await download(theme) }
                            }
                            .disabled(downloadingID != nil)
                        }
                    }
                    .padding(.vertical, 2)
                }
                .listStyle(.inset)
            }
            if let errorMessage, !themes.isEmpty {
                Text(errorMessage)
                    .font(.caption).foregroundStyle(.secondary)
                    .padding(.horizontal).padding(.bottom, 10)
            }
        }
        .frame(width: 560, height: 520)
        .task { await loadCatalog() }
    }

    private func previewImage(_ theme: StoreTheme) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: 6).fill(Color.secondary.opacity(0.15))
            if let preview = theme.preview,
               let url = URL(string: "https://raw.githubusercontent.com/wiggly-sheets/mousecape-themes/main/" + preview) {
                AsyncImage(url: url) { image in
                    image.resizable().scaledToFit()
                } placeholder: {
                    Image(systemName: "cursorarrow.rays").foregroundStyle(.secondary)
                }
            } else {
                Image(systemName: "cursorarrow.rays").foregroundStyle(.secondary)
            }
        }
        .frame(width: 44, height: 44)
    }

    private func loadCatalog() async {
        loading = true
        errorMessage = nil
        do {
            let (data, _) = try await URLSession.shared.data(from: catalogURL)
            themes = try JSONDecoder().decode(StoreCatalog.self, from: data).themes
        } catch {
            errorMessage = "Failed to load store catalog. \(error.localizedDescription)"
        }
        loading = false
    }

    private func download(_ theme: StoreTheme) async {
        downloadingID = theme.identifier
        defer { downloadingID = nil }
        do {
            let url = URL(string: "https://raw.githubusercontent.com/wiggly-sheets/mousecape-themes/main/" + theme.file)!
            let (data, _) = try await URLSession.shared.data(from: url)
            let digest = SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
            guard digest == theme.sha256 else {
                errorMessage = "Checksum mismatch. Download cancelled."
                return
            }
            DirectoryLocations.ensureCapesDirectory()
            let destination = DirectoryLocations.capesDirectory.appendingPathComponent(theme.identifier + ".cape")
            try data.write(to: destination, options: .atomic)
            state.reload()
            state.selectedCapeID = state.capes.first { $0.fileStem == theme.identifier }?.id
        } catch {
            errorMessage = "Download failed. \(error.localizedDescription)"
        }
    }
}
