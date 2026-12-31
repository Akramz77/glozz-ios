import SwiftUI
import AVFoundation
import PhotosUI

/// Real camera pipeline (AVFoundation). Works with the built-in camera and external cameras.
@Observable
final class CameraModel: NSObject, AVCapturePhotoCaptureDelegate {
    enum State { case idle, ready, denied, unavailable }

    var state: State = .idle
    let session = AVCaptureSession()
    private let output = AVCapturePhotoOutput()
    private var continuation: CheckedContinuation<Data?, Never>?
    private var configured = false

    func start() async {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .notDetermined:
            let granted = await AVCaptureDevice.requestAccess(for: .video)
            if !granted { state = .denied; return }
        case .denied, .restricted:
            state = .denied
            return
        default:
            break
        }
        if !configured {
            var types: [AVCaptureDevice.DeviceType] = [.builtInWideAngleCamera]
            types.append(.external)
            let discovery = AVCaptureDevice.DiscoverySession(deviceTypes: types, mediaType: .video, position: .unspecified)
            guard let device = discovery.devices.first(where: { $0.position == .back }) ?? discovery.devices.first,
                  let input = try? AVCaptureDeviceInput(device: device) else {
                state = .unavailable
                return
            }
            session.beginConfiguration()
            session.sessionPreset = .photo
            if session.canAddInput(input) { session.addInput(input) }
            if session.canAddOutput(output) { session.addOutput(output) }
            session.commitConfiguration()
            configured = true
        }
        let s = session
        DispatchQueue.global(qos: .userInitiated).async { s.startRunning() }
        state = .ready
    }

    func stop() {
        let s = session
        DispatchQueue.global(qos: .utility).async { s.stopRunning() }
    }

    func capture() async -> Data? {
        guard state == .ready, continuation == nil else { return nil }
        return await withCheckedContinuation { c in
            continuation = c
            output.capturePhoto(with: AVCapturePhotoSettings(), delegate: self)
        }
    }

    nonisolated func photoOutput(_ output: AVCapturePhotoOutput, didFinishProcessingPhoto photo: AVCapturePhoto, error: Error?) {
        let data = photo.fileDataRepresentation()
        Task { @MainActor in
            self.continuation?.resume(returning: data)
            self.continuation = nil
        }
    }
}

private final class PreviewUIView: UIView {
    override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
    var previewLayer: AVCaptureVideoPreviewLayer { layer as! AVCaptureVideoPreviewLayer }
}

struct CameraPreview: UIViewRepresentable {
    let session: AVCaptureSession
    func makeUIView(context: Context) -> UIView {
        let v = PreviewUIView()
        v.previewLayer.session = session
        v.previewLayer.videoGravity = .resizeAspectFill
        v.backgroundColor = .black
        return v
    }
    func updateUIView(_ uiView: UIView, context: Context) {}
}

enum CaptureAngles {
    static let client = ["Avant 3/4", "Côté gauche", "Arrière 3/4", "Côté droit"]
    static let pro = ["Avant", "Côté gauche", "Arrière", "Côté droit", "Jantes", "Sièges avant", "Sièges arrière", "Tableau de bord"]
}

/// Guided capture: one silhouette per angle, falls back to the photo library.
struct GuidedCameraView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    let title: String
    let angles: [String]
    let onDone: ([String]) -> Void

    @State private var camera = CameraModel()
    @State private var shots: [String] = []
    @State private var flash = false
    @State private var picks: [PhotosPickerItem] = []
    @State private var busy = false

    private var current: Int { min(shots.count, angles.count - 1) }

    var body: some View {
        NavigationStack {
            ZStack {
                Color.black.ignoresSafeArea()
                switch camera.state {
                case .ready:
                    CameraPreview(session: camera.session).ignoresSafeArea()
                    guide
                case .idle:
                    ProgressView().tint(.neonCyan)
                case .denied:
                    fallback(icon: "camera.badge.ellipsis", title: "Accès à la caméra refusé",
                             message: "Autorisez la caméra dans Réglages, ou importez vos photos.", settings: true)
                case .unavailable:
                    fallback(icon: "camera.metering.unknown", title: "Aucune caméra disponible",
                             message: "Importez vos photos depuis votre photothèque.", settings: false)
                }
                Color.white.opacity(flash ? 0.7 : 0).ignoresSafeArea().allowsHitTesting(false)
            }
            .safeAreaInset(edge: .bottom) { controls }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Annuler") { dismiss() } }
                if !shots.isEmpty {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Terminer (\(shots.count))") { finish() }
                    }
                }
            }
        }
        .task { await camera.start() }
        .onDisappear { camera.stop() }
        .onChange(of: picks) { _, items in
            Task { await importPicks(items) }
        }
    }

    private var guide: some View {
        VStack {
            Text(angles[current].uppercased())
                .font(.display(30)).foregroundStyle(Color.ink).neonGlow()
                .padding(.top, 12)
            Text("Photo \(current + 1) sur \(angles.count) · cadrez toute la zone")
                .font(.body(14, weight: .medium)).foregroundStyle(Color.ink.opacity(0.85))
            Spacer()
            RoundedRectangle(cornerRadius: 28)
                .strokeBorder(LinearGradient.signatureDiagonal, style: StrokeStyle(lineWidth: 3, dash: [14, 10]))
                .frame(height: 260)
                .overlay {
                    Image(systemName: angles[current].contains("Jante") ? "circle.circle" :
                            angles[current].contains("Siège") || angles[current].contains("Tableau") ? "carseat.left" : "car.side")
                        .font(.system(size: 90, weight: .thin))
                        .foregroundStyle(Color.white.opacity(0.25))
                }
                .padding(.horizontal, 24)
            Spacer()
        }
    }

    private var controls: some View {
        VStack(spacing: 14) {
            if !shots.isEmpty {
                ScrollView(.horizontal) {
                    HStack(spacing: 8) {
                        ForEach(shots, id: \.self) { s in
                            PhotoThumb(name: s, height: 56).frame(width: 56)
                        }
                    }
                    .padding(.horizontal, 16)
                }
                .scrollIndicators(.hidden)
            }
            HStack {
                PhotosPicker(selection: $picks, maxSelectionCount: max(1, angles.count - shots.count), matching: .images) {
                    Image(systemName: "photo.on.rectangle")
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundStyle(Color.ink)
                        .frame(width: 52, height: 52)
                        .background(Color.card, in: .circle)
                }
                .accessibilityLabel("Importer depuis Photos")
                Spacer()
                if camera.state == .ready {
                    Button { Task { await shoot() } } label: {
                        Circle().fill(Color.white).frame(width: 66, height: 66)
                            .overlay(Circle().strokeBorder(LinearGradient.signatureDiagonal, lineWidth: 4).padding(-6))
                    }
                    .disabled(busy || shots.count >= angles.count)
                    .accessibilityLabel("Prendre la photo")
                }
                Spacer()
                Color.clear.frame(width: 52, height: 52)
            }
            .padding(.horizontal, 28)
        }
        .padding(.vertical, 12)
        .background(.ultraThinMaterial)
    }

    private func fallback(icon: String, title: String, message: String, settings: Bool) -> some View {
        VStack(spacing: 14) {
            EmptyStateView(icon: icon, title: title, message: message)
            if settings, let url = URL(string: UIApplication.openSettingsURLString) {
                Button("Ouvrir Réglages") { openURL(url) }
                    .font(.body(16, weight: .bold)).foregroundStyle(Color.neonCyan)
            }
        }
        .padding()
    }

    private func shoot() async {
        busy = true
        defer { busy = false }
        guard let data = await camera.capture(), let name = PhotoStore.save(data) else { return }
        UIImpactFeedbackGenerator(style: .rigid).impactOccurred()
        withAnimation(.easeOut(duration: 0.08)) { flash = true }
        withAnimation(.easeIn(duration: 0.25).delay(0.08)) { flash = false }
        withAnimation(.snappy) { shots.append(name) }
        if shots.count >= angles.count { finish() }
    }

    private func importPicks(_ items: [PhotosPickerItem]) async {
        guard !items.isEmpty else { return }
        for item in items {
            if let data = try? await item.loadTransferable(type: Data.self), let name = PhotoStore.save(data) {
                shots.append(name)
            }
        }
        picks = []
        if shots.count >= angles.count { finish() }
    }

    private func finish() {
        onDone(shots)
        dismiss()
    }
}
