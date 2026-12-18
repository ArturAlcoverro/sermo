import SwiftUI

enum DockIcon: String, CaseIterable, Identifiable {
    case ink, chalk, mist, signal, lime, cobalt, plum, titanium, jade, amber, pearl
    static let defaultIcon = DockIcon.ink
    static let preference = "dockIcon"

    var id: String { rawValue }
    var title: String {
        switch self {
        case .ink: localized("Ink")
        case .chalk: localized("Chalk")
        case .mist: localized("Mist")
        case .signal: localized("Signal")
        case .lime: localized("Lime")
        case .cobalt: localized("Cobalt")
        case .plum: localized("Plum")
        case .titanium: localized("Titanium")
        case .jade: "Jade"
        case .amber: localized("Amber")
        case .pearl: localized("Pearl")
        }
    }

    @MainActor var image: NSImage {
        if let image = NSImage(named: "Sermo-\(rawValue)") { return image }
        if let source = Bundle.main.url(forResource: "Sermo", withExtension: "icns"),
           let image = NSImage(contentsOf: source) { return image }
        return NSImage(named: NSImage.applicationIconName)!
    }

    @MainActor static func apply() {
        let defaults = UserDefaults.standard
        let saved = defaults.string(forKey: preference) ?? ""
        let icon = DockIcon(rawValue: saved) ?? defaultIcon
        if saved != icon.rawValue { defaults.set(icon.rawValue, forKey: preference) }
        NSApp.applicationIconImage = icon.image
    }
}

struct DockIconPicker: View {
    @AppStorage(DockIcon.preference) private var selection = DockIcon.defaultIcon.rawValue
    @State private var choosing = false
    private var current: DockIcon { DockIcon(rawValue: selection) ?? .defaultIcon }

    var body: some View {
        Button {
            choosing.toggle()
        } label: {
            HStack(spacing: 8) {
                Image(nsImage: current.image)
                    .resizable().interpolation(.high).frame(width: 38, height: 38)
                Text(localized("Dock icon")).fontWeight(.medium)
                Spacer()
                Text(current.title).foregroundStyle(.secondary)
                Image(systemName: "chevron.up.chevron.down").font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
            .padding(.leading, 7).padding(.trailing, 14)
            .frame(height: 50)
            .background(.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 13))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(localized("Dock icon"))
        .accessibilityValue(current.title)
        .help(localized("Change the Dock icon"))
        .popover(isPresented: $choosing, arrowEdge: .top) {
            VStack(alignment: .leading, spacing: 10) {
                Text(localized("Dock icon")).font(.headline)
                LazyVGrid(columns: Array(repeating: GridItem(.fixed(82), spacing: 6), count: 4), spacing: 6) {
                    ForEach(DockIcon.allCases) { icon in
                        let selected = icon == current
                        Button {
                            selection = icon.id
                            NSApp.applicationIconImage = icon.image
                            choosing = false
                        } label: {
                            VStack(spacing: 0) {
                                Image(nsImage: icon.image)
                                    .resizable().interpolation(.high).frame(width: 66, height: 66)
                                Text(icon.title).font(.caption.weight(selected ? .semibold : .regular))
                            }
                            .frame(width: 82, height: 89)
                            .background(selected ? Color.accentColor.opacity(0.12) : .clear,
                                        in: RoundedRectangle(cornerRadius: 12))
                            .overlay {
                                RoundedRectangle(cornerRadius: 12)
                                    .strokeBorder(selected ? Color.accentColor : .clear, lineWidth: 2)
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(icon.title)
                        .accessibilityAddTraits(selected ? .isSelected : [])
                    }
                }
                Divider()
                Text(localized("Finder uses Ink. The menu bar keeps the monochrome S."))
                    .foregroundStyle(.secondary).font(.callout).fixedSize(horizontal: false, vertical: true)
            }
            .frame(width: 346)
            .padding(16)
        }
    }
}
