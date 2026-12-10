import SwiftUI
import UIKit

/// Portada con foto en el detalle de receta (Bloque I51): la imagen llena el ancho, se desvanece hacia el fondo
/// de la app y, si hay varias fotos, se desliza entre ellas.
struct RecipeCoverHeader: View {
    /// Fotos ya resueltas, en orden.
    let images: [CoverImage]
    /// Se llama con el id de la foto visible al tocar la portada.
    let onTap: (String) -> Void

    @State private var selectedId: String?

    private static let height: CGFloat = 400

    struct CoverImage: Identifiable {
        let id: String
        let image: UIImage
    }

    private var currentIndex: Int {
        images.firstIndex(where: { $0.id == selectedId }) ?? 0
    }

    private var currentId: String {
        images.indices.contains(currentIndex) ? images[currentIndex].id : ""
    }

    private var accessibilityText: String {
        images.count > 1
            ? String(localized: "Foto de la receta, \(currentIndex + 1) de \(images.count)")
            : String(localized: "Foto de la receta")
    }

    var body: some View {
        Group {
            if images.count > 1 {
                TabView(selection: Binding(
                    get: { selectedId ?? images.first?.id },
                    set: { selectedId = $0 }
                )) {
                    ForEach(images) { item in
                        page(item.image)
                            .tag(Optional(item.id))
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: .always))
            } else if let only = images.first {
                page(only.image)
            }
        }
        .frame(height: Self.height)
        .frame(maxWidth: .infinity)
        .overlay(alignment: .bottom) {
            LinearGradient(
                colors: [.clear, Color.canvasBackground],
                startPoint: .top,
                endPoint: .bottom
            )
            .frame(height: Self.height * 0.45)
            .allowsHitTesting(false)
        }
        .contentShape(Rectangle())
        .onTapGesture { onTap(currentId) }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
        .accessibilityAddTraits(.isButton)
        .onChange(of: images.map(\.id)) { _, ids in
            if let selectedId, !ids.contains(selectedId) {
                self.selectedId = ids.first
            }
        }
    }

    private func page(_ image: UIImage) -> some View {
        Color.clear
            .overlay {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            }
            .clipped()
    }
}

#if DEBUG
private func makeCoverSample(color: UIColor) -> UIImage {
    let size = CGSize(width: 600, height: 600)
    return UIGraphicsImageRenderer(size: size).image { ctx in
        color.setFill()
        ctx.fill(CGRect(origin: .zero, size: size))
    }
}

#Preview("Una foto") {
    ScrollView {
        RecipeCoverHeader(
            images: [.init(id: "a", image: makeCoverSample(color: .systemOrange))],
            onTap: { _ in }
        )
        .ignoresSafeArea(edges: .top)
    }
    .background(.canvasBackground)
}

#Preview("Varias fotos") {
    ScrollView {
        RecipeCoverHeader(
            images: [
                .init(id: "a", image: makeCoverSample(color: .systemOrange)),
                .init(id: "b", image: makeCoverSample(color: .systemBrown)),
                .init(id: "c", image: makeCoverSample(color: .systemTeal))
            ],
            onTap: { _ in }
        )
        .ignoresSafeArea(edges: .top)
    }
    .background(.canvasBackground)
}
#endif
