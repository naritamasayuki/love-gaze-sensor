import SwiftUI
import AVFoundation
import PhotosUI

/// 視線センサー計測のメイン画面
struct GazeDiagnosticView: View {
    @StateObject private var tracker = GazeTrackerManager()
    @StateObject private var historyStore = DiagnosisHistoryStore()
    @StateObject private var storeManager = StoreManager()
    @AppStorage("gaze_sensitivity") private var sensitivityRawValue = GazeSensitivity.standard.rawValue
    @AppStorage("sound_effects_enabled") private var isSoundEnabled = true

    @State private var showResult = false
    @State private var showSettings = false
    @State private var finalGazeScore: Int = 0
    @State private var selectedProfile: ResultProfile = .curiousSight
    @State private var pulseScale: CGFloat = 1.0
    @State private var lastTickMilestone: Int = 0

    private var sensitivityBinding: Binding<GazeSensitivity> {
        Binding(
            get: { GazeSensitivity(rawValue: sensitivityRawValue) ?? .standard },
            set: { newValue in
                sensitivityRawValue = newValue.rawValue
                tracker.sensitivity = newValue
            }
        )
    }

    // 写真判定用の状態
    @State private var selectedPhotoItem: PhotosPickerItem?
    @State private var isAnalyzingPhoto = false
    @State private var analyzedPhotoImage: UIImage?
    @State private var photoErrorMessage: String?

    var body: some View {
        ZStack {
            // サイバー感あふれるダーク背景
            LinearGradient(
                gradient: Gradient(colors: [Color(hex: "0B0B1E"), Color(hex: "1F1F3D")]),
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            // バックグラウンドで静かに動作するARカメラ（タッチイベントは透過させる）
            if tracker.isFaceTrackingSupported && tracker.cameraAuthorizationStatus == .authorized {
                ARFaceTrackingView(manager: tracker)
                    .opacity(0.35)
                    .ignoresSafeArea()
                    .allowsHitTesting(false)
            }

            VStack(spacing: 20) {
                headerView

                if tracker.cameraAuthorizationStatus == .denied || tracker.cameraAuthorizationStatus == .restricted {
                    cameraPermissionBanner
                } else if !tracker.isFaceTrackingSupported {
                    unsupportedDeviceBanner
                }

                Spacer()

                scannerCircleView

                realtimeSensorMetricsView

                Spacer()

                actionButtonArea

                // プレミアム未購入時のみ下部にアダプティブバナー広告を表示
                AdBannerContainerView(isPremium: storeManager.isPremium)
            }
            .padding(.vertical)
            .zIndex(1)
        }
        .onAppear {
            tracker.sensitivity = GazeSensitivity(rawValue: sensitivityRawValue) ?? .standard
            tracker.checkAndRequestCameraPermission()
        }
        .onChange(of: tracker.isFinished) { _, finished in
            if finished {
                completeDiagnosis()
            }
        }
        .onChange(of: tracker.captureProgress) { _, progress in
            guard tracker.isDiagnosing else { return }
            let milestone = Int(progress * 5.0) // 20%, 40%, 60%, 80% ごと
            if milestone > lastTickMilestone && milestone < 5 {
                lastTickMilestone = milestone
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
                SoundEffectManager.shared.play(.scanTick, isEnabled: isSoundEnabled)
            }
        }
        .onChange(of: tracker.isDiagnosing) { _, diagnosing in
            if diagnosing {
                withAnimation(.easeInOut(duration: 0.6).repeatForever(autoreverses: true)) {
                    pulseScale = 1.04
                }
            } else {
                withAnimation(.easeOut(duration: 0.2)) {
                    pulseScale = 1.0
                }
            }
        }
        .onChange(of: selectedPhotoItem) { _, newItem in
            guard let newItem else { return }
            Task {
                await analyzeSelectedPhoto(item: newItem)
            }
        }
        .alert("photo.error.alert_title", isPresented: Binding(
            get: { photoErrorMessage != nil },
            set: { if !$0 { photoErrorMessage = nil } }
        )) {
            Button("common.ok", role: .cancel) {
                photoErrorMessage = nil
            }
        } message: {
            Text(photoErrorMessage ?? "")
        }
        .alert("scan.error.alert_title", isPresented: Binding(
            get: { tracker.errorMessage != nil },
            set: { if !$0 { tracker.errorMessage = nil } }
        )) {
            Button("common.ok", role: .cancel) {
                tracker.errorMessage = nil
            }
        } message: {
            Text(tracker.errorMessage ?? "")
        }
        .sheet(isPresented: $showResult) {
            ResultDetailView(
                score: finalGazeScore,
                profile: selectedProfile,
                analyzedImage: analyzedPhotoImage,
                isPremium: storeManager.isPremium
            ) {
                showResult = false
                analyzedPhotoImage = nil
                selectedPhotoItem = nil
                tracker.resetDiagnosis()
            }
        }
        .sheet(isPresented: $showSettings) {
            HistoryAndSettingsView(
                historyStore: historyStore,
                storeManager: storeManager,
                sensitivity: sensitivityBinding,
                isSoundEnabled: $isSoundEnabled
            )
        }
    }

    // MARK: - サブビュー

    private var headerView: some View {
        HStack {
            VStack(alignment: .leading) {
                Text("app.title")
                    .font(.system(size: 24, weight: .black, design: .rounded))
                    .foregroundColor(.pink)
                Text("app.subtitle")
                    .font(.caption2)
                    .foregroundColor(.gray)
                    .tracking(2)
            }
            Spacer()

            HStack(spacing: 8) {
                HStack(spacing: 4) {
                    Circle()
                        .fill(tracker.isFaceDetected ? Color.green : Color.red)
                        .frame(width: 8, height: 8)
                    Text(tracker.isFaceDetected ? "status.face_detected" : "status.no_face")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(.white)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(Color.black.opacity(0.4))
                .cornerRadius(20)

                Button {
                    showSettings = true
                } label: {
                    Image(systemName: "slider.horizontal.3")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(.white)
                        .padding(8)
                        .background(Color.black.opacity(0.4))
                        .clipShape(Circle())
                }
                .accessibilityLabel(Text("settings.nav_title"))
            }
        }
        .padding(.horizontal)
    }

    private var cameraPermissionBanner: some View {
        VStack(spacing: 8) {
            Text("permission.camera_denied.message")
                .font(.caption)
                .foregroundColor(.white)
                .multilineTextAlignment(.center)

            Button("permission.open_settings") {
                if let settingsURL = URL(string: UIApplication.openSettingsURLString) {
                    UIApplication.shared.open(settingsURL)
                }
            }
            .font(.caption.bold())
            .foregroundColor(.cyan)
        }
        .padding(12)
        .frame(maxWidth: .infinity)
        .background(Color.red.opacity(0.2))
        .cornerRadius(12)
        .padding(.horizontal)
    }

    private var unsupportedDeviceBanner: some View {
        Text("device.unsupported_demo_notice")
            .font(.caption)
            .foregroundColor(.yellow)
            .multilineTextAlignment(.center)
            .padding(10)
            .frame(maxWidth: .infinity)
            .background(Color.yellow.opacity(0.15))
            .cornerRadius(12)
            .padding(.horizontal)
    }

    private var canStartLiveScan: Bool {
        tracker.isFaceTrackingSupported
            && tracker.cameraAuthorizationStatus == .authorized
            && tracker.isFaceDetected
            && !tracker.isDiagnosing
            && !isAnalyzingPhoto
    }

    private var scannerCircleView: some View {
        Button(action: {
            startScanAction()
        }) {
            ZStack {
                Circle()
                    .stroke(
                        tracker.isFaceDetected
                            ? (tracker.isLookingAtScreen ? Color.pink : Color.cyan)
                            : Color.gray.opacity(0.5),
                        lineWidth: 3
                    )
                    .frame(width: 240, height: 240)
                    .scaleEffect(pulseScale)
                    .animation(.easeInOut, value: tracker.isLookingAtScreen)

                if tracker.isDiagnosing {
                    Circle()
                        .trim(from: 0, to: CGFloat(tracker.captureProgress))
                        .stroke(
                            AngularGradient(colors: [.pink, .purple, .cyan], center: .center),
                            style: StrokeStyle(lineWidth: 6, lineCap: .round)
                        )
                        .frame(width: 260, height: 260)
                        .rotationEffect(.degrees(-90))
                }

                VStack {
                    if isAnalyzingPhoto {
                        ProgressView()
                            .tint(.pink)
                            .scaleEffect(1.5)
                            .padding(.bottom, 12)
                        Text("scanner.prompt.analyzing_photo")
                            .font(.headline)
                            .foregroundColor(.white)
                    } else {
                        Image(systemName: tracker.isFaceDetected ? "eye.circle.fill" : "faceid")
                            .font(.system(size: 60))
                            .foregroundColor(
                                tracker.isFaceDetected
                                    ? (tracker.isLookingAtScreen ? .pink : .cyan)
                                    : .gray
                            )
                            .accessibilityHidden(true)

                        Text(
                            tracker.isDiagnosing
                                ? "scanner.prompt.measuring"
                                : (tracker.isFaceDetected ? "scanner.prompt.ready" : "scanner.prompt.position_face")
                        )
                            .font(.headline)
                            .foregroundColor(.white)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 16)
                            .padding(.top, 8)

                        if tracker.isDiagnosing {
                            Text("\(Int(tracker.captureProgress * 100))%")
                                .font(.system(.largeTitle, design: .monospaced))
                                .fontWeight(.black)
                                .foregroundColor(.pink)
                        } else if tracker.isFaceDetected {
                            Text("scanner.status.ready")
                                .font(.subheadline)
                                .foregroundColor(.cyan)
                        }
                    }
                }
            }
            .frame(width: 260, height: 260)
            .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .disabled(!canStartLiveScan)
    }

    private var realtimeSensorMetricsView: some View {
        HStack(spacing: 40) {
            VStack {
                Text("sensor.gaze_catch")
                    .font(.caption2)
                    .foregroundColor(.gray)
                if tracker.isFaceDetected {
                    Text(tracker.isLookingAtScreen ? "sensor.on_screen" : "sensor.off_screen")
                        .font(.subheadline)
                        .fontWeight(.bold)
                        .foregroundColor(tracker.isLookingAtScreen ? .pink : .yellow)
                } else {
                    Text("sensor.no_face")
                        .font(.subheadline)
                        .fontWeight(.bold)
                        .foregroundColor(.gray)
                }
            }

            VStack {
                Text("sensor.blink_sync")
                    .font(.caption2)
                    .foregroundColor(.gray)
                if let openPercentage = tracker.eyeOpenPercentage {
                    Text(String(format: "%.0f%%", openPercentage))
                        .font(.subheadline)
                        .fontWeight(.bold)
                        .foregroundColor(.cyan)
                } else {
                    Text("--")
                        .font(.subheadline)
                        .fontWeight(.bold)
                        .foregroundColor(.gray)
                }
            }
        }
        .padding()
        .background(Color.black.opacity(0.3))
        .cornerRadius(15)
        .padding(.horizontal)
    }

    @ViewBuilder
    private var actionButtonArea: some View {
        if !tracker.isDiagnosing && !isAnalyzingPhoto && !showResult {
            VStack(spacing: 12) {
                if tracker.isFaceTrackingSupported && tracker.cameraAuthorizationStatus == .authorized {
                    Button(action: {
                        startScanAction()
                    }) {
                        Text(tracker.isFaceDetected ? "action.start_sensor" : "scanner.prompt.position_face")
                            .font(.headline)
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background(
                                LinearGradient(
                                    colors: tracker.isFaceDetected ? [.pink, .purple] : [.gray.opacity(0.6), .gray.opacity(0.4)],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                            .cornerRadius(15)
                            .shadow(color: tracker.isFaceDetected ? .pink.opacity(0.4) : .clear, radius: 10, x: 0, y: 5)
                    }
                    .disabled(!tracker.isFaceDetected)
                }

                PhotosPicker(selection: $selectedPhotoItem, matching: .images) {
                    HStack {
                        Image(systemName: "photo.on.rectangle.angled")
                        Text("action.pick_photo")
                    }
                    .font(.headline)
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(Color.white.opacity(0.12))
                    .overlay(
                        RoundedRectangle(cornerRadius: 15)
                            .stroke(Color.pink.opacity(0.6), lineWidth: 1.5)
                    )
                    .cornerRadius(15)
                }
            }
            .padding(.horizontal)
        }
    }

    // MARK: - 診断開始・完了処理

    private func startScanAction() {
        guard canStartLiveScan else { return }
        lastTickMilestone = 0
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        SoundEffectManager.shared.play(.scanStart, isEnabled: isSoundEnabled)
        analyzedPhotoImage = nil
        tracker.startDiagnosis()
    }

    private func completeDiagnosis() {
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        SoundEffectManager.shared.play(.scanComplete, isEnabled: isSoundEnabled)
        let score = GazeScoreCalculator.calculateScore(gazeDuration: tracker.gazeDuration)
        let profile = ResultProfile.determine(from: score)
        finalGazeScore = score
        selectedProfile = profile
        historyStore.add(
            score: score,
            profile: profile,
            mode: .liveAR,
            isPremium: storeManager.isPremium
        )
        showResult = true
    }

    private func analyzeSelectedPhoto(item: PhotosPickerItem) async {
        isAnalyzingPhoto = true
        defer {
            isAnalyzingPhoto = false
            selectedPhotoItem = nil
        }

        do {
            guard let data = try await item.loadTransferable(type: Data.self),
                  let image = UIImage(data: data) else {
                photoErrorMessage = PhotoGazeError.invalidImage.localizedDescription
                return
            }

            let result = try await PhotoGazeAnalyzer.analyze(image: image)
            let profile = ResultProfile.determine(from: result.score)
            UINotificationFeedbackGenerator().notificationOccurred(.success)
            SoundEffectManager.shared.play(.scanComplete, isEnabled: isSoundEnabled)
            analyzedPhotoImage = image
            finalGazeScore = result.score
            selectedProfile = profile
            historyStore.add(
                score: result.score,
                profile: profile,
                mode: .photo,
                isPremium: storeManager.isPremium
            )
            showResult = true
        } catch {
            photoErrorMessage = error.localizedDescription
        }
    }
}
