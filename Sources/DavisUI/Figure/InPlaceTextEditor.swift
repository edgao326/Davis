import DavisPlot
import SwiftUI

/// Floating inline text editor for figure label markup (UI §8.2, part-3 M5).
public struct InPlaceTextEditor: View {
    @Binding var text: String
    let rect: CGRect
    let onCommit: () -> Void
    let onCancel: () -> Void
    @FocusState private var focused: Bool

    public var body: some View {
        TextField("", text: $text)
            .textFieldStyle(.roundedBorder)
            .font(DS.Fonts.body)
            .focused($focused)
            .onSubmit(onCommit)
            .onExitCommand(perform: onCancel)
            .frame(width: max(140, rect.width + 24))
            .position(x: max(90, rect.midX), y: max(24, rect.midY))
            .onAppear { focused = true }
    }
}
