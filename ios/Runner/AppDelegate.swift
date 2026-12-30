import Flutter
import Photos
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private static let iosPhotosChannelName = "io.flutter.banguLite/ios_photos"

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    registerIosPhotosChannel(with: engineBridge.pluginRegistry)
  }

  private func registerIosPhotosChannel(with registry: FlutterPluginRegistry) {
    guard let registrar = registry.registrar(forPlugin: "IosPhotosPlugin") else {
      return
    }

    let channel = FlutterMethodChannel(
      name: AppDelegate.iosPhotosChannelName,
      binaryMessenger: registrar.messenger()
    )

    channel.setMethodCallHandler { [weak self] call, result in
      switch call.method {
      case "saveImageToPhotos":
        guard
          let args = call.arguments as? [String: Any],
          let typedData = args["bytes"] as? FlutterStandardTypedData
        else {
          result([
            "saved": false,
            "errorCode": "invalid_arguments",
            "message": "无效的图片数据",
          ])
          return
        }

        let fileName = (args["name"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
        self?.saveImageBytesToPhotos(typedData.data, fileName: fileName, result: result)

      case "openAppSettings":
        DispatchQueue.main.async {
          guard let settingsUrl = URL(string: UIApplication.openSettingsURLString) else {
            result(false)
            return
          }
          UIApplication.shared.open(settingsUrl, options: [:]) { opened in
            result(opened)
          }
        }

      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }

  private func saveImageBytesToPhotos(
    _ data: Data,
    fileName: String?,
    result: @escaping FlutterResult
  ) {
    PHPhotoLibrary.requestAuthorization(for: .addOnly) { status in
      guard status == .authorized || status == .limited else {
        DispatchQueue.main.async {
          result([
            "saved": false,
            "errorCode": "permission_denied",
            "message": "未授予相册写入权限，请在系统设置中开启",
          ])
        }
        return
      }

      PHPhotoLibrary.shared().performChanges({
        let creationRequest = PHAssetCreationRequest.forAsset()
        let options = PHAssetResourceCreationOptions()
        if let fileName = fileName, !fileName.isEmpty {
          options.originalFilename = fileName
        }
        creationRequest.addResource(with: .photo, data: data, options: options)
      }) { success, error in
        DispatchQueue.main.async {
          if success {
            result(["saved": true])
          } else {
            result([
              "saved": false,
              "errorCode": "save_failed",
              "message": error?.localizedDescription ?? "保存图片到相册失败",
            ])
          }
        }
      }
    }
  }
}
