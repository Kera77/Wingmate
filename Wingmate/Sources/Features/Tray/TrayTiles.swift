import AppKit
import SwiftUI

/// The Tray's grid with one tile clicked wider (spec FT-58): it takes the room its file's name needs on two
/// lines from the others in its row, so nothing moves down and the tile stays under the pointer.
struct TrayTiles {
    /// The other tiles in the row stay at least this wide.
    static let narrowest: CGFloat = 60
    private static let spacing: CGFloat = 8
    /// The cell's padding on both sides.
    private static let padding: CGFloat = 8
    private static let nameWidth: CGFloat = 90

    let columns: [GridItem]
    let count: Int
    let width: CGFloat
    /// The wide tile's place among the files, and what each other tile in its row gives.
    private(set) var wide: Int?
    private(set) var given: CGFloat = 0

    /// - Parameter nameWidth: the width the clicked file's name needs.
    init(in gridWidth: CGFloat, wide: Int?, nameWidth: CGFloat) {
        columns = SharpGrid.columns(minimum: 98, spacing: Self.spacing, in: gridWidth, alignment: .top)
        count = columns.count
        width = max(((gridWidth - Self.spacing * CGFloat(count - 1)) / CGFloat(count)).rounded(.down), 1)
        guard let wide, count > 1 else { return }
        self.wide = wide
        let extra = max(nameWidth + Self.padding - width, 0)
        given = min((extra / CGFloat(count - 1)).rounded(.up), max(width - Self.narrowest, 0).rounded(.down))
    }

    init(in gridWidth: CGFloat, files: [URL], wide: URL?) {
        self.init(
            in: gridWidth, wide: wide.flatMap(files.firstIndex), nameWidth: wide.map { Self.nameWidth($0.lastPathComponent) } ?? 0
        )
    }

    private func isInWideRow(_ index: Int) -> Bool { wide.map { $0 / count == index / count } ?? false }

    func width(at index: Int) -> CGFloat {
        guard isInWideRow(index) else { return width }
        return index == wide ? width + given * CGFloat(count - 1) : width - given
    }

    /// From its own column's left edge.
    func shift(at index: Int) -> CGFloat {
        guard let wide, isInWideRow(index) else { return 0 }
        let column = CGFloat(index % count)
        return index <= wide ? -column * given : (CGFloat(count) - column) * given
    }

    func nameWidth(at index: Int) -> CGFloat {
        let room = width(at: index) - Self.padding
        return index == wide ? max(room, Self.nameWidth) : min(room, Self.nameWidth)
    }

    /// The least width at which the name stands on two lines.
    static func nameWidth(_ name: String) -> CGFloat {
        let font = NSFont.systemFont(ofSize: 11, weight: .medium)
        let text = NSAttributedString(string: name, attributes: [.font: font])
        let height = { (width: CGFloat) in
            text.boundingRect(with: CGSize(width: width, height: .infinity), options: [.usesLineFragmentOrigin, .usesFontLeading]).height
        }
        let twoLines = height(.infinity) * 2 + 2
        var width = nameWidth
        // A little more than measured: SwiftUI breaks lines its own way.
        while width < 600, height(width - 6) > twoLines { width += 6 }
        return width
    }
}

extension View {
    /// In its column's place, as wide as the row gives it; the layout of the grid does not change.
    func trayTile(_ tiles: TrayTiles?, at index: Int) -> some View {
        frame(width: tiles?.width(at: index))
            .frame(width: tiles?.width, alignment: .leading)
            .offset(x: tiles?.shift(at: index) ?? 0)
    }
}
