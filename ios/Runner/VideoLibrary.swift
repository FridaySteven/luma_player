import AVFoundation
import Flutter
import Photos
import PhotosUI
import UIKit

/// Only identifiers and a bounded page of metadata cross the channel.
/// AV assets and full-size files are requested only on playback.
final class VideoLibrary: NSObject, FlutterPlugin, PHPhotoLibraryChangeObserver {
    private let channel: FlutterMethodChannel
    private let queue = DispatchQueue(label: "dev.nativevideo.luma.scan", qos: .userInitiated)
    private let images = DispatchQueue(label: "dev.nativevideo.luma.thumbnails", qos: .userInitiated)
    private let photos = PHCachingImageManager()
    private var snapshot: PHFetchResult<PHAsset>?
    private var revision = 0
    private var observing = false
    private var deleting = false
    private var pendingChange: DispatchWorkItem?
    private var selection: UUID?
    private var selectionResult: FlutterResult?
    private var pendingVideo: PHImageRequestID?
    private var exporting: AVAssetExportSession?

    static func register(with registrar: FlutterPluginRegistrar) {
        let library = VideoLibrary(messenger: registrar.messenger())
        registrar.addMethodCallDelegate(library, channel: library.channel)
        registrar.publish(library)
    }

    private init(messenger: FlutterBinaryMessenger) {
        channel = FlutterMethodChannel(name: "dev.nativevideo.luma/library", binaryMessenger: messenger)
        super.init()
        photos.allowsCachingHighQualityImages = false
    }

    func detachFromEngine(for registrar: FlutterPluginRegistrar) {
        pendingChange?.cancel()
        cancel()
        if observing { PHPhotoLibrary.shared().unregisterChangeObserver(self) }
        channel.setMethodCallHandler(nil)
    }

    private var access: String {
        switch PHPhotoLibrary.authorizationStatus(for: .readWrite) {
        case .authorized: return "full"
        case .limited: return "limited"
        case .notDetermined: return "initial"
        default: return "blocked"
        }
    }

    private func request(_ reply: @escaping FlutterResult) {
        if access == "limited" {
            guard let root = UIApplication.shared.connectedScenes
                .compactMap({ $0 as? UIWindowScene })
                .first(where: { $0.activationState == .foregroundActive })?
                .windows.first(where: { $0.isKeyWindow })?.rootViewController
            else { reply(access); return }
            PHPhotoLibrary.shared().presentLimitedLibraryPicker(from: root) { [weak self] _ in
                DispatchQueue.main.async { reply(self?.access) }
            }
        } else {
            PHPhotoLibrary.requestAuthorization(for: .readWrite) { [weak self] _ in
                DispatchQueue.main.async { reply(self?.access) }
            }
        }
    }

    func photoLibraryDidChange(_ changeInstance: PHChange) {
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.pendingChange?.cancel()
            let work = DispatchWorkItem { [weak self] in
                self?.channel.invokeMethod("changed", arguments: nil)
            }
            self.pendingChange = work
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.55, execute: work)
        }
    }

    private static func failed(_ code: String = "unavailable") -> FlutterError {
        FlutterError(code: code, message: "Local video unavailable", details: nil)
    }

    func handle(_ call: FlutterMethodCall, result reply: @escaping FlutterResult) {
        let args = call.arguments as? [String: Any] ?? [:]
        switch call.method {
        case "access": reply(access)
        case "request": request(reply)
        case "deleteVideos": deleteVideos(args, reply)
        case "settings":
            guard let url = URL(string: UIApplication.openSettingsURLString) else { reply(false); return }
            UIApplication.shared.open(url, options: [:]) { reply($0) }
        case "begin":
            guard access == "full" || access == "limited" else { reply(Self.failed("access")); return }
            if !observing {
                PHPhotoLibrary.shared().register(self)
                observing = true
            }
            queue.async {
                let options = PHFetchOptions()
                options.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: false)]
                let result = PHAsset.fetchAssets(with: .video, options: options)
                self.snapshot = result
                self.revision += 1
                let header = ["revision": self.revision, "count": result.count]
                DispatchQueue.main.async { reply(header) }
            }
        case "page":
            queue.async { self.page(args, reply) }
        case "thumbnail":
            images.async { self.thumbnail(args, reply) }
        case "describe":
            guard let url = document(args) else { reply(Self.failed()); return }
            Task {
                let movie = AVURLAsset(url: url)
                let duration = try? await movie.load(.duration)
                let track = try? await movie.loadTracks(withMediaType: .video).first
                let size = try? await track?.load(.naturalSize)
                let metadata: [String: Any] = [
                    "duration": Self.milliseconds(duration?.seconds),
                    "width": Self.dimension(size?.width), "height": Self.dimension(size?.height)
                ]
                await MainActor.run { reply(metadata) }
            }
        case "resolve": resolve(args, reply)
        case "release":
            if let path = args["path"] as? String {
                let file = URL(fileURLWithPath: path).resolvingSymlinksInPath()
                let root = FileManager.default.temporaryDirectory
                    .appendingPathComponent("luma-session").resolvingSymlinksInPath()
                if file.deletingLastPathComponent().path == root.path,
                   UUID(uuidString: file.deletingPathExtension().lastPathComponent) != nil {
                    try? FileManager.default.removeItem(at: file)
                }
            }
            reply(nil)
        case "cancel": cancel(); reply(nil)
        default: reply(FlutterMethodNotImplemented)
        }
    }

    /// Group the selected Photos videos in one system confirmation. Files
    /// imports and incoming URLs are never valid Photos deletion targets.
    private func deleteVideos(_ args: [String: Any], _ reply: @escaping FlutterResult) {
        guard !deleting, access == "full" || access == "limited",
              let rows = args["items"] as? [[String: Any]],
              (1...2000).contains(rows.count) else { reply(Self.failed("access")); return }
        let ids = rows.compactMap { $0["id"] as? String }
        guard ids.count == rows.count, Set(ids).count == ids.count,
              ids.allSatisfy({ $0.hasPrefix("ph:") && $0.count > 3 }) else {
            reply(Self.failed("invalid"))
            return
        }
        deleting = true
        queue.async {
            let assets = PHAsset.fetchAssets(withLocalIdentifiers: ids.map { String($0.dropFirst(3)) },
                                             options: nil)
            let expected = Dictionary(uniqueKeysWithValues: zip(ids, rows))
            var valid = assets.count == rows.count
            assets.enumerateObjects { asset, _, stop in
                let id = "ph:" + asset.localIdentifier
                guard asset.mediaType == .video, asset.canPerform(.delete),
                      let updated = expected[id]?["modified"] as? NSNumber,
                      updated.int64Value == Self.milliseconds(asset.modificationDate?.timeIntervalSince1970)
                else { valid = false; stop.pointee = true; return }
            }
            guard valid else {
                DispatchQueue.main.async {
                    self.deleting = false
                    reply(Self.failed("stale"))
                }
                return
            }
            PHPhotoLibrary.shared().performChanges {
                PHAssetChangeRequest.deleteAssets(assets)
            } completionHandler: { success, error in
                DispatchQueue.main.async {
                    self.deleting = false
                    let cancelled = (error as? PHPhotosError)?.code == .userCancelled
                    reply(["removed": success ? ids : [], "cancelled": cancelled] as [String: Any])
                }
            }
        }
    }

    // A damaged video can have a non-finite size, which traps on Int conversion.
    private static func dimension(_ value: CGFloat?) -> Int {
        guard let value, value.isFinite, value > 0, value <= CGFloat(Int32.max) else { return 0 }
        return Int(value)
    }

    private static func milliseconds(_ seconds: Double?) -> Int64 {
        guard let seconds, seconds.isFinite, seconds > 0, seconds < 1e12 else { return 0 }
        return Int64((seconds * 1000).rounded())
    }

    private func page(_ args: [String: Any], _ reply: @escaping FlutterResult) {
        guard let snapshot, args["revision"] as? Int == revision else {
            DispatchQueue.main.async { reply(Self.failed("stale")) }
            return
        }
        let start = min(snapshot.count, max(0, args["start"] as? Int ?? 0))
        let end = min(snapshot.count, start + max(1, min(256, args["limit"] as? Int ?? 120)))
        let items: [[String: Any]] = (start..<end).map { index in
            autoreleasepool {
                let asset = snapshot.object(at: index)
                let resource = PHAssetResource.assetResources(for: asset).first {
                    $0.type == .video || $0.type == .fullSizeVideo
                }
                var added = asset.creationDate
                if #available(iOS 26.0, *) { added = asset.addedDate ?? added }
                return [
                    "id": "ph:" + asset.localIdentifier,
                    "name": resource?.originalFilename ?? "Video \(index + 1)",
                    "added": Self.milliseconds(added?.timeIntervalSince1970),
                    "duration": Self.milliseconds(asset.duration), "width": asset.pixelWidth,
                    "height": asset.pixelHeight,
                    "modified": Self.milliseconds(asset.modificationDate?.timeIntervalSince1970)
                ]
            }
        }
        if end == snapshot.count { self.snapshot = nil }
        DispatchQueue.main.async { reply(items) }
    }

    private func document(_ args: [String: Any]) -> URL? {
        guard let path = args["path"] as? String,
              let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
        else { return nil }
        let url = URL(fileURLWithPath: path).resolvingSymlinksInPath()
        let root = documents.appendingPathComponent("Movies").resolvingSymlinksInPath()
        return url.deletingLastPathComponent().path == root.path ? url : nil
    }

    private func asset(_ args: [String: Any]) -> PHAsset? {
        guard let id = args["id"] as? String, id.hasPrefix("ph:"),
              let video = PHAsset.fetchAssets(withLocalIdentifiers: [String(id.dropFirst(3))],
                                              options: nil).firstObject,
              video.mediaType == .video else { return nil }
        return video
    }

    private func thumbnail(_ args: [String: Any], _ reply: @escaping FlutterResult) {
        let edge = CGFloat(max(128, min(args["edge"] as? Int ?? 420, 960)))
        let size = CGSize(width: edge, height: edge * 9 / 16)
        let send: (UIImage?) -> Void = { image in
            let bytes = image?.jpegData(compressionQuality: 0.86)
            DispatchQueue.main.async { reply(bytes.map { FlutterStandardTypedData(bytes: $0) }) }
        }
        if let url = document(args) {
            let generator = AVAssetImageGenerator(asset: AVURLAsset(url: url))
            generator.appliesPreferredTrackTransform = true
            generator.maximumSize = CGSize(width: edge, height: edge)
            let frame = try? generator.copyCGImage(at: .zero, actualTime: nil)
            send(frame.map { UIImage(cgImage: $0) })
            return
        }
        guard let item = asset(args) else { send(nil); return }
        let options = PHImageRequestOptions()
        options.isNetworkAccessAllowed = false
        options.deliveryMode = .highQualityFormat
        options.resizeMode = .exact
        options.isSynchronous = true  // Executed only by the thumbnail queue.
        photos.requestImage(for: item, targetSize: size, contentMode: .aspectFill,
                            options: options) { image, _ in send(image) }
    }

    private func cancel() {
        selection = nil
        if let pendingVideo { photos.cancelImageRequest(pendingVideo) }
        pendingVideo = nil
        exporting?.cancelExport()
        exporting = nil
        let callback = selectionResult
        selectionResult = nil
        callback?(nil)
    }

    private func finish(_ id: UUID, _ response: Any?) {
        guard selection == id else { return }
        selection = nil
        pendingVideo = nil
        exporting = nil
        let callback = selectionResult
        selectionResult = nil
        callback?(response)
    }

    private func resolve(_ args: [String: Any], _ reply: @escaping FlutterResult) {
        let probe = args["probe"] as? Bool == true
        let id = UUID()
        if !probe {
            cancel()
            selection = id
            selectionResult = reply
        }
        queue.async {
            let item = self.asset(args)
            DispatchQueue.main.async {
                guard probe || self.selection == id else { return }
                guard let item else {
                    if probe { reply(nil) } else { self.finish(id, Self.failed()) }
                    return
                }
                let options = PHVideoRequestOptions()
                options.version = .current
                options.deliveryMode = .highQualityFormat
                options.isNetworkAccessAllowed = !probe && args["download"] as? Bool == true
                let request = self.photos.requestAVAsset(forVideo: item, options: options) {
                    movie, _, details in
                    DispatchQueue.main.async {
                        let file = (movie as? AVURLAsset)?.url
                        if probe {
                            reply(file?.isFileURL == true ? file?.path : nil)
                            return
                        }
                        guard self.selection == id else { return }
                        self.pendingVideo = nil
                        if let file, file.isFileURL {
                            self.finish(id, file.path)
                        } else if let movie {
                            self.exportEdits(movie, selection: id)
                        } else {
                            let cloud = details?[PHImageResultIsInCloudKey] as? Bool == true
                            self.finish(id, Self.failed(cloud ? "cloud" : "unavailable"))
                        }
                    }
                }
                if !probe { self.pendingVideo = request }
            }
        }
    }

    // A trimmed or slow-motion asset can be an AVComposition rather than a
    // file. Preserve edits with a temporary passthrough export on explicit play.
    private func exportEdits(_ movie: AVAsset, selection id: UUID) {
        guard let session = AVAssetExportSession(asset: movie, presetName: AVAssetExportPresetPassthrough),
              session.supportedFileTypes.contains(.mov) else { finish(id, Self.failed()); return }
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("luma-session")
        do { try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true) }
        catch { finish(id, Self.failed()); return }
        let output = folder.appendingPathComponent(id.uuidString).appendingPathExtension("mov")
        session.outputFileType = .mov
        session.outputURL = output
        exporting = session
        session.exportAsynchronously {
            DispatchQueue.main.async {
                guard session.status == .completed, self.selection == id else {
                    try? FileManager.default.removeItem(at: output)
                    self.finish(id, Self.failed())
                    return
                }
                self.finish(id, output.path)
            }
        }
    }
}
