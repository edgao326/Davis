import DavisCore
import SwiftUI

struct ColumnNameField: View {
    let name: String
    let rename: (String) -> Result<Void, EditError>
    @FocusState private var focused: Bool
    @State private var draft: String?
    @State private var nameError: EditError?

    var body: some View {
        TextField(
            String(localized: "Column name"),
            text: Binding(get: { draft ?? name }, set: { draft = $0 })
        )
        .textFieldStyle(.roundedBorder)
        .focused($focused)
        .onSubmit { commit() }
        .onChange(of: focused) { _, focused in
            if !focused { commit() }
        }
        .alert(
            String(localized: "Column name already in use"),
            isPresented: Binding(get: { nameError != nil }, set: { if !$0 { nameError = nil } })
        ) {
            Button(String(localized: "OK"), role: .cancel) {}
        } message: {
            Text(nameError?.localizedDescription ?? "")
        }
    }

    private func commit() {
        guard let draft else { return }
        self.draft = nil
        guard draft != name else { return }
        if case .failure(let error) = rename(draft) { nameError = error }
    }
}
