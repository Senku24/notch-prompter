import SwiftUI

/// First run: what it does, the three ways to control it, and the honest part about sharing.
struct WelcomeView: View {
    let model: AppModel
    let write: () -> Void
    let practice: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            HStack(spacing: 16) {
                Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 64, height: 64).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 4) {
                    Text(L.welcomeTitle).font(.title.weight(.semibold)).fixedSize(horizontal: false, vertical: true)
                    Text(L.welcomeIntro).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
            }
            Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 12) {
                GridRow { keys(.toggle); Text(L.welcomeToggle) }
                GridRow { keys(.pause); Text(L.welcomePause) }
                GridRow { Keycap(L.scrollWord).gridColumnAlignment(.trailing); Text(L.welcomeScroll) }
            }
            .fixedSize(horizontal: false, vertical: true)
            Label(L.sharingNote, systemImage: "rectangle.inset.filled.and.person.filled")
                .foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            HStack {
                Spacer()
                Button(L.writeScript, action: write)
                Button(L.tryPractice, action: practice).buttonStyle(.borderedProminent).keyboardShortcut(.defaultAction)
            }
            .controlSize(.large)
        }
        .padding([.horizontal, .bottom], 28).padding(.top, 4)
        .frame(width: 540)
    }

    private func keys(_ action: HotKeyAction) -> some View {
        HStack(spacing: 4) { ForEach((model.hotKeys[action] ?? action.defaultKey).symbols, id: \.self) { Keycap($0) } }
            .accessibilityElement(children: .combine)
    }
}

private struct Keycap: View {
    let text: String
    init(_ text: String) { self.text = text }
    var body: some View {
        Text(text).font(.body.weight(.medium)).padding(.horizontal, 7).frame(minWidth: 26, minHeight: 26)
            .background(RoundedRectangle(cornerRadius: 6).fill(.quaternary))
    }
}
