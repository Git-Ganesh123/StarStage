@preconcurrency import AVFoundation
import SkyUI
import SwiftUI

/// The live picture behind the labels. Frames go straight to the screen and are never recorded.
@Observable @MainActor
final class CameraFeed {
    let session = AVCaptureSession()
    private(set) var isRunning = false
    private var isConfigured = false
    private var wanted = false
    /// Starting and stopping block, so they stay off the main thread.
    private let queue = DispatchQueue(label: "camera")

    func start(_ model: SkyModel) async {
        wanted = true
        let allowed = await AVCaptureDevice.requestAccess(for: .video)
        model.cameraAccess = allowed ? .allowed : .denied
        guard allowed, wanted, let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back) else { return }
        if !isConfigured {
            guard let input = try? AVCaptureDeviceInput(device: device), session.canAddInput(input) else { return }
            session.beginConfiguration()
            session.sessionPreset = .high
            session.addInput(input)
            session.commitConfiguration()
            isConfigured = true
            if device.isLowLightBoostSupported, (try? device.lockForConfiguration()) != nil {
                device.automaticallyEnablesLowLightBoostWhenAvailable = true
                device.unlockForConfiguration()
            }
        }
        await run(true)
        let format = device.activeFormat
        let shape = CMVideoFormatDescriptionGetDimensions(format.formatDescription)
        model.fieldOfView = Double(device.isGeometricDistortionCorrectionEnabled
            ? format.geometricDistortionCorrectedVideoFieldOfView : format.videoFieldOfView)
        model.imageLong = Double(max(shape.width, shape.height))
        model.imageShort = Double(min(shape.width, shape.height))
        isRunning = wanted
    }

    func stop() {
        wanted = false
        isRunning = false
        Task { await run(false) }
    }

    private func run(_ on: Bool) async {
        let session = session
        await withCheckedContinuation { done in
            queue.async {
                if on { session.startRunning() } else { session.stopRunning() }
                done.resume()
            }
        }
    }
}

struct CameraPreview: UIViewRepresentable {
    let session: AVCaptureSession

    final class PreviewView: UIView {
        override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
        var preview: AVCaptureVideoPreviewLayer { layer as! AVCaptureVideoPreviewLayer }
    }

    func makeUIView(context: Context) -> PreviewView {
        let view = PreviewView()
        view.preview.session = session
        view.preview.videoGravity = .resizeAspectFill
        return view
    }

    func updateUIView(_ view: PreviewView, context: Context) {}
}
