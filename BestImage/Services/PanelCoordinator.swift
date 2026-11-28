import AppKit
import UniformTypeIdentifiers

@MainActor
enum PanelCoordinator {
    /// `prompt` is the panel's confirm button, so it says what happens next.
    static func chooseImages(prompt: String) -> [URL] {
        let panel = NSOpenPanel()
        panel.title = "Choose Images"
        panel.prompt = prompt
        panel.canChooseDirectories = false
        panel.canChooseFiles = true
        panel.allowsMultipleSelection = true
        panel.allowedContentTypes = [.image]
        return panel.runModal() == .OK ? panel.urls : []
    }
}
