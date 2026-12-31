import SwiftUI
import PhotosUI
import UIKit

/// Photos are stored as JPEG files in Documents/photos; bookings keep their file names.
enum PhotoStore {
    private static var folder: URL {
        let url = URL.documentsDirectory.appending(path: "photos")
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    static func save(_ data: Data) -> String? {
        guard let image = UIImage(data: data) else { return nil }
        let maxSide: CGFloat = 1400
        let scale = min(1, maxSide / max(image.size.width, image.size.height))
        let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        let resized = UIGraphicsImageRenderer(size: size).image { _ in image.draw(in: CGRect(origin: .zero, size: size)) }
        guard let jpeg = resized.jpegData(compressionQuality: 0.72) else { return nil }
        let name = "\(UUID().uuidString).jpg"
        do {
            try jpeg.write(to: folder.appending(path: name), options: .atomic)
            return name
        } catch {
            return nil
        }
    }

    static func image(_ name: String) -> UIImage? {
        UIImage(contentsOfFile: folder.appending(path: name).path())
    }
}

/// Renders a stored photo, or an illustrative stand-in for the demo data.
struct PhotoThumb: View {
    let name: String
    var height: CGFloat = 90

    var body: some View {
        Color.cardHigh
            .frame(height: height)
            .frame(maxWidth: .infinity)
            .overlay {
                if name == "demo-before" {
                    Image("svc_interieur").resizable().scaledToFill()
                        .saturation(0.15).brightness(-0.18)
                        .overlay(Color(hex: 0x6B4F2A).opacity(0.35))
                        .allowsHitTesting(false)
                } else if name == "demo-after" {
                    Image("svc_detailing").resizable().scaledToFill().allowsHitTesting(false)
                } else if let ui = PhotoStore.image(name) {
                    Image(uiImage: ui).resizable().scaledToFill().allowsHitTesting(false)
                } else {
                    Image(systemName: "photo").foregroundStyle(Color.inkMuted)
                }
            }
            .clipShape(.rect(cornerRadius: 12))
    }
}

/// Grid of photos with an optional add button (photo library).
struct PhotoGrid: View {
    let photos: [String]
    var max: Int = 6
    var onAdd: (([String]) -> Void)? = nil
    @State private var picked: [PhotosPickerItem] = []
    @State private var viewing: String?

    var body: some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
            ForEach(photos, id: \.self) { p in
                Button { viewing = p } label: { PhotoThumb(name: p) }
                    .buttonStyle(PressableStyle())
            }
            if let onAdd, photos.count < max {
                PhotosPicker(selection: $picked, maxSelectionCount: max - photos.count, matching: .images) {
                    RoundedRectangle(cornerRadius: 12)
                        .strokeBorder(LinearGradient.signatureDiagonal, style: StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
                        .frame(height: 90)
                        .overlay {
                            VStack(spacing: 4) {
                                Image(systemName: "camera.fill").foregroundStyle(Color.neonCyan)
                                Text("Ajouter").font(.body(12, weight: .semibold)).foregroundStyle(Color.ink)
                            }
                        }
                }
                .onChange(of: picked) { _, items in
                    guard !items.isEmpty else { return }
                    Task {
                        var names: [String] = []
                        for item in items {
                            if let data = try? await item.loadTransferable(type: Data.self), let name = PhotoStore.save(data) {
                                names.append(name)
                            }
                        }
                        picked = []
                        if !names.isEmpty { onAdd(names) }
                    }
                }
            }
        }
        .fullScreenCover(item: Binding(get: { viewing.map(IdentifiedString.init) }, set: { viewing = $0?.id })) { item in
            ZStack(alignment: .topTrailing) {
                Color.black.ignoresSafeArea()
                PhotoThumb(name: item.id, height: 520).padding(.vertical, 60).padding(.horizontal, 8)
                    .frame(maxHeight: .infinity)
                Button("Fermer", systemImage: "xmark") { viewing = nil }
                    .labelStyle(.iconOnly)
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(Color.ink)
                    .padding(12)
                    .background(.ultraThinMaterial, in: .circle)
                    .padding()
            }
        }
    }
}

struct IdentifiedString: Identifiable { let id: String }

/// Single photo picker button returning one stored photo name.
struct SinglePhotoButton: View {
    @Binding var photo: String?
    var label = "Ajouter une photo"
    @State private var item: PhotosPickerItem?

    var body: some View {
        HStack(spacing: 12) {
            if let photo { PhotoThumb(name: photo, height: 60).frame(width: 80) }
            PhotosPicker(selection: $item, matching: .images) {
                Label(photo == nil ? label : "Changer la photo", systemImage: "camera")
            }
        }
        .onChange(of: item) { _, newItem in
            guard let newItem else { return }
            Task {
                if let data = try? await newItem.loadTransferable(type: Data.self), let name = PhotoStore.save(data) {
                    photo = name
                }
                item = nil
            }
        }
    }
}
