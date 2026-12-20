import PhotosUI
import SwiftUI
import UIKit
import UniformTypeIdentifiers

/// Modern Apple Photos & Albums picker supporting multi-selection and reliable HEIC/iCloud loading.
struct PhotoLibraryPickerView: UIViewControllerRepresentable {
    var selectionLimit: Int = 4
    let onImagesPicked: ([Data]) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func makeUIViewController(context: Context) -> PHPickerViewController {
        var config = PHPickerConfiguration()
        config.filter = .images
        config.selectionLimit = selectionLimit
        config.preferredAssetRepresentationMode = .compatible

        let picker = PHPickerViewController(configuration: config)
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ uiViewController: PHPickerViewController, context: Context) {}

    final class Coordinator: NSObject, PHPickerViewControllerDelegate {
        private let parent: PhotoLibraryPickerView

        init(_ parent: PhotoLibraryPickerView) {
            self.parent = parent
        }

        func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
            picker.dismiss(animated: true)
            guard !results.isEmpty else { return }

            let group = DispatchGroup()
            let lock = NSLock()
            var orderedResults: [(Int, Data)] = []

            for (index, result) in results.enumerated() {
                let provider = result.itemProvider
                group.enter()

                if provider.canLoadObject(ofClass: UIImage.self) {
                    provider.loadObject(ofClass: UIImage.self) { object, _ in
                        defer { group.leave() }
                        if let image = object as? UIImage,
                           let compressed = ImageUtils.compressForGemini(image) {
                            lock.lock()
                            orderedResults.append((index, compressed))
                            lock.unlock()
                        }
                    }
                } else if provider.hasItemConformingToTypeIdentifier(UTType.image.identifier) {
                    provider.loadDataRepresentation(forTypeIdentifier: UTType.image.identifier) { data, _ in
                        defer { group.leave() }
                        if let data {
                            let compressed = ImageUtils.compressDataForGemini(data)
                            lock.lock()
                            orderedResults.append((index, compressed))
                            lock.unlock()
                        }
                    }
                } else {
                    group.leave()
                }
            }

            group.notify(queue: .main) {
                let sortedData = orderedResults
                    .sorted { $0.0 < $1.0 }
                    .map { $0.1 }
                if !sortedData.isEmpty {
                    self.parent.onImagesPicked(sortedData)
                }
            }
        }
    }
}

/// Classic iOS Album browser opening directly into the phone's Albums list.
struct AlbumPickerView: UIViewControllerRepresentable {
    @Environment(\.dismiss) private var dismiss
    let onImagePicked: (Data) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .photoLibrary
        picker.allowsEditing = false
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}

    final class Coordinator: NSObject, UINavigationControllerDelegate, UIImagePickerControllerDelegate {
        private let parent: AlbumPickerView

        init(_ parent: AlbumPickerView) {
            self.parent = parent
        }

        func imagePickerController(
            _ picker: UIImagePickerController,
            didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]
        ) {
            if let image = info[.originalImage] as? UIImage,
               let compressed = ImageUtils.compressForGemini(image) {
                parent.onImagePicked(compressed)
            }
            parent.dismiss()
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            parent.dismiss()
        }
    }
}
