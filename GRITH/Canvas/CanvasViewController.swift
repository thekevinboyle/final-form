import UIKit
import SwiftUI
import Combine

class CanvasViewController: UIViewController {

    private var metalCanvas: MetalCanvas!
    let document = GRITHDocument()
    private let freezeStore = FreezeStore()
    private var cancellables = Set<AnyCancellable>()
    private var selectedColorIndex: Int = 0

    // UI panels
    private var paletteHosting: UIHostingController<PaletteBarView>?
    private var layerPanelHosting: UIHostingController<LayerStackView>?
    private var mixingBoardHosting: UIHostingController<MixingBoardView>?
    private var freezeButtonHosting: UIHostingController<AnyView>?
    private var galleryHosting: UIHostingController<AnyView>?
    private var layerPanelVisible = false
    private var mixingBoardVisible = false
    private var galleryVisible = false
    @Published private var snapshotCount = 0

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black

        metalCanvas = MetalCanvas(frame: view.bounds, document: document)
        metalCanvas.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.addSubview(metalCanvas)

        setupPaletteBar()
        setupLayerPanel()
        setupMixingBoard()
        setupFreezeButton()
        setupGestures()
        updateStrokeColor()

        document.$activeLayerIndex
            .sink { [weak self] _ in self?.updateStrokeColor() }
            .store(in: &cancellables)

        // Auto-save on background
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(appWillResignActive),
            name: UIApplication.willResignActiveNotification,
            object: nil
        )

        // Auto-load on launch
        loadDocument()
    }

    // MARK: - Palette Bar

    private func setupPaletteBar() {
        let binding = Binding<Int>(
            get: { self.selectedColorIndex },
            set: {
                self.selectedColorIndex = $0
                self.updateStrokeColor()
            }
        )
        let paletteView = PaletteBarView(palette: document.activePalette, selectedColorIndex: binding)
        let hosting = UIHostingController(rootView: paletteView)
        hosting.view.backgroundColor = .clear

        addChild(hosting)
        view.addSubview(hosting.view)
        hosting.didMove(toParent: self)
        hosting.view.translatesAutoresizingMaskIntoConstraints = false

        NSLayoutConstraint.activate([
            hosting.view.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor),
            hosting.view.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            hosting.view.heightAnchor.constraint(equalToConstant: 56),
        ])

        paletteHosting = hosting
    }

    // MARK: - Layer Panel (left edge)

    private func setupLayerPanel() {
        let layerView = LayerStackView(document: document)
        let hosting = UIHostingController(rootView: layerView)
        hosting.view.backgroundColor = .clear

        addChild(hosting)
        view.addSubview(hosting.view)
        hosting.didMove(toParent: self)
        hosting.view.translatesAutoresizingMaskIntoConstraints = false

        NSLayoutConstraint.activate([
            hosting.view.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: -160),
            hosting.view.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            hosting.view.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor),
            hosting.view.widthAnchor.constraint(equalToConstant: 160),
        ])

        layerPanelHosting = hosting
    }

    private func toggleLayerPanel() {
        layerPanelVisible.toggle()
        guard let panel = layerPanelHosting?.view else { return }

        UIView.animate(withDuration: 0.25) {
            panel.transform = self.layerPanelVisible
                ? CGAffineTransform(translationX: 160, y: 0)
                : .identity
        }
    }

    // MARK: - Mixing Board (right edge)

    private func setupMixingBoard() {
        let boardView = MixingBoardView(document: document)
        let hosting = UIHostingController(rootView: boardView)
        hosting.view.backgroundColor = .clear

        addChild(hosting)
        view.addSubview(hosting.view)
        hosting.didMove(toParent: self)
        hosting.view.translatesAutoresizingMaskIntoConstraints = false

        NSLayoutConstraint.activate([
            hosting.view.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: 180),
            hosting.view.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            hosting.view.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor),
            hosting.view.widthAnchor.constraint(equalToConstant: 180),
        ])

        mixingBoardHosting = hosting
    }

    private func toggleMixingBoard() {
        mixingBoardVisible.toggle()
        guard let panel = mixingBoardHosting?.view else { return }

        UIView.animate(withDuration: 0.25) {
            panel.transform = self.mixingBoardVisible
                ? CGAffineTransform(translationX: -180, y: 0)
                : .identity
        }
    }

    // MARK: - Freeze Button (top right)

    private func setupFreezeButton() {
        let freezeView = FreezeButton(
            snapshotCount: snapshotCount,
            onFreeze: { [weak self] in self?.performFreeze() },
            onShowGallery: { [weak self] in self?.toggleGallery() }
        )

        let hosting = UIHostingController(rootView: AnyView(freezeView))
        hosting.view.backgroundColor = .clear

        addChild(hosting)
        view.addSubview(hosting.view)
        hosting.didMove(toParent: self)
        hosting.view.translatesAutoresizingMaskIntoConstraints = false

        NSLayoutConstraint.activate([
            hosting.view.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 8),
            hosting.view.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -12),
        ])

        freezeButtonHosting = hosting
    }

    private func updateFreezeButton() {
        snapshotCount = freezeStore.snapshots.count
        let freezeView = FreezeButton(
            snapshotCount: snapshotCount,
            onFreeze: { [weak self] in self?.performFreeze() },
            onShowGallery: { [weak self] in self?.toggleGallery() }
        )
        freezeButtonHosting?.rootView = AnyView(freezeView)
    }

    private func performFreeze() {
        guard let composite = metalCanvas.renderComposite() else { return }
        freezeStore.freeze(
            compositeTexture: composite,
            textureManager: metalCanvas.textureManager,
            commandQueue: metalCanvas.commandQueue
        )
        updateFreezeButton()
    }

    // MARK: - Gallery

    private func toggleGallery() {
        if galleryVisible {
            galleryHosting?.view.removeFromSuperview()
            galleryHosting?.removeFromParent()
            galleryHosting = nil
            galleryVisible = false
            return
        }

        let galleryView = SnapshotGalleryView(
            snapshots: freezeStore.snapshots,
            onExport: { [weak self] snapshot in self?.exportSnapshot(snapshot) },
            onDismiss: { [weak self] in self?.toggleGallery() }
        )

        let hosting = UIHostingController(rootView: AnyView(galleryView))
        hosting.view.backgroundColor = .clear

        addChild(hosting)
        view.addSubview(hosting.view)
        hosting.didMove(toParent: self)
        hosting.view.translatesAutoresizingMaskIntoConstraints = false

        NSLayoutConstraint.activate([
            hosting.view.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -60),
            hosting.view.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            hosting.view.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),
            hosting.view.heightAnchor.constraint(equalToConstant: 180),
        ])

        galleryHosting = hosting
        galleryVisible = true
    }

    private func exportSnapshot(_ snapshot: FrozenSnapshot) {
        guard let pngData = PNGExporter.export(
            pixelData: snapshot.pixelData,
            width: snapshot.width,
            height: snapshot.height,
            scale: 4
        ) else {
            print("[GRITH] Export failed")
            return
        }

        guard let image = UIImage(data: pngData) else { return }
        UIImageWriteToSavedPhotosAlbum(image, nil, nil, nil)
        print("[GRITH] Exported PNG to Photos (\(snapshot.width * 4)x\(snapshot.height * 4))")
    }

    // MARK: - Gestures

    private func setupGestures() {
        let leftSwipe = UISwipeGestureRecognizer(target: self, action: #selector(handleLeftSwipe))
        leftSwipe.direction = .right
        view.addGestureRecognizer(leftSwipe)

        let leftClose = UISwipeGestureRecognizer(target: self, action: #selector(handleLeftSwipeClose))
        leftClose.direction = .left
        view.addGestureRecognizer(leftClose)

        let longPress = UILongPressGestureRecognizer(target: self, action: #selector(handleLongPress))
        longPress.minimumPressDuration = 0.5
        view.addGestureRecognizer(longPress)

        let rightSwipe = UISwipeGestureRecognizer(target: self, action: #selector(handleRightSwipe))
        rightSwipe.direction = .left
        view.addGestureRecognizer(rightSwipe)

        let rightClose = UISwipeGestureRecognizer(target: self, action: #selector(handleRightSwipeClose))
        rightClose.direction = .right
        view.addGestureRecognizer(rightClose)
    }

    @objc private func handleLeftSwipe() {
        if !layerPanelVisible { toggleLayerPanel() }
    }

    @objc private func handleLeftSwipeClose() {
        if layerPanelVisible { toggleLayerPanel() }
    }

    @objc private func handleLongPress(_ gesture: UILongPressGestureRecognizer) {
        if gesture.state == .began { toggleMixingBoard() }
    }

    @objc private func handleRightSwipe() {
        if !mixingBoardVisible { toggleMixingBoard() }
    }

    @objc private func handleRightSwipeClose() {
        if mixingBoardVisible { toggleMixingBoard() }
    }

    // MARK: - Save / Load

    @objc private func appWillResignActive() {
        saveDocument()
    }

    func saveDocument() {
        let documentsDir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        let fileURL = documentsDir.appendingPathComponent("canvas.grith")

        let layerData = metalCanvas.getLayerPixelData()
        do {
            try DocumentStore.save(document: document, layerData: layerData, to: fileURL)
            print("[GRITH] Saved to \(fileURL.lastPathComponent)")
        } catch {
            print("[GRITH] Save failed: \(error)")
        }
    }

    func loadDocument() {
        let documentsDir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        let fileURL = documentsDir.appendingPathComponent("canvas.grith")

        guard FileManager.default.fileExists(atPath: fileURL.path) else { return }

        do {
            let (docData, layerPixels) = try DocumentStore.load(from: fileURL)
            docData.apply(to: document)
            metalCanvas.loadLayerPixelData(layerPixels)
            updateStrokeColor()
            print("[GRITH] Loaded — corruption advanced")
        } catch {
            print("[GRITH] Load failed: \(error)")
        }
    }

    private func updateStrokeColor() {
        let palette = document.activePalette
        guard selectedColorIndex < palette.colors.count else { return }
        metalCanvas.setStrokeColor(palette.colors[selectedColorIndex])
    }

    override var prefersStatusBarHidden: Bool { true }
    override var prefersHomeIndicatorAutoHidden: Bool { true }
}
