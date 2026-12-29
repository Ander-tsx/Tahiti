import SwiftUI
import TahitiUI

/// Places widgets in order, each in the first gap where it fits.
struct WidgetPacking: Equatable {
    struct Cell: Hashable {
        var column: Int
        var row: Int
    }

    static let columns = 4

    private(set) var origins: [Cell] = []
    private(set) var rows = 0

    init(_ sizes: [WidgetSize]) {
        var taken: Set<Cell> = []
        for size in sizes {
            let origin = Self.firstGap(for: size, taken: taken)
            taken.formUnion(Self.cells(of: size, at: origin))
            origins.append(origin)
            rows = max(rows, origin.row + size.rows)
        }
    }

    var height: CGFloat { max(
        CGFloat(rows) * (WidgetSize.cell.height + IslandMetrics.spacing) - IslandMetrics.spacing,
        0
    ) }

    private static func firstGap(for size: WidgetSize, taken: Set<Cell>) -> Cell {
        var row = 0
        while true {
            for column in 0 ... columns - size.columns {
                let origin = Cell(column: column, row: row)
                if taken.isDisjoint(with: cells(of: size, at: origin)) { return origin }
            }
            row += 1
        }
    }

    private static func cells(of size: WidgetSize, at origin: Cell) -> [Cell] {
        (0 ..< size.rows).flatMap { row in
            (0 ..< size.columns).map { Cell(column: origin.column + $0, row: origin.row + row) }
        }
    }
}

struct WidgetGrid: Layout {
    let sizes: [WidgetSize]

    func sizeThatFits(proposal _: ProposedViewSize, subviews _: Subviews, cache _: inout ()) -> CGSize {
        CGSize(width: IslandMetrics.contentSize.width, height: WidgetPacking(sizes).height)
    }

    func placeSubviews(in bounds: CGRect, proposal _: ProposedViewSize, subviews: Subviews, cache _: inout ()) {
        let origins = WidgetPacking(sizes).origins
        for (index, subview) in subviews.enumerated() where origins.indices.contains(index) {
            let step = CGSize(
                width: WidgetSize.cell.width + IslandMetrics.spacing,
                height: WidgetSize.cell.height + IslandMetrics.spacing
            )
            subview.place(
                at: CGPoint(
                    x: bounds.minX + CGFloat(origins[index].column) * step.width,
                    y: bounds.minY + CGFloat(origins[index].row) * step.height
                ),
                proposal: ProposedViewSize(sizes[index].size)
            )
        }
    }
}
