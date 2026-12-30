import SwiftUI
import AppKit
import ServiceManagement
import ApplicationServices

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

/// Fängt die gewählte Maustaste systemweit ab. Mit der Freigabe „Bedienungshilfen“ wird der Klick
/// geschluckt (kein neuer Tab im Browser), ohne Freigabe wird er nur mitgehört.
@MainActor
final class MausAusloeser {
    static let shared = MausAusloeser()
    private var global: Any?
    private var lokal: Any?
    private var tap: CFMachPort?
    private var quelle: CFRunLoopSource?
    private var pruefTimer: Timer?

    func start() {
        guard Einstellungen.maustaste != .aus else { return }
        if !starteTap() {
            starteMonitor()
            // Freigabe einmal erfragen und danach still nachsehen, ob sie erteilt wurde
            let opt = ["AXTrustedCheckOptionPrompt": true] as CFDictionary
            _ = AXIsProcessTrustedWithOptions(opt)
            pruefTimer = Timer.scheduledTimer(withTimeInterval: 3, repeats: true) { [weak self] t in
                MainActor.assumeIsolated {
                    guard let self, AXIsProcessTrusted() else { return }
                    t.invalidate()
                    self.stoppeMonitor()
                    _ = self.starteTap()
                }
            }
        }
    }

    /// Nach Änderung in den Einstellungen neu einrichten
    func neu() {
        stoppeMonitor()
        if let tap { CGEvent.tapEnable(tap: tap, enable: false) }
        if let quelle { CFRunLoopRemoveSource(CFRunLoopGetMain(), quelle, .commonModes) }
        tap = nil; quelle = nil
        pruefTimer?.invalidate(); pruefTimer = nil
        start()
    }

    private func starteTap() -> Bool {
        guard AXIsProcessTrusted() else { return false }
        let maske = (1 << CGEventType.otherMouseDown.rawValue) | (1 << CGEventType.otherMouseUp.rawValue)
        let rueckruf: CGEventTapCallBack = { _, typ, event, _ in
            if typ == .tapDisabledByTimeout || typ == .tapDisabledByUserInput {
                DispatchQueue.main.async { MainActor.assumeIsolated { MausAusloeser.shared.wiederAn() } }
                return Unmanaged.passUnretained(event)
            }
            let taste = Int(event.getIntegerValueField(.mouseEventButtonNumber))
            let gewaehlt = UserDefaults.standard.integer(forKey: Schluessel.maustaste)
            guard gewaehlt != 0, taste == gewaehlt else { return Unmanaged.passUnretained(event) }
            if typ == .otherMouseDown {
                DispatchQueue.main.async {
                    MainActor.assumeIsolated { AufnahmeSteuerung.shared.schnellAusschnitt() }
                }
            }
            return nil   // Klick schlucken
        }
        guard let t = CGEvent.tapCreate(tap: .cgSessionEventTap, place: .headInsertEventTap,
                                        options: .defaultTap, eventsOfInterest: CGEventMask(maske),
                                        callback: rueckruf, userInfo: nil) else { return false }
        let q = CFMachPortCreateRunLoopSource(nil, t, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), q, .commonModes)
        CGEvent.tapEnable(tap: t, enable: true)
        tap = t
        quelle = q
        return true
    }

    fileprivate func wiederAn() {
        if let tap { CGEvent.tapEnable(tap: tap, enable: true) }
    }

    private func starteMonitor() {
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

    private func stoppeMonitor() {
        if let global { NSEvent.removeMonitor(global) }
        if let lokal { NSEvent.removeMonitor(lokal) }
        global = nil; lokal = nil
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
