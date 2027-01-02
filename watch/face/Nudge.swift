
// ------------------------------------------------------------------ Blood's addition (watch/face): what the watch still lacks to hear of its iPhone's ask

/// On the first page, one at a time, until it is done or the person says [Not now], which ends that offer for good: notices allowed, and our complication on the face,
/// which lets the iPhone wake this app at once. It knows nothing of a vault.
@MainActor private final class Nudge: ObservableObject {
    enum Page: String { case notices, face }
    @Published var page: Page?
    @Published private var face = false
    @Published private var over = Set(["notices", "face"].filter { UserDefaults.standard.bool(forKey: $0 + "Done") })

    func lacks(_ model: WatchModel) -> Page? {
        if model.helps.isEmpty { return nil }
        return model.silent && !over.contains("notices") ? .notices : face && !over.contains("face") ? .face : nil
    }
    /// Asked every two seconds while the app is in front, so that an offer and its page go by themselves. Only a clear answer offers anything: an error is not "not there".
    func look(_ model: WatchModel) {
        UNUserNotificationCenter.current().getNotificationSettings { s in
            let now = s.authorizationStatus
            Task { @MainActor in
                if now == .denied, !model.silent { model.silent = true }
                if now == .authorized || now == .provisional {
                    if model.silent { model.silent = false }
                    if self.page == .notices { self.page = nil }
                }
            }
        }
        guard !over.contains("face"), let at = Bundle.main.builtInPlugInsURL, FileManager.default.fileExists(atPath: at.appendingPathComponent("VultiFace.appex").path) else { return }
        WidgetCenter.shared.getCurrentConfigurations { got in
            guard case .success(let all) = got else { return }
            // Once seen on a face it is never offered again: whoever takes it off wants it so.
            Task { @MainActor in if !all.isEmpty { self.end(.face) } else if !self.face { self.face = true } }
        }
    }
    /// For good.
    func end(_ offer: Page) { UserDefaults.standard.set(true, forKey: offer.rawValue + "Done"); over.insert(offer.rawValue); if page == offer { page = nil } }
    /// The system asks once. After a no only its own settings change that, and no app can open them on a watch.
    func open(_ offer: Page, _ model: WatchModel) {
        if offer == .face { page = .face; return }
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
    let text: String, no: () -> Void, done: () -> Void
    var body: some View {
        Middle {
            Text(text).font(.footnote).multilineTextAlignment(.center).lineLimit(7).minimumScaleFactor(0.7)
            HStack(spacing: 6) {
                Pill(text: tr("Not now"), strong: false, act: no)
                Pill(text: tr("Done"), strong: true, act: done)
            }
        }
    }
}
