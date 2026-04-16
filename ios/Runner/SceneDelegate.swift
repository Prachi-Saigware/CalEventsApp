import Flutter
import UIKit

class SceneDelegate: FlutterSceneDelegate {

    // Forward scene active → AppDelegate so the calendar observer is always
    // (re-)initialised when returning from background on scene-based apps.
    override func sceneDidBecomeActive(_ scene: UIScene) {
        super.sceneDidBecomeActive(scene)
        if let appDelegate = UIApplication.shared.delegate as? AppDelegate {
            appDelegate.tryInitEventStorePublic()
        }
    }
}
