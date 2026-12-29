import SwiftUI
import TahitiUI

struct NoticeView: View {
    let notice: Notice

    var body: some View {
        HStack(spacing: NoticeMetrics.spacing) {
            Image(systemName: notice.symbolName)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(notice.tint)
                .contentTransition(.symbolEffect(.replace))
                .frame(width: NoticeMetrics.symbolWidth)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: notice.level == nil ? 0 : 5) {
                if notice.level == nil {
                    title
                    detail
                } else {
                    HStack {
                        title
                        Spacer(minLength: 0)
                        detail.monospacedDigit()
                    }
                    LevelBar(level: notice.level ?? 0, tint: notice.tint)
                }
            }
            .lineLimit(1)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.leading, NoticeMetrics.leadingPadding)
        .padding(.trailing, NoticeMetrics.trailingPadding)
        .frame(height: IslandGeometry.noticeHeight)
    }

    private var title: some View {
        Text(verbatim: notice.title)
            .font(.system(size: NoticeMetrics.titleSize, weight: .semibold))
            .foregroundStyle(IslandPalette.primary)
    }

    @ViewBuilder private var detail: some View {
        if let detail = notice.detail {
            Text(verbatim: detail)
                .font(.system(size: NoticeMetrics.detailSize))
                .foregroundStyle(IslandPalette.secondary)
        }
    }
}

private struct LevelBar: View {
    let level: Double
    let tint: Color

    var body: some View {
        Capsule()
            .fill(IslandPalette.fillHover)
            .overlay(alignment: .leading) {
                GeometryReader { proxy in
                    Rectangle()
                        .fill(tint)
                        .frame(width: proxy.size.width * min(max(level, 0), 1))
                }
            }
            .clipShape(.capsule)
            .frame(height: 5)
            .animation(IslandMotion.press, value: level)
            .accessibilityElement()
            .accessibilityValue(Text(level, format: .percent.precision(.fractionLength(0))))
    }
}

/// Notices still appear while the island is open, floating over the module content.
struct NoticeToast: View {
    let notice: Notice

    var body: some View {
        HStack(spacing: 7) {
            Image(systemName: notice.symbolName)
                .foregroundStyle(notice.tint)
                .accessibilityHidden(true)
            Text(verbatim: notice.title)
                .fontWeight(.semibold)
            if let level = notice.level {
                LevelBar(level: level, tint: notice.tint)
                    .frame(width: 90)
            } else if let detail = notice.detail {
                Text(verbatim: detail)
                    .foregroundStyle(IslandPalette.secondary)
            }
        }
        .font(.system(size: 12))
        .foregroundStyle(IslandPalette.primary)
        .lineLimit(1)
        .padding(.horizontal, 13)
        .frame(height: 30)
        .frame(maxWidth: 380)
        .fixedSize(horizontal: true, vertical: false)
        .background(Color(white: 0.17), in: .capsule)
        .overlay(Capsule().strokeBorder(IslandPalette.hairline))
        .shadow(color: .black.opacity(0.5), radius: 10, y: 3)
    }
}
