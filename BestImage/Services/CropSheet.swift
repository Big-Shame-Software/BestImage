import ImageIO
import SwiftUI
import UniformTypeIdentifiers

/// Crop an image, auto-detect its subject on a transparent or white background, and save a
/// cutout copy. Brushes let you restore background that was removed by mistake (the white
/// dress on a white poster) or erase what was left behind.
/// Color behind the cutout preview and loupes. Green makes a removed background obvious.
enum Backdrop: String, CaseIterable, Identifiable {
    case white = "White"
    case green = "Green"
    case black = "Black"

    var id: String { rawValue }

    /// Components in 0–255.
    var rgb: (r: Int, g: Int, b: Int) {
        switch self {
        case .white: (255, 255, 255)
        case .green: (0, 230, 51)
        case .black: (0, 0, 0)
        }
    }

    var color: Color {
        Color(red: Double(rgb.r) / 255, green: Double(rgb.g) / 255, blue: Double(rgb.b) / 255)
    }
}

struct CropSheet: View {
    let job: ImageJob
    let onSaved: (URL) -> Void
    let close: () -> Void

    private enum Mode: String, CaseIterable, Identifiable {
        case crop = "Crop"
        case restore = "Restore"
        case erase = "Erase"
        var id: String { rawValue }
    }

    private enum Corner: CaseIterable {
        case topLeft, topRight, bottomLeft, bottomRight
    }

    @State private var source: CGImage?
    @State private var analysis: CutoutDetector.Analysis?
    /// The brush overrides live in a reference type so SwiftUI never compares the bytes (see `BrushMask`).
    @State private var brushMask = BrushMask()
    /// Bumped once per drag event, not per pixel, so the Reset button and the preview notice a stroke.
    @State private var maskVersion = 0
    @State private var preview: CGImage?
    @State private var cropRect = CGRect.zero
    @State private var rectIsManual = false
    /// What the person set with "Cut out background". `showCutout` is what applies to this image.
    @State private var wantsCutout = true
    private var showCutout: Bool {
        CutoutDetector.cutoutApplies(wanted: wantsCutout, background: analysis?.background)
    }
    /// Display zoom relative to "fit to window". The canvas scrolls when zoomed in.
    @State private var zoom: Double = 1
    @State private var shadowLevel = Double(CutoutDetector.defaultShadowLevel)
    @State private var analysisTask: Task<Void, Never>?
    /// The one analysis that may run for this window; cancelled when a newer one starts or the window closes.
    @State private var analysisWork: Task<CutoutDetector.Analysis?, Never>?
    @State private var analysisRun = 0
    /// The Find Trims scan, cancelled (and its magick processes stopped) when the window closes.
    @State private var trimWork: Task<[TrimSuggestion], Error>?
    /// Counts cutout preview requests; a finished preview is used only if it is still the newest.
    @State private var previewGeneration = 0
    /// The `maskVersion` the current `preview` was built from; saving reuses the preview only while it still matches.
    @State private var previewMaskVersion = -1
    @State private var isUpdatingPreview = false
    /// Identifies this crop window in the debug log.
    @State private var windowID = Diagnostics.nextRunID()
    @State private var mode: Mode = .crop
    /// Brush radius in on-screen points, converted to image pixels when painting.
    @State private var brushRadius: Double = 22
    @State private var statusText = "Loading…"
    @State private var isWorking = false
    @State private var errorText: String?
    @State private var suggestions: [TrimSuggestion] = []
    @State private var isSuggesting = false
    @State private var trimBackground: TrimBackground = .auto
    @State private var edgeStep = 1
    @State private var loupeZoom: CGFloat = 6
    @State private var splitting = false
    @State private var backdrop: Backdrop = .green
    /// The edge the user adjusted most recently; its color is shown in the meter.
    @State private var lastEdge: Side?
    /// Boxes for split mode, in image pixels. `cropRect` mirrors the selected box.
    @State private var boxes: [CGRect] = []
    @State private var selectedBox = 0
    /// The edge preview under the cursor. Held in its own observable object, read only by the edge meter, so moving the
    /// cursor redraws the meter and not the whole window (and the big preview).
    @State private var hoverModel = LoupeHoverModel()
    /// Edge colours already read, so a redraw doesn't crop and draw the strip again.
    @State private var edgeReadingCache = ImageResultCache<EdgeReadingKey, EdgeColor?>(limit: 128)

    private typealias Side = ManualInsets.Side

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Crop & Cut Out").font(.title2.weight(.semibold))
            Text(job.currentURL.lastPathComponent)
                .font(.caption)
                .foregroundStyle(.secondary)

            HStack(alignment: .top, spacing: 14) {
                canvas
                    .frame(minHeight: 420, maxHeight: .infinity)
                    .background(.quaternary.opacity(0.25), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                sidebar
                    .frame(width: 300)
                    .frame(maxHeight: .infinity)
            }

            controls

            HStack {
                Text(errorText ?? (isUpdatingPreview ? "Updating preview…" : statusText))
                    .font(.caption)
                    .foregroundStyle(errorText == nil ? Color.secondary : Color.red)
                    .lineLimit(2)
                Spacer()
                Button("Cancel") { close() }
                    .keyboardShortcut(.cancelAction)
                Button(saveTitle, action: performSave)
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut(.defaultAction)
                    .disabled(source == nil || isWorking)
            }
        }
        .padding(20)
        .frame(minWidth: 960, maxWidth: .infinity, minHeight: 640, maxHeight: .infinity, alignment: .topLeading)
        .task { await load() }
        .onAppear { Diagnostics.log(Diagnostics.crop, "crop window \(windowID) opened, footprint \(Diagnostics.footprintMB()) MB") }
        .onDisappear {
            analysisTask?.cancel()
            analysisWork?.cancel()
            trimWork?.cancel()
            Diagnostics.log(Diagnostics.crop, "crop window \(windowID) closed, footprint \(Diagnostics.footprintMB()) MB")
        }
        .onChange(of: shadowLevel) { _, _ in scheduleAnalysis() }
        .onChange(of: cropRect) { _, newRect in
            if splitting, boxes.indices.contains(selectedBox) { boxes[selectedBox] = newRect }
        }
        .onChange(of: splitting) { _, isOn in
            guard isOn else { return }
            if boxes.isEmpty { boxes = proposeBoxes() }
            selectBox(min(selectedBox, max(0, boxes.count - 1)))
        }
    }

    // MARK: - Layout

    private var canvas: some View {
        GeometryReader { geo in
            if let source {
                let fit = fittedSize(source, in: geo.size)
                let size = CGSize(width: fit.width * zoom, height: fit.height * zoom)
                let scale = size.width / CGFloat(source.width)
                let shown = showCutout ? (preview ?? source) : source
                ScrollView([.horizontal, .vertical]) {
                    ZStack(alignment: .topLeading) {
                        if showCutout { backdrop.color }
                        Image(decorative: shown, scale: 1)
                            .resizable()
                            .interpolation(.high)
                            .frame(width: size.width, height: size.height)

                        dimming(scale: scale)

                        if mode == .crop || splitting {
                            ForEach(Corner.allCases, id: \.self) { corner in
                                handle(corner, scale: scale)
                            }
                        } else {
                            brushSurface(scale: scale)
                        }
                    }
                    .frame(width: size.width, height: size.height)
                    .coordinateSpace(name: "image")
                    // Centers the image when it is smaller than the window.
                    .frame(width: max(size.width, geo.size.width), height: max(size.height, geo.size.height))
                }
            } else if let errorText {
                Text(errorText).foregroundStyle(.red)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ProgressView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
    }

    private func dimming(scale: CGFloat) -> some View {
        Canvas { context, size in
            if splitting {
                for (index, box) in boxes.enumerated() {
                    let rect = CGRect(
                        x: box.minX * scale,
                        y: box.minY * scale,
                        width: box.width * scale,
                        height: box.height * scale
                    )
                    let isSelected = index == selectedBox
                    let color: Color = isSelected ? .yellow : .white
                    context.stroke(Path(rect), with: .color(color), lineWidth: isSelected ? 2.5 : 1.5)
                    context.draw(
                        Text("\(index + 1)").font(.caption.bold()).foregroundColor(color),
                        at: CGPoint(x: rect.minX + 12, y: rect.minY + 12)
                    )
                }
                return
            }
            let rect = CGRect(
                x: cropRect.minX * scale,
                y: cropRect.minY * scale,
                width: cropRect.width * scale,
                height: cropRect.height * scale
            )
            var path = Path(CGRect(origin: .zero, size: size))
            path.addRect(rect)
            context.fill(path, with: .color(.black.opacity(0.5)), style: FillStyle(eoFill: true))
            context.stroke(Path(rect), with: .color(.white), lineWidth: 1.5)
        }
        .allowsHitTesting(false)
    }

    private func handle(_ corner: Corner, scale: CGFloat) -> some View {
        let point = cornerPoint(corner, scale: scale)
        return Circle()
            .fill(.white)
            .overlay(Circle().stroke(.black.opacity(0.6), lineWidth: 1))
            .frame(width: 14, height: 14)
            .frame(width: 32, height: 32)
            .contentShape(Rectangle())
            .position(point)
            .gesture(
                DragGesture(minimumDistance: 0, coordinateSpace: .named("image"))
                    .onChanged { value in
                        moveCorner(corner, to: CGPoint(x: value.location.x / scale, y: value.location.y / scale))
                    }
            )
    }

    private func brushSurface(scale: CGFloat) -> some View {
        Color.clear
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0, coordinateSpace: .named("image"))
                    .onChanged { value in
                        paint(at: CGPoint(x: value.location.x / scale, y: value.location.y / scale), scale: scale)
                    }
                    .onEnded { _ in
                        let stroke = brushMask.endStroke()
                        Diagnostics.log(Diagnostics.ui, "paint stroke: \(stroke.events) events, \(stroke.pixels) pixels, \(String(format: "%.2f", stroke.milliseconds)) ms")
                        refreshPreview()
                    }
            )
    }

    private var controls: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Button("Auto-Detect", action: autoDetect)
                    .disabled(analysis == nil || isWorking)
                Button { zoom = max(1, zoom / 1.5) } label: { Image(systemName: "minus.magnifyingglass") }
                    .help("Zoom out")
                    .disabled(zoom <= 1)
                Slider(value: $zoom, in: 1...8)
                    .frame(width: 140)
                Button { zoom = min(8, zoom * 1.5) } label: { Image(systemName: "plus.magnifyingglass") }
                    .help("Zoom in")
                    .disabled(zoom >= 8)
                Button("Fit") { zoom = 1 }
                    .disabled(zoom == 1)
                Button("Full Image") {
                    guard let source else { return }
                    cropRect = CGRect(x: 0, y: 0, width: source.width, height: source.height)
                    rectIsManual = true
                }
                .disabled(source == nil)
                Spacer()
                Toggle("Cut out background", isOn: Binding(get: { showCutout }, set: { wantsCutout = $0 }))
                    .toggleStyle(.switch)
                    .disabled(analysis?.background == CutoutDetector.Background.none)
                Picker("Backdrop", selection: $backdrop) {
                    ForEach(Backdrop.allCases) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .frame(width: 210)
                .disabled(!showCutout)
            }

            HStack {
                Picker("Tool", selection: $mode) {
                    ForEach(Mode.allCases) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
                .frame(width: 240)
                .disabled(source == nil)

                Text("Brush").font(.callout).foregroundStyle(.secondary)
                Slider(value: $brushRadius, in: 4...120)
                    .frame(width: 180)
                    .disabled(mode == .crop)
                Button("Reset Brushes") {
                    brushMask.clear()
                    maskVersion += 1
                    refreshPreview()
                }
                .disabled(!brushMask.hasStrokes || maskVersion < 0)
            }

            HStack {
                Text("Shadow cutoff").font(.callout).foregroundStyle(.secondary)
                Slider(value: $shadowLevel, in: Double(CutoutDetector.shadowLevelRange.lowerBound)...Double(CutoutDetector.shadowLevelRange.upperBound), step: 1)
                    .frame(width: 260)
                Text("\(Int(shadowLevel))")
                    .font(.callout.monospacedDigit())
                    .foregroundStyle(.secondary)
                Text("Lower removes more gray.")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            }
        }
    }

    // MARK: - Work

    private func load() async {
        let url = job.currentURL
        let image: CGImage? = await Task.detached(priority: .userInitiated) {
            Diagnostics.step("load", Diagnostics.crop) {
                guard let imageSource = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
                // Decode now, on this background thread, so later reads of the image don't decode on the main thread.
                let options: [CFString: Any] = [kCGImageSourceShouldCacheImmediately: true]
                return CGImageSourceCreateImageAtIndex(imageSource, 0, options as CFDictionary)
            }
        }.value
        if let image {
            Diagnostics.log(Diagnostics.crop, "window \(windowID) decoded \(image.width)×\(image.height)")
        }

        guard let image else {
            errorText = "Could not open this image."
            return
        }
        source = image
        cropRect = CGRect(x: 0, y: 0, width: image.width, height: image.height)
        await runAnalysis(image)
    }

    private func scheduleAnalysis() {
        if analysisTask != nil {
            Diagnostics.log(Diagnostics.analysis, "window \(windowID): shadow changed, cancelling the previous request")
        }
        analysisTask?.cancel()
        analysisWork?.cancel()
        analysisTask = Task {
            try? await Task.sleep(for: .milliseconds(250))
            guard !Task.isCancelled, let source else { return }
            await runAnalysis(source)
        }
    }

    private func runAnalysis(_ image: CGImage) async {
        isWorking = true
        statusText = "Finding the subject…"
        let level = Int(shadowLevel)
        let run = Diagnostics.nextRunID()
        // Only one analysis per window: starting this one cancels any still running.
        analysisWork?.cancel()
        analysisRun = run
        Diagnostics.log(Diagnostics.analysis, "window \(windowID) analysis run \(run) started, shadow \(level)")
        let work = Task.detached(priority: .userInitiated) {
            Diagnostics.step("CutoutDetector.analyze", Diagnostics.analysis, "run \(run), \(image.width)×\(image.height)") {
                CutoutDetector.analyze(image, shadowLevel: level)
            }
        }
        analysisWork = work
        let result = await withTaskCancellationHandler {
            await work.value
        } onCancel: {
            work.cancel()
        }
        // Overtaken by a newer run, or cancelled by closing the window: that run owns the status now.
        guard analysisRun == run, !work.isCancelled else {
            Diagnostics.log(Diagnostics.analysis, "analysis run \(run) cancelled")
            return
        }
        isWorking = false
        Diagnostics.log(Diagnostics.analysis, "analysis run \(run) finished: \(result == nil ? "no result" : "ok")")

        guard let result else {
            errorText = "Could not analyze this image."
            return
        }
        analysis = result
        // Brush strokes allocate the per-pixel overrides the first time they're needed (150 MB at 150 MP).
        brushMask.reset(width: result.width, height: result.height)
        if !rectIsManual { cropRect = result.subjectBounds }
        refreshPreview()
        statusText = describe(result.background)
    }

    private func autoDetect() {
        guard let analysis else { return }
        brushMask.clear()
        maskVersion += 1
        cropRect = analysis.subjectBounds
        rectIsManual = false
        refreshPreview()
        statusText = describe(analysis.background)
    }

    // MARK: - Color meter

    /// Average color of the 1px line just inside `side` of the crop, composited over the
    /// backdrop, so it matches what is on screen.
    /// The colour along an edge, or along the row or column `index` when given (a hover before a click).
    private func edgeReading(_ side: Side, at index: Int? = nil) -> EdgeColor? {
        Diagnostics.step("edgeReading", Diagnostics.ui, "\(side.label)") {
            computeEdgeReading(side, at: index)
        }
    }

    private func computeEdgeReading(_ side: Side, at index: Int?) -> EdgeColor? {
        guard let source else { return nil }
        let image = showCutout ? (preview ?? source) : source
        let rect = cropRect.integral
        let line: CGRect
        switch side {
        case .top: line = CGRect(x: rect.minX, y: CGFloat(index ?? Int(rect.minY)), width: rect.width, height: 1)
        case .bottom: line = CGRect(x: rect.minX, y: CGFloat(index ?? Int(rect.maxY) - 1), width: rect.width, height: 1)
        case .left: line = CGRect(x: CGFloat(index ?? Int(rect.minX)), y: rect.minY, width: 1, height: rect.height)
        case .right: line = CGRect(x: CGFloat(index ?? Int(rect.maxX) - 1), y: rect.minY, width: 1, height: rect.height)
        }
        let bounds = CGRect(x: 0, y: 0, width: image.width, height: image.height)
        let clipped = line.intersection(bounds).integral
        guard !clipped.isEmpty else { return nil }
        let backdropRGB = backdrop.rgb
        let key = EdgeReadingKey(
            x: Int(clipped.minX), y: Int(clipped.minY), width: Int(clipped.width), height: Int(clipped.height),
            backdropR: backdropRGB.r, backdropG: backdropRGB.g, backdropB: backdropRGB.b
        )
        return edgeReadingCache.value(for: image, key: key) {
            Self.averageColor(of: image, in: clipped, backdrop: backdropRGB)
        }
    }

    /// The average colour of `rect` in `image`, with the backdrop showing through any transparency.
    private static func averageColor(of image: CGImage, in rect: CGRect, backdrop backdropRGB: (r: Int, g: Int, b: Int)) -> EdgeColor? {
        guard let strip = image.cropping(to: rect) else { return nil }
        let width = strip.width
        let height = strip.height
        var bytes = [UInt8](repeating: 0, count: width * height * 4)
        let drawn = bytes.withUnsafeMutableBytes { raw -> Bool in
            guard let context = CGContext(
                data: raw.baseAddress,
                width: width,
                height: height,
                bitsPerComponent: 8,
                bytesPerRow: width * 4,
                space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ) else { return false }
            context.draw(strip, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        guard drawn else { return nil }

        var sums = (r: 0, g: 0, b: 0)
        let count = width * height
        for i in 0..<count {
            let o = i * 4
            // Premultiplied color plus the backdrop showing through the transparent part.
            let showing = 255 - Int(bytes[o + 3])
            sums.r += Int(bytes[o]) + backdropRGB.r * showing / 255
            sums.g += Int(bytes[o + 1]) + backdropRGB.g * showing / 255
            sums.b += Int(bytes[o + 2]) + backdropRGB.b * showing / 255
        }
        return EdgeColor(r: sums.r / count, g: sums.g / count, b: sums.b / count)
    }

    /// Name of the closest color in BSSBrand or the backdrop choices. Exact-ish matches
    /// (within 12 RGB units) get the plain name; anything else reports the nearest one.
    private func colorName(r: Int, g: Int, b: Int) -> String? {
        var candidates: [(name: String, hex: UInt32)] = BSSBrand.namedHex
        for option in Backdrop.allCases {
            let c = option.rgb
            candidates.append(("Backdrop \(option.rawValue)", UInt32(c.r) << 16 | UInt32(c.g) << 8 | UInt32(c.b)))
        }
        let nearest = candidates.map { entry -> (name: String, distance: Double) in
            let er = Int((entry.hex >> 16) & 0xFF)
            let eg = Int((entry.hex >> 8) & 0xFF)
            let eb = Int(entry.hex & 0xFF)
            let dr = Double(r - er), dg = Double(g - eg), db = Double(b - eb)
            return (entry.name, (dr * dr + dg * dg + db * db).squareRoot())
        }.min { $0.distance < $1.distance }
        guard let nearest else { return nil }
        return nearest.distance <= 12
            ? "Named: \(nearest.name)"
            : "Nearest named: \(nearest.name) (off by \(Int(nearest.distance.rounded())))"
    }

    private func edgeMeter(_ side: Side, at index: Int? = nil) -> some View {
        let reading = edgeReading(side, at: index)
        return HStack(spacing: 10) {
            RoundedRectangle(cornerRadius: 6)
                .fill(reading.map { Color(red: Double($0.r) / 255, green: Double($0.g) / 255, blue: Double($0.b) / 255) } ?? Color.clear)
                .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.gray.opacity(0.5), lineWidth: 1))
                .frame(width: 46, height: 32)
            VStack(alignment: .leading, spacing: 2) {
                Text(index.map { "\(side.label) edge -> \(side == .top || side == .bottom ? "row" : "column") \($0)" }
                     ?? "\(side.label) edge")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                if let reading {
                    Text("R \(reading.r)  G \(reading.g)  B \(reading.b)")
                        .font(.callout.monospacedDigit())
                    Text(String(format: "#%02X%02X%02X", reading.r, reading.g, reading.b))
                        .font(.caption.monospaced())
                        .foregroundStyle(.secondary)
                    if let name = colorName(r: reading.r, g: reading.g, b: reading.b) {
                        Text(name)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                } else {
                    Text("No pixels on this edge")
                        .font(.caption)
                }
            }
        }
    }

    // MARK: - Save routing

    private var saveTitle: String {
        splitting && boxes.count > 1 ? "Save \(boxes.count) Copies" : "Save Copy"
    }

    private func performSave() {
        if splitting && boxes.count > 1 {
            saveAll()
        } else {
            save()
        }
    }

    // MARK: - Split helpers

    private func proposeBoxes() -> [CGRect] {
        guard let source else { return [] }
        return PosterSplitter.propose(source)
    }

    private func reproposeBoxes() {
        boxes = proposeBoxes()
        selectBox(0)
    }

    private func selectBox(_ index: Int) {
        guard boxes.indices.contains(index) else { return }
        selectedBox = index
        cropRect = boxes[index]
        rectIsManual = true
    }

    private func addBox() {
        guard let source else { return }
        let width = CGFloat(source.width) * 0.3
        let height = CGFloat(source.height) * 0.3
        boxes.append(CGRect(
            x: (CGFloat(source.width) - width) / 2,
            y: (CGFloat(source.height) - height) / 2,
            width: width,
            height: height
        ))
        selectBox(boxes.count - 1)
    }

    private func deleteBox() {
        guard boxes.indices.contains(selectedBox) else { return }
        boxes.remove(at: selectedBox)
        selectBox(min(selectedBox, boxes.count - 1))
    }

    private func saveAll() {
        guard let analysis, let source, !boxes.isEmpty else { return }
        let bounds = CGRect(x: 0, y: 0, width: source.width, height: source.height)
        // Next to the original, or the folder chosen in Settings.
        let directory: URL
        do {
            directory = try CropWriter.directory(for: job.currentURL)
        } catch {
            errorText = error.localizedDescription
            return
        }
        let stem = URL(fileURLWithPath: job.originalName).deletingPathExtension().lastPathComponent
            + (showCutout ? "-cutout" : "-crop")

        let rects = boxes.map { $0.integral.intersection(bounds) }.enumerated().filter { $0.element.width >= 1 && $0.element.height >= 1 }
        guard !rects.isEmpty else {
            errorText = "No box has a valid area."
            return
        }

        // The format from Settings; the file names (and extensions) are settled as each one is written.
        let format = CropWriter.format
        isWorking = true
        errorText = nil
        statusText = "Saving…"
        let makeBase = saveBase(analysis: analysis, source: source)
        Task {
            let base = await makeBase()
            var outputs: [(image: CGImage, stem: String)] = []
            for (index, rect) in rects {
                if let cropped = base.cropping(to: rect) { outputs.append((cropped, "\(stem)-\(index + 1)")) }
            }
            let toWrite = outputs
            statusText = format.optimizes ? "Optimizing \(toWrite.count) images…" : "Saving \(toWrite.count) images…"
            let written = await Task.detached(priority: .userInitiated) {
                Diagnostics.step("save write", Diagnostics.ui, "\(toWrite.count) images") {
                    CropWriter.write(toWrite, into: directory, format: format).compactMap { $0 }
                }
            }.value
            isWorking = false
            for url in written { onSaved(url) }
            if !toWrite.isEmpty, written.count == toWrite.count {
                close()
            } else {
                errorText = "Saved \(written.count) of \(rects.count) images."
            }
        }
    }

    /// Rebuilds the cutout preview off the main thread. The current preview stays on screen until the new one is
    /// ready, and a result is dropped if a newer request has started since.
    private func refreshPreview() {
        guard let analysis, let source else {
            preview = nil
            return
        }
        previewGeneration += 1
        let generation = previewGeneration
        let snapshot = brushMask.snapshot
        let builtAt = maskVersion
        isUpdatingPreview = true
        Task {
            let image = await Task.detached(priority: .userInitiated) {
                Diagnostics.step("cutout(overrides:)", Diagnostics.ui, "off the main thread, \(analysis.width)×\(analysis.height)") {
                    analysis.cutout(from: source, overrides: snapshot)
                }
            }.value
            guard generation == previewGeneration else { return }
            preview = image
            previewMaskVersion = builtAt
            isUpdatingPreview = false
        }
    }

    /// The image to crop for saving: the cutout when "Cut out background" is on, else the source. Reuses the preview
    /// when it is the latest one and the brush hasn't changed since; otherwise builds the cutout on a background
    /// thread. Never runs the per-pixel work on the main thread.
    private func saveBase(analysis: CutoutDetector.Analysis, source: CGImage) -> () async -> CGImage {
        guard showCutout else { return { source } }
        if !isUpdatingPreview, previewMaskVersion == maskVersion, let preview {
            Diagnostics.log(Diagnostics.ui, "save: reusing the preview")
            return { preview }
        }
        let snapshot = brushMask.snapshot
        return {
            await Task.detached(priority: .userInitiated) {
                Diagnostics.step("save cutout", Diagnostics.ui, "\(analysis.width)×\(analysis.height)") {
                    analysis.cutout(from: source, overrides: snapshot) ?? source
                }
            }.value
        }
    }

    private func moveCorner(_ corner: Corner, to dragged: CGPoint) {
        guard let source else { return }
        // Whole pixels only: an edge between pixels would be truncated by ManualInsets and drift by a pixel.
        let point = CGPoint(x: dragged.x.rounded(), y: dragged.y.rounded())
        let minSize = CGFloat(ManualInsets.minimumSize)
        let width = CGFloat(source.width)
        let height = CGFloat(source.height)
        var x0 = cropRect.minX, x1 = cropRect.maxX
        var y0 = cropRect.minY, y1 = cropRect.maxY

        switch corner {
        case .topLeft:
            x0 = min(max(point.x, 0), x1 - minSize)
            y0 = min(max(point.y, 0), y1 - minSize)
        case .topRight:
            x1 = max(min(point.x, width), x0 + minSize)
            y0 = min(max(point.y, 0), y1 - minSize)
        case .bottomLeft:
            x0 = min(max(point.x, 0), x1 - minSize)
            y1 = max(min(point.y, height), y0 + minSize)
        case .bottomRight:
            x1 = max(min(point.x, width), x0 + minSize)
            y1 = max(min(point.y, height), y0 + minSize)
        }
        cropRect = CGRect(x: x0, y: y0, width: x1 - x0, height: y1 - y0)
        rectIsManual = true
    }

    /// One drag event. Writes only the brush's own pixels into the mask; the full-size cutout is rebuilt when the
    /// stroke ends, not while it moves.
    private func paint(at point: CGPoint, scale: CGFloat) {
        guard let analysis else { return }
        if brushMask.width != analysis.width || brushMask.height != analysis.height {
            brushMask.reset(width: analysis.width, height: analysis.height)
        }
        let signpostID = Diagnostics.signposter.makeSignpostID()
        let interval = Diagnostics.signposter.beginInterval("brush drag event", id: signpostID)
        brushMask.paint(
            x: point.x, y: point.y,
            radius: CGFloat(brushRadius) / scale,
            value: mode == .restore ? 1 : 2
        )
        Diagnostics.signposter.endInterval("brush drag event", interval)
        maskVersion += 1
    }

    private func save() {
        guard let analysis, let source else { return }
        let bounds = CGRect(x: 0, y: 0, width: source.width, height: source.height)
        let rect = cropRect.integral.intersection(bounds)
        guard rect.width >= 1, rect.height >= 1 else {
            errorText = "The crop area is empty."
            return
        }

        // Next to the original, or the folder chosen in Settings.
        let directory: URL
        do {
            directory = try CropWriter.directory(for: job.currentURL)
        } catch {
            errorText = error.localizedDescription
            return
        }
        let stem = URL(fileURLWithPath: job.originalName).deletingPathExtension().lastPathComponent
            + (showCutout ? "-cutout" : "-crop")

        // The format from Settings; the name (and extension) is settled when the file is written.
        let format = CropWriter.format
        isWorking = true
        errorText = nil
        statusText = "Saving…"
        let makeBase = saveBase(analysis: analysis, source: source)
        Task {
            let base = await makeBase()
            guard let cropped = base.cropping(to: rect) else {
                isWorking = false
                errorText = "Could not crop this image."
                return
            }
            statusText = format.optimizes ? "Optimizing…" : "Saving…"
            let written = await Task.detached(priority: .userInitiated) {
                Diagnostics.step("save write", Diagnostics.ui, "1 image") {
                    CropWriter.write([(cropped, stem)], into: directory, format: format).first ?? nil
                }
            }.value
            isWorking = false
            if let destination = written {
                onSaved(destination)
                close()
            } else {
                errorText = "Could not save the copy."
            }
        }
    }

    // MARK: - Sidebar: suggestions and edge controls

    private var sidebar: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                GroupBox("Split sheet") {
                    VStack(alignment: .leading, spacing: 8) {
                        Toggle("Split into separate images", isOn: $splitting)
                            .disabled(source == nil)
                        if splitting {
                            Text("Adjust each numbered box, then save them all.")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            HStack {
                                ForEach(boxes.indices, id: \.self) { index in
                                    Button("\(index + 1)") { selectBox(index) }
                                        .buttonStyle(.borderedProminent)
                                        .tint(index == selectedBox ? .accentColor : .gray)
                                        .controlSize(.small)
                                }
                            }
                            HStack {
                                Button("Re-propose", action: reproposeBoxes)
                                Button("Add Box", action: addBox)
                                Button("Delete Box", action: deleteBox).disabled(boxes.isEmpty)
                            }
                            .controlSize(.small)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }

                GroupBox("Suggested trims") {
                    VStack(alignment: .leading, spacing: 8) {
                        if ImageMagick.locate() != nil {
                            Picker("Background", selection: $trimBackground) {
                                ForEach(TrimBackground.allCases) { Text($0.rawValue).tag($0) }
                            }
                            .pickerStyle(.segmented)
                            .labelsHidden()
                            .help("Auto reads the corner pixels. If nothing trims, force White or Black.")

                            HStack {
                                Button(isSuggesting ? "Scanning…" : "Find Trims", action: findSuggestions)
                                    .disabled(source == nil || isSuggesting)
                                if isSuggesting {
                                    Button("Stop") { trimWork?.cancel() }
                                }
                            }

                            ForEach(suggestions) { suggestion in
                                Button { apply(suggestion) } label: { suggestionCard(suggestion) }
                                    .buttonStyle(.plain)
                            }
                        } else {
                            Text("Fuzz-trim suggestions need ImageMagick. Install it with:")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            Text("brew install imagemagick")
                                .font(.caption.monospaced())
                                .textSelection(.enabled)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }

                GroupBox("Edges") {
                    VStack(alignment: .leading, spacing: 10) {
                        // While the cursor is over an edge preview, the meter shows the row or column a click would move
                        // the edge to; otherwise the edge adjusted last.
                        EdgeMeterSlot(
                            hover: hoverModel,
                            meter: { side, index in edgeMeter(side, at: index) },
                            fallback: Group {
                                if let lastEdge {
                                    edgeMeter(lastEdge)
                                } else {
                                    Text("Adjust an edge to read its color.")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                        )
                        if let source {
                            let rect = cropRect
                            loupeGrid(image: showCutout ? (preview ?? source) : source, rect: rect)
                            HStack {
                                Text("Zoom").font(.caption)
                                Slider(value: $loupeZoom, in: 2...16, step: 1)
                                Text("\(Int(loupeZoom))×").font(.caption).monospacedDigit()
                            }
                        }
                        Picker("Step", selection: $edgeStep) {
                            ForEach([1, 5, 10, 25], id: \.self) { Text("\($0) px").tag($0) }
                        }
                        .pickerStyle(.segmented)
                        .labelsHidden()

                        insetRow("Top", .top)
                        insetRow("Bottom", .bottom)
                        insetRow("Left", .left)
                        insetRow("Right", .right)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .disabled(source == nil)
            }
            .padding(.trailing, 4)
        }
    }

    private func suggestionCard(_ suggestion: TrimSuggestion) -> some View {
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Fuzz \(suggestion.fuzz)%").font(.callout.weight(.semibold))
                Text("\(Int(suggestion.size.width)) × \(Int(suggestion.size.height))")
                    .font(.caption)
                    .monospacedDigit()
                Text(String(format: "Removes up to %.0f%%", suggestion.removedPercent))
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            switch suggestion.danger {
            case .none: EmptyView()
            case .warning:
                Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.yellow)
                    .help("Removes more than 25% — check the result")
            case .severe:
                Image(systemName: "exclamationmark.octagon.fill").foregroundStyle(.red)
                    .help("Removes more than 40% — likely eating into the image")
            }
        }
        .padding(8)
        .background(.background, in: RoundedRectangle(cornerRadius: 8))
        .overlay {
            RoundedRectangle(cornerRadius: 8)
                .stroke(Color.gray.opacity(0.3), lineWidth: 1)
        }
        .contentShape(RoundedRectangle(cornerRadius: 8))
    }

    /// White behind the cutout, so semi-transparent edges show as a shadow against white.
    private var loupeBackdrop: Color { showCutout ? backdrop.color : .black }

    /// One edge preview, wired to move the edges in `sides`.
    private func loupe(_ title: String, _ sides: [Side], at corner: CGPoint, image: CGImage) -> some View {
        CornerLoupeView(
            title: title,
            image: image,
            corner: corner,
            zoom: loupeZoom,
            backdrop: loupeBackdrop,
            sides: sides,
            onHover: { pixel in
                let next = pixel.map { LoupeHover(sides: sides, pixel: $0) }
                if next != hoverModel.current { hoverModel.current = next }
            },
            onClick: { pixel in clickEdges(sides, at: pixel) }
        )
    }

    /// Moves each edge in `sides` onto the clicked pixel, through the same path as the edge controls.
    private func clickEdges(_ sides: [Side], at pixel: ImagePixel) {
        guard let source else { return }
        let size = CGSize(width: source.width, height: source.height)
        for side in sides {
            setInset(side, to: LoupeClick.inset(for: side, pixel: pixel, imageSize: size))
        }
    }

    private func loupeGrid(image: CGImage, rect: CGRect) -> some View {
        Grid(horizontalSpacing: 6, verticalSpacing: 6) {
            GridRow {
                loupe("Top Left", [.top, .left], at: CGPoint(x: rect.minX, y: rect.minY), image: image)
                loupe("Top", [.top], at: CGPoint(x: rect.midX, y: rect.minY), image: image)
                loupe("Top Right", [.top, .right], at: CGPoint(x: rect.maxX, y: rect.minY), image: image)
            }
            GridRow {
                loupe("Left", [.left], at: CGPoint(x: rect.minX, y: rect.midY), image: image)
                Color.clear.gridCellUnsizedAxes([.horizontal, .vertical])
                loupe("Right", [.right], at: CGPoint(x: rect.maxX, y: rect.midY), image: image)
            }
            GridRow {
                loupe("Bottom Left", [.bottom, .left], at: CGPoint(x: rect.minX, y: rect.maxY), image: image)
                loupe("Bottom", [.bottom], at: CGPoint(x: rect.midX, y: rect.maxY), image: image)
                loupe("Bottom Right", [.bottom, .right], at: CGPoint(x: rect.maxX, y: rect.maxY), image: image)
            }
        }
    }

    private func insetRow(_ label: String, _ side: Side) -> some View {
        HStack(spacing: 6) {
            Text(label)
                .font(.callout)
                .frame(width: 52, alignment: .leading)
            Button { adjust(side, by: -edgeStep) } label: { Image(systemName: "minus") }
            TextField("", value: Binding(
                get: { insetValue(side) },
                set: { setInset(side, to: $0) }
            ), format: .number)
                .textFieldStyle(.roundedBorder)
                .multilineTextAlignment(.center)
                .monospacedDigit()
                .frame(width: 60)
            Button { adjust(side, by: edgeStep) } label: { Image(systemName: "plus") }
        }
        .buttonRepeatBehavior(.enabled)
    }

    private var currentInsets: ManualInsets? {
        guard let source else { return nil }
        return ManualInsets(rect: cropRect, imageSize: CGSize(width: source.width, height: source.height))
    }

    private func insetValue(_ side: Side) -> Int {
        currentInsets?[side] ?? 0
    }

    private func setInset(_ side: Side, to value: Int) {
        guard let source, var insets = currentInsets else { return }
        let size = CGSize(width: source.width, height: source.height)
        insets.set(side, to: value, in: size)
        cropRect = insets.cropRect(in: size)
        rectIsManual = true
        lastEdge = side
    }

    private func adjust(_ side: Side, by delta: Int) {
        setInset(side, to: max(0, insetValue(side) + delta))
    }

    private func apply(_ suggestion: TrimSuggestion) {
        cropRect = suggestion.cropRect
        rectIsManual = true
        statusText = "Using the fuzz \(suggestion.fuzz)% trim."
    }

    private func findSuggestions() {
        guard let magickPath = ImageMagick.locate() else { return }
        let url = job.currentURL
        let background = trimBackground
        let workDirectory = FileManager.default.temporaryDirectory
            .appendingPathComponent("BestImage-trim-\(UUID().uuidString)", isDirectory: true)
        isSuggesting = true
        errorText = nil
        statusText = "Scanning fuzz levels…"

        Task {
            defer { try? FileManager.default.removeItem(at: workDirectory) }
            do {
                let work = Task.detached(priority: .userInitiated) {
                    try FileManager.default.createDirectory(at: workDirectory, withIntermediateDirectories: true)
                    return try await TrimSuggester.suggestions(
                        for: url,
                        background: background,
                        magickPath: magickPath,
                        workDirectory: workDirectory,
                        progress: { fuzz, index, total in
                            Task { @MainActor in statusText = "Fuzz \(fuzz)% (\(index) of \(total))" }
                        }
                    )
                }
                trimWork = work
                let found = try await withTaskCancellationHandler {
                    try await work.value
                } onCancel: {
                    work.cancel()
                }
                suggestions = found
                statusText = found.isEmpty
                    ? "No trims found. Try another background."
                    : "\(found.count) trim suggestion\(found.count == 1 ? "" : "s"). Click one to use it."
            } catch is CancellationError {
                statusText = "Find Trims stopped."
            } catch {
                errorText = error.localizedDescription
            }
            isSuggesting = false
        }
    }

    // MARK: - Helpers

    private func fittedSize(_ image: CGImage, in container: CGSize) -> CGSize {
        let imageWidth = CGFloat(max(image.width, 1))
        let imageHeight = CGFloat(max(image.height, 1))
        let scale = min(container.width / imageWidth, container.height / imageHeight)
        return CGSize(width: imageWidth * scale, height: imageHeight * scale)
    }

    private func cornerPoint(_ corner: Corner, scale: CGFloat) -> CGPoint {
        let x = (corner == .topLeft || corner == .bottomLeft ? cropRect.minX : cropRect.maxX) * scale
        let y = (corner == .topLeft || corner == .topRight ? cropRect.minY : cropRect.maxY) * scale
        return CGPoint(x: x, y: y)
    }

    private func describe(_ background: CutoutDetector.Background) -> String {
        switch background {
        case .transparent: "Transparent background found. Cutout ready."
        case .white: "White background found. Cutout ready."
        case .none: "No transparent or white edge found, so only cropping is available."
        }
    }

}


/// Magnified patch of the image centered on one crop corner, with a crosshair on the
/// exact edge pixel. Ported from BorderTrim.
/// One edge preview: a zoomed patch of the image centred on the crop line (the red crosshair). Hovering shows the
/// pixel under the cursor and clicking moves the edges in `sides` onto it. An edge pane moves one edge; a corner
/// pane moves both of its edges.
struct CornerLoupeView: View {
    let title: String
    let image: CGImage
    let corner: CGPoint
    let zoom: CGFloat
    var backdrop: Color = .black
    var sides: [ManualInsets.Side] = []
    /// The pixel under the cursor, or nil when the cursor leaves the pane or is off the image.
    var onHover: (ImagePixel?) -> Void = { _ in }
    var onClick: (ImagePixel) -> Void = { _ in }

    @State private var hoverPoint: CGPoint?
    /// Patches already cut for this image, so a redraw (a hover, say) doesn't crop the image again.
    @State private var patchCache = ImageResultCache<LoupePatchKey, LoupePatch?>(limit: 24)

    private let paneHeight: CGFloat = 86

    var body: some View {
        VStack(spacing: 2) {
            Text(title)
                .font(.caption2)
                .foregroundStyle(.secondary)
            GeometryReader { proxy in
                let paneSize = proxy.size
                ZStack {
                    if let patch = cachedPatch(paneSize: paneSize) {
                        Image(decorative: patch.image, scale: 1)
                            .resizable()
                            .interpolation(.none)
                            .frame(width: CGFloat(patch.image.width) * zoom,
                                   height: CGFloat(patch.image.height) * zoom)
                            .offset(x: patch.offset.x, y: patch.offset.y)
                    }
                    if let hoverPoint, let pixel = pixel(at: hoverPoint, paneSize: paneSize) {
                        hoverHighlight(pixel, paneSize: paneSize)
                    }
                    Path { p in
                        p.move(to: CGPoint(x: paneSize.width / 2, y: 0))
                        p.addLine(to: CGPoint(x: paneSize.width / 2, y: paneSize.height))
                        p.move(to: CGPoint(x: 0, y: paneSize.height / 2))
                        p.addLine(to: CGPoint(x: paneSize.width, y: paneSize.height / 2))
                    }
                    .stroke(Color.red.opacity(0.8), lineWidth: 1)
                }
                .frame(width: paneSize.width, height: paneSize.height)
                .clipped()
                .contentShape(Rectangle())
                .onContinuousHover { phase in
                    switch phase {
                    case .active(let point):
                        NSCursor.crosshair.set()
                        hoverPoint = point
                        onHover(pixel(at: point, paneSize: paneSize))
                    case .ended:
                        NSCursor.arrow.set()
                        hoverPoint = nil
                        onHover(nil)
                    }
                }
                .gesture(SpatialTapGesture().onEnded { value in
                    if let pixel = pixel(at: value.location, paneSize: paneSize) { onClick(pixel) }
                })
                .help(hoverPoint.flatMap { point in pixel(at: point, paneSize: paneSize) }.map(clickHelp) ?? "")
            }
            .frame(height: paneHeight)
            .background(backdrop)
            .clipShape(RoundedRectangle(cornerRadius: 6))
        }
    }

    /// The image pixel under `point`, or nil if it's outside the image.
    private func pixel(at point: CGPoint, paneSize: CGSize) -> ImagePixel? {
        let pixel = LoupeClick.pixel(at: point, paneSize: paneSize, zoom: zoom, edge: corner)
        guard pixel.x >= 0, pixel.y >= 0, pixel.x < image.width, pixel.y < image.height else { return nil }
        return pixel
    }

    /// A thin band over the row (for top and bottom) or column (for left and right) under the cursor.
    @ViewBuilder
    private func hoverHighlight(_ pixel: ImagePixel, paneSize: CGSize) -> some View {
        if sides.contains(.top) || sides.contains(.bottom) {
            Rectangle()
                .fill(Color.yellow.opacity(0.35))
                .frame(width: paneSize.width, height: zoom)
                .position(x: paneSize.width / 2,
                          y: paneSize.height / 2 + (CGFloat(pixel.y) + 0.5 - corner.y) * zoom)
        }
        if sides.contains(.left) || sides.contains(.right) {
            Rectangle()
                .fill(Color.yellow.opacity(0.35))
                .frame(width: zoom, height: paneSize.height)
                .position(x: paneSize.width / 2 + (CGFloat(pixel.x) + 0.5 - corner.x) * zoom,
                          y: paneSize.height / 2)
        }
    }

    /// "Click to move the top edge to row 412", or both edges of a corner.
    private func clickHelp(_ pixel: ImagePixel) -> String {
        let names = sides.map { $0.label.lowercased() }.joined(separator: " and ")
        let edge = sides.count == 1 ? "edge" : "edges"
        var targets: [String] = []
        if sides.contains(.top) || sides.contains(.bottom) { targets.append("row \(pixel.y)") }
        if sides.contains(.left) || sides.contains(.right) { targets.append("column \(pixel.x)") }
        return "Click to move the \(names) \(edge) to \(targets.joined(separator: " and "))"
    }

    private func cachedPatch(paneSize: CGSize) -> LoupePatch? {
        let key = LoupePatchKey(cornerX: corner.x, cornerY: corner.y, zoom: zoom, paneWidth: paneSize.width, paneHeight: paneSize.height)
        return patchCache.value(for: image, key: key) {
            Diagnostics.step("makePatch", Diagnostics.ui, "pane \(title)") { makePatch(paneSize: paneSize) }
        }
    }

    private func makePatch(paneSize: CGSize) -> LoupePatch? {
        let radiusX = ceil(paneSize.width / 2 / zoom) + 1
        let radiusY = ceil(paneSize.height / 2 / zoom) + 1
        let bounds = CGRect(x: 0, y: 0, width: image.width, height: image.height)
        let rect = CGRect(
            x: corner.x - radiusX,
            y: corner.y - radiusY,
            width: radiusX * 2,
            height: radiusY * 2
        ).intersection(bounds).integral
        guard !rect.isEmpty, let patch = image.cropping(to: rect) else { return nil }

        let cornerInPatch = CGPoint(x: (corner.x - rect.minX) * zoom, y: (corner.y - rect.minY) * zoom)
        let patchCenter = CGPoint(x: CGFloat(patch.width) * zoom / 2, y: CGFloat(patch.height) * zoom / 2)
        return LoupePatch(image: patch, offset: CGPoint(x: patchCenter.x - cornerInPatch.x, y: patchCenter.y - cornerInPatch.y))
    }
}

private extension ManualInsets.Side {
    var label: String {
        switch self {
        case .top: "Top"
        case .bottom: "Bottom"
        case .left: "Left"
        case .right: "Right"
        }
    }
}

/// One edge preview under the cursor: the edges a click there would move, and the pixel it would move them to.
struct LoupeHover: Equatable {
    var sides: [ManualInsets.Side]
    var pixel: ImagePixel
}

/// Observable so only the views that read `current` redraw when the cursor moves.
@Observable
final class LoupeHoverModel {
    var current: LoupeHover?
}

/// An average colour read along an edge.
struct EdgeColor: Hashable {
    let r: Int
    let g: Int
    let b: Int
}

/// What identifies an edge reading for one image: the strip read and the backdrop behind any transparency.
struct EdgeReadingKey: Hashable {
    let x: Int
    let y: Int
    let width: Int
    let height: Int
    let backdropR: Int
    let backdropG: Int
    let backdropB: Int
}

/// Shows the meter for the hovered edge preview, or `fallback` when the cursor isn't over one. This view alone reads
/// the hover model, so a hover redraws it and nothing else.
private struct EdgeMeterSlot<Meter: View, Fallback: View>: View {
    let hover: LoupeHoverModel
    let meter: (ManualInsets.Side, Int?) -> Meter
    let fallback: Fallback

    var body: some View {
        if let hovered = hover.current {
            ForEach(hovered.sides, id: \.self) { side in
                meter(side, side == .top || side == .bottom ? hovered.pixel.y : hovered.pixel.x)
            }
        } else {
            fallback
        }
    }
}

/// A zoomed piece of the image for an edge preview, and where to place it so the crop line is at the pane's centre.
struct LoupePatch {
    let image: CGImage
    let offset: CGPoint
}

/// What identifies a patch for one image.
struct LoupePatchKey: Hashable {
    let cornerX: CGFloat
    let cornerY: CGFloat
    let zoom: CGFloat
    let paneWidth: CGFloat
    let paneHeight: CGFloat
}
