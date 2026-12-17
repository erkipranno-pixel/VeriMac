import AVFoundation
import SwiftUI
import UIKit
import VeriMacShared

struct ScannerView: View {
    let onReport: (ReportSummary) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var camera: CameraAccess = .checking
    @State private var message: String?

    enum CameraAccess { case checking, allowed, denied, missing }

    var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                cameraArea
                    .frame(maxWidth: .infinity)
                    .frame(height: 340)
                Text(message ?? "Point the camera at the QR code on the Mac (in VeriMac, click QR code).")
                    .multilineTextAlignment(.center)
                    .foregroundStyle(message == nil ? Color.secondary : Color.orange)
                Text("Copied the code on the Mac instead? Paste it here.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                PasteButton(payloadType: String.self) { strings in
                    guard let text = strings.first else { return }
                    DispatchQueue.main.async { handle(text) }
                }
                Spacer()
            }
            .padding()
            .navigationTitle("Scan a Mac")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
            .task { camera = await Self.cameraAccess() }
        }
    }

    @ViewBuilder private var cameraArea: some View {
        switch camera {
        case .allowed:
            QRCameraView { handle($0) }
                .clipShape(RoundedRectangle(cornerRadius: 16))
        case .denied:
            ContentUnavailableView {
                Label("Camera access is off", systemImage: "camera.fill")
            } description: {
                Text("Allow camera access for VeriMac in Settings, or paste the code below.")
            } actions: {
                Button("Open Settings") {
                    if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
                }
            }
        case .missing:
            ContentUnavailableView("No camera", systemImage: "camera",
                                   description: Text("Paste the code copied on the Mac below."))
        case .checking:
            ProgressView()
        }
    }

    private func handle(_ text: String) {
        switch ReportSummary.read(text) {
        case .report(let summary):
            UINotificationFeedbackGenerator().notificationOccurred(.success)
            onReport(summary)
        case .newerFormat:
            message = "This code comes from a newer version of VeriMac. Update the iPhone app."
        case .notAReport:
            message = "That isn't a VeriMac code. On the Mac, open VeriMac and click QR code."
        }
    }

    private static func cameraAccess() async -> CameraAccess {
        guard AVCaptureDevice.default(for: .video) != nil else { return .missing }
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized: return .allowed
        case .notDetermined: return await AVCaptureDevice.requestAccess(for: .video) ? .allowed : .denied
        default: return .denied
        }
    }
}

/// The camera preview, reporting each new QR code it sees.
struct QRCameraView: UIViewControllerRepresentable {
    let onCode: (String) -> Void

    func makeUIViewController(context: Context) -> QRScannerController {
        let controller = QRScannerController()
        controller.onCode = onCode
        return controller
    }

    func updateUIViewController(_ controller: QRScannerController, context: Context) {
        controller.onCode = onCode
    }
}

final class QRScannerController: UIViewController, AVCaptureMetadataOutputObjectsDelegate {
    var onCode: ((String) -> Void)?
    private let session = AVCaptureSession()
    private let sessionQueue = DispatchQueue(label: "VeriMac.camera")
    private var preview: AVCaptureVideoPreviewLayer?
    private var lastCode: String?

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        guard let device = AVCaptureDevice.default(for: .video),
              let input = try? AVCaptureDeviceInput(device: device),
              session.canAddInput(input) else { return }
        session.addInput(input)
        let output = AVCaptureMetadataOutput()
        guard session.canAddOutput(output) else { return }
        session.addOutput(output)
        output.setMetadataObjectsDelegate(self, queue: .main)
        output.metadataObjectTypes = [.qr]
        let layer = AVCaptureVideoPreviewLayer(session: session)
        layer.videoGravity = .resizeAspectFill
        view.layer.addSublayer(layer)
        preview = layer
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        preview?.frame = view.bounds
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        let session = session
        sessionQueue.async { if !session.isRunning { session.startRunning() } }
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        let session = session
        sessionQueue.async { session.stopRunning() }
    }

    func metadataOutput(_ output: AVCaptureMetadataOutput, didOutput metadataObjects: [AVMetadataObject],
                        from connection: AVCaptureConnection) {
        let codes = metadataObjects.compactMap { ($0 as? AVMetadataMachineReadableCodeObject)?.stringValue }
        guard let code = codes.first, code != lastCode else { return }
        lastCode = code
        onCode?(code)
    }
}
