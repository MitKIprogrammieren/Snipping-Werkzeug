import SwiftUI
import AppKit
import ServiceManagement

// MARK: - Schnellausschnitt: sofort Bereich ziehen, ohne Leiste und ohne Fenster

extension AufnahmeSteuerung {
    /// Wie Win+Umschalt+S: Bildschirm abdunkeln, Feld aufziehen, fertig in der Zwischenablage.
    func schnellAusschnitt() {
        ausApp = false
        if Einstellungen.schnellAusschnitt {
            starte(modus: .rechteck, art: .foto, verzoegerung: 0)
        } else {
            zeigeLeiste()
        }
    }
}

// MARK: - Maustaste als Auslöser

enum Maustaste: Int, CaseIterable, Identifiable {
    case aus = 0, mitte = 2, hinten = 3, vorne = 4
    var id: Int { rawValue }
    var name: String {
        switch self {
        case .aus: return "Aus"
        case .mitte: return "Mittlere Taste (Mausrad drücken)"
        case .hinten: return "Seitentaste hinten"
        case .vorne: return "Seitentaste vorne"
        }
    }
}

@MainActor
final class MausAusloeser {
    static let shared = MausAusloeser()
    private var global: Any?
    private var lokal: Any?

    func start() {
        guard global == nil else { return }
        let pruefe: (NSEvent) -> Void = { e in
            MainActor.assumeIsolated {
                let taste = Einstellungen.maustaste
                guard taste != .aus, e.buttonNumber == taste.rawValue else { return }
                AufnahmeSteuerung.shared.schnellAusschnitt()
            }
        }
        global = NSEvent.addGlobalMonitorForEvents(matching: .otherMouseDown, handler: pruefe)
        lokal = NSEvent.addLocalMonitorForEvents(matching: .otherMouseDown) { e in pruefe(e); return e }
    }
}

// MARK: - Beim Anmelden starten

@MainActor
final class AnmeldeStart: ObservableObject {
    static let shared = AnmeldeStart()
    @Published var fehler: String?

    var an: Bool {
        get { SMAppService.mainApp.status == .enabled }
        set {
            do {
                if newValue { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
                fehler = nil
            } catch {
                fehler = "Ging nicht: \(error.localizedDescription)"
            }
            objectWillChange.send()
        }
    }

    var bindung: Binding<Bool> { Binding(get: { self.an }, set: { self.an = $0 }) }
}

// MARK: - Dock-Symbol nur zeigen, solange das Fenster offen ist

@MainActor
enum DockSymbol {
    static func fensterOffen(_ offen: Bool) {
        guard Einstellungen.nurMenueleiste else {
            NSApp.setActivationPolicy(.regular)
            return
        }
        NSApp.setActivationPolicy(offen ? .regular : .accessory)
        if offen { NSApp.activate() }
    }
}
