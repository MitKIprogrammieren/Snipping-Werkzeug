import SwiftUI
import AppKit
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

enum Maustaste {
    /// Anzeigename für eine Tastennummer (0 = aus)
    static func name(_ n: Int) -> String {
        switch n {
        case 0: return "Aus"
        case 2: return "Mittlere Taste (Mausrad drücken)"
        case 3: return "Seitentaste hinten"
        case 4: return "Seitentaste vorne"
        default: return "Maustaste \(n + 1)"
        }
    }
    static let vorgaben = [0, 2, 3, 4]
}

/// Fängt die gewählte Maustaste systemweit ab. Mit der Freigabe „Bedienungshilfen“ wird der Klick
/// geschluckt (kein neuer Tab im Browser), ohne Freigabe wird er nur mitgehört.
@MainActor
final class MausAusloeser: ObservableObject {
    static let shared = MausAusloeser()

    /// Zuletzt gedrückte Zusatztaste – zum Nachsehen in den Einstellungen
    @Published var letzteTaste: Int?
    @Published var lerntGerade = false
    @Published var freigabe = AXIsProcessTrusted()
    @Published var abfangen = false

    private var global: Any?
    private var lokal: Any?
    private var tap: CFMachPort?
    private var quelle: CFRunLoopSource?
    private var pruefTimer: Timer?
    private var waechter: Timer?
    private var letzterAusloeser = Date.distantPast

    func start() {
        stoppe()
        freigabe = AXIsProcessTrusted()
        starteMonitor()
        if starteTap() {
            waechter = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
                MainActor.assumeIsolated {
                    guard let self, let tap = self.tap else { return }
                    if !CGEvent.tapIsEnabled(tap: tap) { CGEvent.tapEnable(tap: tap, enable: true) }
                }
            }
            return
        }
        // Still nachsehen, ob die Freigabe inzwischen erteilt wurde
        pruefTimer = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] t in
            MainActor.assumeIsolated {
                guard let self, AXIsProcessTrusted() else { return }
                t.invalidate()
                self.start()
            }
        }
    }

    func neu() { start() }

    func freigabeAnfragen() {
        let opt = ["AXTrustedCheckOptionPrompt": true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(opt)
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }

    func lernen() {
        lerntGerade = true
        letzteTaste = nil
    }

    /// Wird für jede Zusatztaste aufgerufen; true = Klick schlucken
    fileprivate func gedrueckt(_ taste: Int) -> Bool {
        letzteTaste = taste
        if lerntGerade {
            lerntGerade = false
            UserDefaults.standard.set(taste, forKey: Schluessel.maustaste)
            Kurzhinweis.zeige("\(Maustaste.name(taste)) startet jetzt den Ausschnitt")
            return true
        }
        let gewaehlt = UserDefaults.standard.integer(forKey: Schluessel.maustaste)
        guard gewaehlt != 0, taste == gewaehlt else { return false }
        // Zwei Meldungen (Tap und Mithörer) für denselben Klick nur einmal auslösen
        let jetzt = Date()
        guard jetzt.timeIntervalSince(letzterAusloeser) > 0.3 else { return true }
        letzterAusloeser = jetzt
        DispatchQueue.main.async {
            MainActor.assumeIsolated { AufnahmeSteuerung.shared.schnellAusschnitt() }
        }
        return true
    }

    private func stoppe() {
        pruefTimer?.invalidate(); pruefTimer = nil
        waechter?.invalidate(); waechter = nil
        if let global { NSEvent.removeMonitor(global) }
        if let lokal { NSEvent.removeMonitor(lokal) }
        global = nil; lokal = nil
        if let tap { CGEvent.tapEnable(tap: tap, enable: false) }
        if let quelle { CFRunLoopRemoveSource(CFRunLoopGetMain(), quelle, .commonModes) }
        tap = nil; quelle = nil
        abfangen = false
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
            if typ == .otherMouseDown {
                let schlucken = MainActor.assumeIsolated { MausAusloeser.shared.gedrueckt(taste) }
                return schlucken ? nil : Unmanaged.passUnretained(event)
            }
            // Loslassen der gewählten Taste ebenfalls schlucken
            let gewaehlt = UserDefaults.standard.integer(forKey: Schluessel.maustaste)
            return gewaehlt != 0 && taste == gewaehlt ? nil : Unmanaged.passUnretained(event)
        }
        guard let t = CGEvent.tapCreate(tap: .cgSessionEventTap, place: .headInsertEventTap,
                                        options: .defaultTap, eventsOfInterest: CGEventMask(maske),
                                        callback: rueckruf, userInfo: nil) else { return false }
        let q = CFMachPortCreateRunLoopSource(nil, t, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), q, .commonModes)
        CGEvent.tapEnable(tap: t, enable: true)
        tap = t
        quelle = q
        abfangen = true
        freigabe = true
        return true
    }

    fileprivate func wiederAn() {
        if let tap { CGEvent.tapEnable(tap: tap, enable: true) }
    }

    private func starteMonitor() {
        let pruefe: (NSEvent) -> Void = { e in
            MainActor.assumeIsolated { _ = MausAusloeser.shared.gedrueckt(e.buttonNumber) }
        }
        global = NSEvent.addGlobalMonitorForEvents(matching: .otherMouseDown, handler: pruefe)
        lokal = NSEvent.addLocalMonitorForEvents(matching: .otherMouseDown) { e in pruefe(e); return e }
    }
}

/// Einstellungs-Zeilen für die Maustaste
struct MaustastenEinstellung: View {
    @ObservedObject var maus = MausAusloeser.shared
    @AppStorage(Schluessel.maustaste) private var maustaste = 2

    var body: some View {
        Picker("Mit Maustaste auslösen", selection: $maustaste) {
            ForEach(Maustaste.vorgaben + (Maustaste.vorgaben.contains(maustaste) ? [] : [maustaste]), id: \.self) { n in
                Text(Maustaste.name(n)).tag(n)
            }
        }
        HStack {
            Text(maus.lerntGerade ? "Jetzt die gewünschte Maustaste drücken …"
                 : "Zuletzt gedrückt: \(maus.letzteTaste.map(Maustaste.name) ?? "–")")
                .font(.caption)
                .foregroundStyle(maus.lerntGerade ? Color.accentColor : .secondary)
            Spacer()
            Button(maus.lerntGerade ? "Abbrechen" : "Taste festlegen …") {
                if maus.lerntGerade { maus.lerntGerade = false } else { maus.lernen() }
            }
        }
        HStack {
            Image(systemName: maus.abfangen ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                .foregroundStyle(maus.abfangen ? .green : .orange)
            Text(maus.abfangen ? "Bedienungshilfen erlaubt – der Klick wird abgefangen"
                 : "Bedienungshilfen fehlen – ohne Freigabe kommt der Klick evtl. nicht an")
                .font(.caption)
            Spacer()
            if !maus.abfangen {
                Button("Freigeben …") { maus.freigabeAnfragen() }
            }
        }
    }
}

// MARK: - Beim Anmelden starten

@MainActor
final class AnmeldeStart: ObservableObject {
    static let shared = AnmeldeStart()
    @Published var fehler: String?

    private var datei: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/LaunchAgents/de.mitkiprogrammieren.snipping-werkzeug.plist")
    }

    var an: Bool {
        get { FileManager.default.fileExists(atPath: datei.path) }
        set {
            do {
                if newValue {
                    let plist: [String: Any] = [
                        "Label": "de.mitkiprogrammieren.snipping-werkzeug",
                        "ProgramArguments": ["/usr/bin/open", "-g", Bundle.main.bundlePath],
                        "RunAtLoad": true,
                    ]
                    try FileManager.default.createDirectory(at: datei.deletingLastPathComponent(),
                                                            withIntermediateDirectories: true)
                    let daten = try PropertyListSerialization.data(fromPropertyList: plist, format: .xml, options: 0)
                    try daten.write(to: datei)
                } else {
                    try FileManager.default.removeItem(at: datei)
                }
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
