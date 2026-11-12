import AppKit
import SwiftUI

/// BestImage ▸ Settings. Working UI: system controls and text only (styleguide §9).
struct SettingsView: View {
    @AppStorage(CropWriter.formatKey) private var format: CropWriter.Format = .png
    @AppStorage(CropWriter.locationKey) private var location: CropWriter.Location = .nextToOriginal
    @AppStorage(CropWriter.folderKey) private var folderPath = ""
    @AppStorage(ScoreCopier.enabledKey) private var copiesScored = true
    @AppStorage(ScoreCopier.locationKey) private var copyLocation: CropWriter.Location = .nextToOriginal
    @AppStorage(ScoreCopier.folderKey) private var copyFolderPath = ""

    var body: some View {
        Form {
            Section("Scored images") {
                Toggle("Copy with score instead of renaming", isOn: $copiesScored)
                Text("Off renames each original in place. On leaves every original untouched and saves a copy named with its score. Copies share the original's storage on APFS until one is changed.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)

                if copiesScored {
                    Picker("Save copies to", selection: $copyLocation) {
                        Text("Next to the original").tag(CropWriter.Location.nextToOriginal)
                        Text("A folder you choose").tag(CropWriter.Location.folder)
                    }
                    if copyLocation == .folder {
                        LabeledContent("Folder") {
                            HStack {
                                Text(copyFolderPath.isEmpty ? "None chosen" : (copyFolderPath as NSString).abbreviatingWithTildeInPath)
                                    .lineLimit(1)
                                    .truncationMode(.middle)
                                    .foregroundStyle(copyFolderPath.isEmpty ? .secondary : .primary)
                                Button("Choose…") { chooseFolder(into: $copyFolderPath, message: "Scored copies will go here.") }
                            }
                        }
                    }
                }
            }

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
                            Button("Choose…") { chooseFolder(into: $folderPath, message: "Saved crops will go here.") }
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

    private func chooseFolder(into path: Binding<String>, message: String) {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.canCreateDirectories = true
        panel.prompt = "Use Folder"
        panel.message = message
        if !path.wrappedValue.isEmpty { panel.directoryURL = URL(fileURLWithPath: path.wrappedValue, isDirectory: true) }
        guard panel.runModal() == .OK, let url = panel.url else { return }
        path.wrappedValue = url.path
    }
}
