//
//  ScanView.swift
//  FoodLens
//

import SwiftUI
import AVFoundation
import UIKit

/// Schermata fotocamera per leggere i barcode.
/// Nel simulatore la fotocamera non c'è: si può inserire il codice a mano.
struct ScanView: View {
    var onCode: (String) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var manualCode = ""
    @State private var cameraDenied = false
    @State private var torchOn = false
    @State private var torchAvailable = false
    @State private var submitted = false
    @State private var invalidCode = false

    private func submit(_ raw: String) {
        guard !submitted else { return }
        guard let code = Barcode.validated(raw) else { invalidCode = true; return }
        submitted = true
        torchOn = false
        onCode(code)
    }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            #if targetEnvironment(simulator)
            Text(tr("Camera not available in the simulator"))
                .foregroundStyle(.white.opacity(0.7))
            #else
            BarcodeScannerRepresentable(
                torchOn: torchOn,
                onCode: submit,
                onDenied: { cameraDenied = true },
                onTorchAvailable: { torchAvailable = $0 },
                onTorchFailure: { torchOn = false }
            )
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
                    if torchAvailable && !cameraDenied {
                        Button { torchOn.toggle() } label: {
                            Image(systemName: torchOn ? "flashlight.on.fill" : "flashlight.off.fill")
                                .font(.system(size: 24, weight: .semibold))
                                .foregroundStyle(torchOn ? Color.flLight : .white)
                                .frame(width: 48, height: 48)
                                .background(.black.opacity(0.55), in: Circle())
                        }
                        .accessibilityLabel(torchOn ? "Turn flashlight off" : "Turn flashlight on")
                    }
                    Spacer()
                    Button { torchOn = false; dismiss() } label: {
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

                    if invalidCode {
                        Text("Invalid barcode. Check the digits and try again.")
                            .font(.footnote)
                            .foregroundStyle(.yellow)
                    }
                    HStack {
                        TextField(tr("Or enter the code"), text: $manualCode)
                            .keyboardType(.numberPad)
                            .textFieldStyle(.roundedBorder)
                        Button(tr("Search")) {
                            submit(manualCode)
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
    var torchOn: Bool
    var onCode: (String) -> Void
    var onDenied: () -> Void
    var onTorchAvailable: (Bool) -> Void
    var onTorchFailure: () -> Void

    func makeUIViewController(context: Context) -> ScannerViewController {
        let vc = ScannerViewController()
        vc.onCode = onCode
        vc.onDenied = onDenied
        vc.onTorchAvailable = onTorchAvailable
        vc.onTorchFailure = onTorchFailure
        return vc
    }

    func updateUIViewController(_ uiViewController: ScannerViewController, context: Context) {
        uiViewController.onCode = onCode
        uiViewController.onDenied = onDenied
        uiViewController.onTorchAvailable = onTorchAvailable
        uiViewController.onTorchFailure = onTorchFailure
        uiViewController.setTorch(torchOn)
    }

    static func dismantleUIViewController(_ uiViewController: ScannerViewController, coordinator: ()) {
        uiViewController.stop()
    }
}

final class ScannerViewController: UIViewController, AVCaptureMetadataOutputObjectsDelegate {
    var onCode: ((String) -> Void)?
    var onDenied: (() -> Void)?
    var onTorchAvailable: ((Bool) -> Void)?
    var onTorchFailure: (() -> Void)?

    private let sessionQueue = DispatchQueue(label: "foodlens.camera.session", qos: .userInitiated)
    private var device: AVCaptureDevice?
    private var metadataOutput: AVCaptureMetadataOutput?
    private var stopped = false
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
                    guard !self.stopped else { return }
                    if granted { self.configure() } else { self.onDenied?() }
                }
            }
        default:
            Task { @MainActor in self.onDenied?() }
        }
    }

    private func configure() {
        guard !stopped else { return }
        guard let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back),
              let input = try? AVCaptureDeviceInput(device: device),
              session.canAddInput(input) else { onDenied?(); return }
        session.addInput(input)
        self.device = device

        let output = AVCaptureMetadataOutput()
        guard session.canAddOutput(output) else { onDenied?(); return }
        session.addOutput(output)
        output.setMetadataObjectsDelegate(self, queue: .main)
        let retailTypes: [AVMetadataObject.ObjectType] = [.ean13, .ean8, .upce]
        output.metadataObjectTypes = retailTypes.filter { output.availableMetadataObjectTypes.contains($0) }
        metadataOutput = output

        let layer = AVCaptureVideoPreviewLayer(session: session)
        layer.videoGravity = .resizeAspectFill
        layer.frame = view.bounds
        view.layer.addSublayer(layer)
        previewLayer = layer

        updateScanRegion()
        let session = self.session
        sessionQueue.async { session.startRunning() }
        Task { @MainActor in
            guard !self.stopped else { return }
            self.onTorchAvailable?(device.hasTorch)
        }
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        previewLayer?.frame = view.bounds
        updateScanRegion()
    }

    private func updateScanRegion() {
        guard let layer = previewLayer, let output = metadataOutput, !view.bounds.isEmpty else { return }
        let width = min(CGFloat(280), view.bounds.width)
        let height = min(CGFloat(160), view.bounds.height)
        let target = CGRect(x: (view.bounds.width - width) / 2,
                            y: (view.bounds.height - height) / 2,
                            width: width, height: height)
        let region = layer.metadataOutputRectConverted(fromLayerRect: target)
        if !region.isEmpty && !region.isNull {
            output.rectOfInterest = region
        }
    }

    func setTorch(_ enabled: Bool) {
        guard let device, device.hasTorch else { return }
        let mode: AVCaptureDevice.TorchMode = enabled && !stopped && !didScan ? .on : .off
        guard device.torchMode != mode else { return }
        do {
            try device.lockForConfiguration()
            defer { device.unlockForConfiguration() }
            if mode == .on {
                try device.setTorchModeOn(level: 0.7)
            } else {
                device.torchMode = .off
            }
        } catch {
            Task { @MainActor in self.onTorchFailure?() }
        }
    }

    func stop() {
        guard !stopped else { return }
        stopped = true
        setTorch(false)
        let session = self.session
        sessionQueue.async { if session.isRunning { session.stopRunning() } }
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        stop()
    }

    nonisolated func metadataOutput(_ output: AVCaptureMetadataOutput,
                                    didOutput metadataObjects: [AVMetadataObject],
                                    from connection: AVCaptureConnection) {
        // The delegate queue is the main queue. Read only retail barcodes in the target.
        let objects = metadataObjects.compactMap { $0 as? AVMetadataMachineReadableCodeObject }
        // Do not guess if two different barcodes are in the scan frame.
        guard Set(objects.compactMap(\.stringValue)).count == 1,
              let object = objects.first, let raw = object.stringValue else { return }
        let isUPCE = object.type == .upce
        Task { @MainActor in
            guard !self.didScan, !self.stopped else { return }
            let code = isUPCE ? Barcode.expandUPCE(raw) : Barcode.validated(raw)
            guard let code else { return }
            self.didScan = true
            self.setTorch(false)
            UINotificationFeedbackGenerator().notificationOccurred(.success)
            self.onCode?(code)
        }
    }
}
