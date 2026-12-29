import SwiftUI
import TahitiUI

struct ConverterView: View {
    let controller: ConverterController
    @State private var isTargeted = false

    var body: some View {
        Group {
            switch controller.phase {
            case .choosing where controller.files.isEmpty: DropZone(controller: controller, isTargeted: isTargeted)
            case .choosing: FormatChooser(controller: controller, isTargeted: isTargeted)
            case let .converting(progress): ConversionProgress(progress: progress, cancel: controller.cancel)
            case let .finished(results): ConversionResults(controller: controller, results: results)
            }
        }
        .padding(.vertical, 6)
        .frame(width: IslandMetrics.contentSize.width, height: IslandMetrics.contentSize.height)
        .dropDestination(for: URL.self) { urls, _ in
            let files = urls.filter(\.isFileURL)
            if !files.isEmpty { controller.receive(files) }
            return !files.isEmpty
        } isTargeted: {
            isTargeted = $0
        }
        .animation(IslandMotion.content, value: isTargeted)
    }
}

private struct DropZone: View {
    let controller: ConverterController
    let isTargeted: Bool

    var body: some View {
        VStack(spacing: 7) {
            Image(systemName: "square.and.arrow.down")
                .font(.system(size: 26, weight: .light))
                .foregroundStyle(isTargeted ? IslandPalette.primary : IslandPalette.accentTint)
                .offset(y: isTargeted ? 3 : 0)
            Text(isTargeted ? "Drop to convert" : "Drop files here")
                .font(.system(size: 14, weight: .semibold))
            Text(controller.message ?? String(localized: "Images, PDFs, documents, tables, audio and video"))
                .font(.system(size: 11))
                .foregroundStyle(controller.message == nil ? IslandPalette.secondary : IslandPalette.warm)
                .lineLimit(1)
            Button("Choose Files…", action: controller.chooseFiles)
                .buttonStyle(IslandButtonStyle())
                .padding(.top, 5)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(
            isTargeted ? IslandPalette.accent.opacity(0.45) : IslandPalette.fill.opacity(0.4),
            in: .rect(cornerRadius: IslandMetrics.cardRadius, style: .continuous)
        )
        .overlay {
            RoundedRectangle(cornerRadius: IslandMetrics.cardRadius, style: .continuous)
                .strokeBorder(
                    isTargeted ? IslandPalette.accentTint : IslandPalette.tertiary,
                    style: StrokeStyle(lineWidth: 1.5, dash: [6, 5])
                )
        }
    }
}

private struct FormatChooser: View {
    @Bindable var controller: ConverterController
    let isTargeted: Bool

    var body: some View {
        HStack(spacing: IslandMetrics.spacing) {
            fileList
                .frame(width: 196)
            VStack(alignment: .leading, spacing: 10) {
                if controller.formats.isEmpty {
                    Spacer(minLength: 0)
                } else {
                    formatGrid
                }
                if let message = controller.message {
                    Text(verbatim: message)
                        .font(.system(size: 11))
                        .foregroundStyle(IslandPalette.warm)
                        .lineLimit(2)
                        .help(message)
                }
                HStack(spacing: 10) {
                    if controller.format?.isLossy ?? false { QualityPicker(quality: $controller.settings.quality) }
                    Spacer(minLength: 0)
                    Button("Convert", action: controller.start)
                        .buttonStyle(IslandButtonStyle(isProminent: true))
                        .disabled(controller.format == nil)
                }
            }
        }
    }

    private var formatGrid: some View {
        ScrollView(showsIndicators: false) {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 4), spacing: 6) {
                ForEach(controller.formats) { format in
                    FormatButton(format: format, isSelected: format == controller.format) { controller.format = format }
                }
            }
        }
        .frame(maxHeight: .infinity, alignment: .top)
    }

    private var fileList: some View {
        VStack(spacing: 4) {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 2) {
                    ForEach(controller.files, id: \.self) { file in
                        FileRow(file: file) { controller.remove(file) }
                    }
                }
            }
            HStack(spacing: 2) {
                Button("Add Files…", systemImage: "plus", action: controller.chooseFiles)
                    .help("Add Files…")
                Spacer()
                Button("Remove All", systemImage: "trash", action: controller.clear)
                    .help("Remove All")
            }
            .buttonStyle(IslandIconButtonStyle(size: CGSize(width: 26, height: 24)))
            .font(.system(size: 12))
        }
        .padding(6)
        .islandCard()
        .overlay {
            if isTargeted {
                RoundedRectangle(cornerRadius: IslandMetrics.cardRadius, style: .continuous)
                    .strokeBorder(IslandPalette.accentTint, lineWidth: 1.5)
            }
        }
    }
}

private struct FileRow: View {
    let file: URL
    let onRemove: () -> Void
    @State private var isHovered = false

    var body: some View {
        HStack(spacing: 7) {
            FileIcon(file: file, side: 24)
            VStack(alignment: .leading, spacing: 0) {
                Text(verbatim: file.lastPathComponent)
                    .font(.system(size: 11, weight: .medium))
                    .lineLimit(1)
                    .truncationMode(.middle)
                FileSize(file: file)
            }
            Spacer(minLength: 0)
            if isHovered {
                Button("Remove", systemImage: "xmark", action: onRemove)
                    .buttonStyle(IslandIconButtonStyle(size: CGSize(width: 20, height: 20)))
                    .font(.system(size: 9, weight: .bold))
            }
        }
        .padding(.horizontal, 5)
        .frame(height: 34)
        .contentShape(.rect)
        .onHover { isHovered = $0 }
        .help(file.lastPathComponent)
    }
}

struct FileIcon: View {
    let file: URL
    let side: CGFloat

    var body: some View {
        Image(nsImage: NSWorkspace.shared.icon(forFile: file.path))
            .resizable()
            .frame(width: side, height: side)
            .accessibilityHidden(true)
    }
}

struct FileSize: View {
    let file: URL

    var body: some View {
        if let size = try? file.resourceValues(forKeys: [.fileSizeKey]).fileSize {
            Text(Int64(size), format: .byteCount(style: .file))
                .font(.system(size: 10).monospacedDigit())
                .foregroundStyle(IslandPalette.secondary)
        }
    }
}

private struct FormatButton: View {
    let format: FileFormat
    let isSelected: Bool
    let action: () -> Void
    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            Text(verbatim: format.title)
                .font(.system(size: 11, weight: .semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .foregroundStyle(IslandPalette.primary)
                .padding(.horizontal, 5)
                .frame(maxWidth: .infinity)
                .frame(height: 30)
                .background(background, in: .rect(cornerRadius: IslandMetrics.controlRadius, style: .continuous))
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
        .animation(IslandMotion.press, value: isHovered)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var background: Color {
        if isSelected { return IslandPalette.accent }
        return isHovered ? IslandPalette.fillHover : IslandPalette.fill
    }
}

private struct QualityPicker: View {
    @Binding var quality: Quality

    var body: some View {
        HStack(spacing: 2) {
            ForEach(Quality.allCases, id: \.self) { option in
                Button {
                    quality = option
                } label: {
                    Text(verbatim: option.title)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(option == quality ? IslandPalette.primary : IslandPalette.secondary)
                        .padding(.horizontal, 8)
                        .frame(height: 22)
                        .background(option == quality ? IslandPalette.fillHover : .clear, in: .capsule)
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(option == quality ? .isSelected : [])
            }
        }
        .padding(2)
        .background(IslandPalette.fill, in: .capsule)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Quality")
    }
}

extension Quality {
    var title: String {
        switch self {
        case .small: String(localized: "Small")
        case .balanced: String(localized: "Balanced")
        case .best: String(localized: "Best")
        }
    }
}
