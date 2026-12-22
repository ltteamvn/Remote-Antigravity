import AVFoundation
import SwiftUI

struct PairCamera: UIViewControllerRepresentable {
    let result: (String) -> Void
    func makeUIViewController(context: Context) -> CameraController {
        let camera = CameraController()
        camera.result = result
        return camera
    }
    func updateUIViewController(_ uiViewController: CameraController, context: Context) {}
}

final class CameraController: UIViewController, AVCaptureMetadataOutputObjectsDelegate {
    let session = AVCaptureSession()
    var result: ((String) -> Void)?
    var preview: AVCaptureVideoPreviewLayer?
    let queue = DispatchQueue(label:"vn.ltteam.camera")
    override func viewDidLoad() {
        super.viewDidLoad()
        AVCaptureDevice.requestAccess(for:.video) { [weak self] allowed in
            DispatchQueue.main.async {
                guard let self else { return }
                if allowed { self.configure() } else { self.result?("") }
            }
        }
    }
    func configure() {
        let output = AVCaptureMetadataOutput()
        guard let device = AVCaptureDevice.default(for:.video),
              let input = try? AVCaptureDeviceInput(device:device),
              session.canAddInput(input), session.canAddOutput(output)
        else { result?(""); return }
        session.addInput(input)
        session.addOutput(output)
        output.setMetadataObjectsDelegate(self,queue:.main)
        output.metadataObjectTypes = [.qr]
        let layer = AVCaptureVideoPreviewLayer(session:session)
        layer.frame = view.bounds
        layer.videoGravity = .resizeAspectFill
        view.layer.addSublayer(layer)
        preview = layer
        queue.async { [session] in session.startRunning() }
    }
    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        preview?.frame = view.bounds
    }
    override func viewDidDisappear(_ animated:Bool) {
        super.viewDidDisappear(animated)
        queue.async { [session] in session.stopRunning() }
    }
    func metadataOutput(_ output: AVCaptureMetadataOutput, didOutput metadataObjects:[AVMetadataObject], from connection:AVCaptureConnection) {
        guard let code = (metadataObjects.first as? AVMetadataMachineReadableCodeObject)?.stringValue else { return }
        result?(code)
        result = nil
    }
}
