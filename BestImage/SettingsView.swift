import AppKit
import SwiftUI

/// BestImage ▸ Settings. Working UI: system controls and text only (styleguide §9).
struct SettingsView: View {
    @AppStorage(CropWriter.formatKey) private var format: CropWriter.Format = .png
    @AppStorage(CropWriter.locationKey) private var location: CropWriter.Location = .nextToOriginal
    @AppStorage(CropWriter.folderKey) private var folderPath = ""

    var body: some View {
        Form {
            Section("Saved crops") {
                Picker("Format", selection: $format) {
                    ForEach(CropWriter.Format.allCases) { Text($0.title).tag($0) }
                }
                Text(format.explanation)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)

                Picker("Save to", selection: $location) {
                    Text("Next to the original").tag(CropWriter.Location.nextToOriginal)
                    Text("A folder you choose").tag(CropWriter.Location.folder)
                }
                if location == .folder {
                    LabeledContent("Folder") {
                        HStack {
                            Text(folderPath.isEmpty ? "None chosen" : (folderPath as NSString).abbreviatingWithTildeInPath)
                                .lineLimit(1)
                                .truncationMode(.middle)
                                .foregroundStyle(folderPath.isEmpty ? .secondary : .primary)
                            Button("Choose…", action: chooseFolder)
                        }
                    }
                }
                Text("The original image is never changed, and a saved crop never replaces an existing file.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .frame(width: 480)
        .fixedSize(horizontal: false, vertical: true)
    }

    private func chooseFolder() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.canCreateDirectories = true
        panel.prompt = "Use Folder"
        panel.message = "Saved crops will go here."
        if !folderPath.isEmpty { panel.directoryURL = URL(fileURLWithPath: folderPath, isDirectory: true) }
        guard panel.runModal() == .OK, let url = panel.url else { return }
        folderPath = url.path
    }
}
