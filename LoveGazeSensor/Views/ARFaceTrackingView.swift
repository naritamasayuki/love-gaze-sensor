import SwiftUI
import ARKit
import SceneKit

/// ARSCNViewをSwiftUIで利用するためのラッパービュー
struct ARFaceTrackingView: UIViewRepresentable {
    @ObservedObject var manager: GazeTrackerManager

    func makeUIView(context: Context) -> ARSCNView {
        let arView = ARSCNView()
        arView.delegate = manager
        arView.session.delegate = manager
        arView.automaticallyUpdatesLighting = true
        arView.isUserInteractionEnabled = false

        guard ARFaceTrackingConfiguration.isSupported else {
            return arView
        }

        let configuration = ARFaceTrackingConfiguration()
        configuration.isLightEstimationEnabled = true
        arView.session.run(configuration, options: [.resetTracking, .removeExistingAnchors])

        return arView
    }

    func updateUIView(_ uiView: ARSCNView, context: Context) {}

    static func dismantleUIView(_ uiView: ARSCNView, coordinator: ()) {
        uiView.session.pause()
    }
}
