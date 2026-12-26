// Prints the menu bar SwiftUI and AppKit make for an app with Vulti's commands (VultiMacApp.swift 52 to 59), then quits.
// One line an item: language, depth, action, key, title. Started by menuwords.sh, once for each language.
import SwiftUI

func dump(_ menu: NSMenu, _ depth: Int, _ language: String) {
    for i in menu.items {
        let action = i.isSeparatorItem ? "---" : i.action.map(NSStringFromSelector) ?? "-"
        print([language, "\(depth)", action, "\(i.keyEquivalentModifierMask.rawValue >> 17):\(i.keyEquivalent)", i.isHidden ? "hidden" : "shown", i.title].joined(separator: "\t"))
        if let sub = i.submenu { sub.update(); dump(sub, depth + 1, language) }
    }
}
@main struct MenuWords: App {
    init() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
            // What AppKit chose, by the bundle's languages and the person's.
            let language = Bundle.main.preferredLocalizations.first ?? "?"
            if let menu = NSApp.mainMenu { dump(menu, 0, language) } else { print("no menu") }
            exit(0)
        }
    }
    var body: some Scene {
        Window("Vulti", id: "main") { Text("menu").frame(minWidth: 460, minHeight: 600) }
            .commands {
                CommandGroup(replacing: .newItem) {}
                ImportFromDevicesCommands()
                CommandGroup(replacing: .help) { Button("Vulti Help") {}.keyboardShortcut("?", modifiers: .command) }
            }
    }
}
