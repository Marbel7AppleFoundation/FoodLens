//
//  ScanView.swift
//  FoodLens
//

import SwiftUI
import AVFoundation

/// Schermata fotocamera per leggere i barcode.
/// Nel simulatore la fotocamera non c'è: si può inserire il codice a mano.
struct ScanView: View {
    var onCode: (String) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var manualCode = ""
    @State private var cameraDenied = false

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            #if targetEnvironment(simulator)
            Text(tr("Camera not available in the simulator"))
                .foregroundStyle(.white.opacity(0.7))
            #else
            BarcodeScannerRepresentable(onCode: onCode, onDenied: { cameraDenied = true })
                .ignoresSafeArea()
            #endif

            if cameraDenied {
                deniedMessage
            } else {
                RoundedRectangle(cornerRadius: 20)
                    .stroke(Color.flLight, lineWidth: 3)
                    .frame(width: 280, height: 160)
            }

            VStack {
                HStack {
                    Spacer()
                    Button { dismiss() } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 32))
                            .foregroundStyle(.white.opacity(0.85))
                    }
                    .accessibilityLabel(tr("Close"))
                }
                .padding()

                Spacer()

                VStack(spacing: 12) {
                    Text(cameraDenied ? tr("Or enter the code manually") : tr("Point the camera at the barcode"))
                        .font(.headline)
                        .foregroundStyle(.white)

                    HStack {
                        TextField(tr("Or enter the code"), text: $manualCode)
                            .keyboardType(.numberPad)
                            .textFieldStyle(.roundedBorder)
                        Button(tr("Search")) {
                            let code = manualCode.trimmingCharacters(in: .whitespaces)
                            if !code.isEmpty { onCode(code) }
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(Color.flDark)
                    }
                }
                .padding()
                .background(.black.opacity(0.55))
            }
        }
    }
}

extension ScanView {
    /// Mostrato quando l'accesso alla fotocamera è stato negato o è limitato.
    fileprivate var deniedMessage: some View {
        VStack(spacing: 14) {
            Image(systemName: "camera.fill")
                .font(.system(size: 40))
                .foregroundStyle(.white.opacity(0.8))
            Text(tr("Camera access not allowed"))
                .font(.headline)
                .foregroundStyle(.white)
            Text(tr("Enable it in Settings to scan barcodes."))
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.8))
                .multilineTextAlignment(.center)
            Button(tr("Open Settings")) {
                if let url = URL(string: UIApplication.openSettingsURLString) {
                    UIApplication.shared.open(url)
                }
            }
            .buttonStyle(.borderedProminent)
            .tint(Color.flDark)
        }
        .padding(.horizontal, 32)
    }
}

private struct BarcodeScannerRepresentable: UIViewControllerRepresentable {
    var onCode: (String) -> Void
    var onDenied: () -> Void

    func makeUIViewController(context: Context) -> ScannerViewController {
        let vc = ScannerViewController()
        vc.onCode = onCode
        vc.onDenied = onDenied
        return vc
    }

    func updateUIViewController(_ uiViewController: ScannerViewController, context: Context) {}
}

final class ScannerViewController: UIViewController, AVCaptureMetadataOutputObjectsDelegate {
    var onCode: ((String) -> Void)?
    var onDenied: (() -> Void)?

    private let session = AVCaptureSession()
    private var previewLayer: AVCaptureVideoPreviewLayer?
    private var didScan = false

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black

        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            configure()
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { granted in
                Task { @MainActor in
                    if granted { self.configure() } else { self.onDenied?() }
                }
            }
        default:
            onDenied?()   // negato o limitato (es. controllo genitori)
        }
    }

    private func configure() {
        guard let device = AVCaptureDevice.default(for: .video),
              let input = try? AVCaptureDeviceInput(device: device),
              session.canAddInput(input) else { return }
        session.addInput(input)

        let output = AVCaptureMetadataOutput()
        guard session.canAddOutput(output) else { return }
        session.addOutput(output)
        output.setMetadataObjectsDelegate(self, queue: .main)
        output.metadataObjectTypes = [.ean13, .ean8, .upce, .code128]

        let layer = AVCaptureVideoPreviewLayer(session: session)
        layer.videoGravity = .resizeAspectFill
        layer.frame = view.bounds
        view.layer.addSublayer(layer)
        previewLayer = layer

        let session = self.session
        DispatchQueue.global(qos: .userInitiated).async { session.startRunning() }
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        previewLayer?.frame = view.bounds
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        let session = self.session
        DispatchQueue.global(qos: .userInitiated).async { session.stopRunning() }
    }

    nonisolated func metadataOutput(_ output: AVCaptureMetadataOutput,
                                    didOutput metadataObjects: [AVMetadataObject],
                                    from connection: AVCaptureConnection) {
        guard let code = (metadataObjects.first as? AVMetadataMachineReadableCodeObject)?.stringValue else { return }
        Task { @MainActor in
            guard !self.didScan else { return }
            self.didScan = true
            UINotificationFeedbackGenerator().notificationOccurred(.success)
            self.onCode?(code)
        }
    }
}
