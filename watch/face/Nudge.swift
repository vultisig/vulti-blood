
// ------------------------------------------------------------------ Blood's addition (watch/face): what the watch still lacks to hear of its iPhone's ask

/// On the first page until it is done: notices allowed, and our complication on the face, which lets the iPhone wake this app at once. It knows nothing of a vault.
@MainActor private final class Nudge: ObservableObject {
    enum Page { case notices, face }
    @Published var page: Page?
    @Published private(set) var face = false
    private static let done = "faceDone"

    /// Only in an app that has the complication, and until it is on a face, or the person says so: the system does not tell it surely.
    func look() {
        guard !UserDefaults.standard.bool(forKey: Self.done), let at = Bundle.main.builtInPlugInsURL,
              FileManager.default.fileExists(atPath: at.appendingPathComponent("VultiFace.appex").path) else { face = false; return }
        WidgetCenter.shared.getCurrentConfigurations { got in
            let there = !((try? got.get()) ?? []).isEmpty
            Task { @MainActor in self.face = !there }
        }
    }
    func faceDone() { UserDefaults.standard.set(true, forKey: Self.done); face = false; page = nil }
    /// The system asks once. After a no only its own settings change that, and no app can open them on a watch.
    func allow(_ model: WatchModel) {
        UNUserNotificationCenter.current().getNotificationSettings { s in
            let asked = s.authorizationStatus != .notDetermined
            Task { @MainActor in
                if asked { self.page = .notices; return }
                let yes = (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])) ?? false
                model.silent = !yes
            }
        }
    }
}

private struct Pill: View {
    let text: String, strong: Bool
    let act: () -> Void
    var body: some View {
        Button(action: act) {
            Text(text).font(.footnote.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.6)
                .foregroundStyle(strong ? .black : gold)
                .padding(.horizontal, 10).frame(maxWidth: .infinity, minHeight: 32)
                .background(strong ? gold : Color(white: 0.17), in: Capsule()).contentShape(Capsule())
        }
        .buttonStyle(.plain)
    }
}

private struct HowTo: View {
    let text: String, done: () -> Void
    var body: some View {
        Middle {
            Text(text).font(.footnote).multilineTextAlignment(.center).lineLimit(7).minimumScaleFactor(0.7)
            Pill(text: tr("Done"), strong: true, act: done)
        }
    }
}
