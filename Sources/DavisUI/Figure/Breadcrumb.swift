import DavisCore
import DavisPlot
import SwiftUI

/// Subtle 22 pt breadcrumb bar at the top of the figure editor (UI §8.2, mockup 01-main-window).
public struct FigureBreadcrumb: View {
    let figure: Figure
    @Bindable var selection: CanvasSelection
    let onSelect: (ElementRef) -> Void

    public var body: some View {
        let segments = selection.breadcrumbs(in: figure)
        let firstID = segments.first?.id ?? ""
        let lastID = segments.last?.id ?? ""
        HStack(spacing: DS.Space.xs) {
            ForEach(segments, id: \.id) { (seg: BreadcrumbSegment) in
                if seg.id != firstID {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 8, weight: .semibold))
                        .foregroundStyle(DS.tertiaryLabel)
                }
                Button {
                    selection.select(seg.element)
                    onSelect(seg.element)
                } label: {
                    Text(seg.title)
                        .font(DS.Fonts.status)
                        .foregroundStyle(seg.id == lastID ? DS.label : DS.secondaryLabel)
                }
                .buttonStyle(.plain)
            }
            Spacer()
        }
        .padding(.horizontal, DS.Space.l)
        .frame(height: DS.Size.statusBar)
        .background(DS.windowBackground)
        .overlay(alignment: .bottom) {
            Rectangle().fill(DS.separator).frame(height: 1)
        }
    }
}
