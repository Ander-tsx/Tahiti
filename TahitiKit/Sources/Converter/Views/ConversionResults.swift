import SwiftUI
import TahitiUI

struct ConversionProgress: View {
    let progress: Double
    let cancel: () -> Void

    var body: some View {
        VStack(spacing: 14) {
            Text("Converting…")
                .font(.system(size: 14, weight: .semibold))
            Capsule()
                .fill(IslandPalette.fillHover)
                .overlay(alignment: .leading) {
                    GeometryReader { proxy in
                        Capsule()
                            .fill(IslandPalette.accentTint)
                            .frame(width: max(proxy.size.width * progress, 6))
                    }
                }
                .frame(width: 260, height: 6)
                .animation(.smooth, value: progress)
            Button("Cancel", action: cancel)
                .buttonStyle(IslandButtonStyle())
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityElement(children: .contain)
        .accessibilityValue(Text(progress, format: .percent.precision(.fractionLength(0))))
    }
}

struct ConversionResults: View {
    let controller: ConverterController
    let results: [URL]

    var body: some View {
        HStack(spacing: 18) {
            card
                .overlay { FileDragSurface(files: results, onDragChange: controller.setDragging) }
                .help("Drag it wherever you need it")
            VStack(alignment: .leading, spacing: 8) {
                VStack(alignment: .leading, spacing: 3) {
                    Label("Ready", systemImage: "checkmark.circle.fill")
                        .font(.system(size: 14, weight: .semibold))
                        .symbolRenderingMode(.palette)
                        .foregroundStyle(.white, .green)
                    Text(verbatim: controller.message ?? String(localized: "Drag it wherever you need it"))
                        .font(.system(size: 11))
                        .foregroundStyle(controller.message == nil ? IslandPalette.secondary : IslandPalette.warm)
                        .lineLimit(2)
                        .help(controller.message ?? "")
                }
                Spacer(minLength: 0)
                HStack(spacing: 8) {
                    Button("Save…", action: controller.saveResults)
                    Button("Copy", action: controller.copyResults)
                }
                Button("Convert Something Else", action: controller.clear)
            }
            .buttonStyle(IslandButtonStyle())
            .padding(.vertical, 8)
            .frame(width: 190, alignment: .leading)
        }
    }

    private var card: some View {
        VStack(spacing: 6) {
            ZStack {
                ForEach(Array(results.prefix(3).enumerated().reversed()), id: \.element) { index, file in
                    FileIcon(file: file, side: 76)
                        .rotationEffect(.degrees(Double(index) * 9))
                        .offset(x: Double(index) * 12)
                }
            }
            if results.count == 1, let file = results.first {
                Text(verbatim: file.lastPathComponent)
                    .font(.system(size: 12, weight: .medium))
                    .lineLimit(1)
                    .truncationMode(.middle)
                FileSize(file: file)
            } else {
                Text("\(results.count) files")
                    .font(.system(size: 12, weight: .medium))
            }
        }
        .padding(.horizontal, 14)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .islandCard()
    }
}
