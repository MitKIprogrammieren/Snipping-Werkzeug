import SwiftUI
import AppKit
import UniformTypeIdentifiers

// MARK: - 1 · Rechtsklick aufs Bild im Editor

struct BildKontextmenue: View {
    @ObservedObject var m: EditorModell

    private var z: HauptZustand { Hauptfenster.shared.zustand }

    var body: some View {
        let k = KuerzelSpeicher.shared
        Button { z.kopieren() } label: { Label("Kopieren", systemImage: "doc.on.doc") }
            .keyboardShortcut(k.shortcut(.kopieren))
        Button { z.speichern() } label: { Label("Speichern unter …", systemImage: "square.and.arrow.down") }
            .keyboardShortcut(k.shortcut(.speichern))
        Button { z.teilen() } label: { Label("Teilen …", systemImage: "square.and.arrow.up") }
        Menu {
            ForEach(OeffnenMit.programme(), id: \.self) { app in
                Button(OeffnenMit.name(app)) { OeffnenMit.oeffne(m.gerendert(), mit: app) }
            }
        } label: { Label("Öffnen mit", systemImage: "arrow.up.forward.app") }
        Divider()
        Button { z.anheften() } label: { Label("Anheften", systemImage: "pin") }
        Button { z.anMeldewerk() } label: { Label("An Meldewerk senden", systemImage: "paperplane") }
        Divider()
        Button { Task { await m.erkenneText() } } label: { Label("Text erkennen", systemImage: "text.viewfinder") }
        Button { Task { await m.sucheSensibleDaten() } } label: { Label("Automatisch schwärzen", systemImage: "eye.slash") }
        Button { m.oeffneRahmen() } label: { Label("Rahmen und Hintergrund", systemImage: "photo.artframe") }
        Divider()
        Button { m.rueckgaengig() } label: { Label("Rückgängig", systemImage: "arrow.uturn.backward") }
            .disabled(!m.kannRueckgaengig)
        Button { m.wiederholen() } label: { Label("Wiederholen", systemImage: "arrow.uturn.forward") }
            .disabled(!m.kannWiederholen)
        Button(role: .destructive) { m.alleZeichnungenLoeschen() } label: { Label("Alle Zeichnungen löschen", systemImage: "trash") }
            .disabled(m.elemente.isEmpty)
    }
}

/// „Öffnen mit“: das bearbeitete Bild als PNG ablegen und im gewählten Programm öffnen
@MainActor
enum OeffnenMit {
    static func programme() -> [URL] {
        let probe = FileManager.default.temporaryDirectory.appendingPathComponent("probe.png")
        if !FileManager.default.fileExists(atPath: probe.path) {
            FileManager.default.createFile(atPath: probe.path, contents: Data())
        }
        let eigene = Bundle.main.bundleURL.standardizedFileURL
        var gesehen = Set<String>()
        return NSWorkspace.shared.urlsForApplications(toOpen: probe)
            .filter { $0.standardizedFileURL != eigene }
            .filter { gesehen.insert(name($0)).inserted }
            .sorted { name($0).localizedCaseInsensitiveCompare(name($1)) == .orderedAscending }
            .prefix(15).map { $0 }
    }

    static func name(_ app: URL) -> String {
        FileManager.default.displayName(atPath: app.path).replacingOccurrences(of: ".app", with: "")
    }

    static func oeffne(_ bild: CGImage, mit app: URL) {
        let ordner = FileManager.default.temporaryDirectory.appendingPathComponent("Snipping Werkzeug", isDirectory: true)
        try? FileManager.default.createDirectory(at: ordner, withIntermediateDirectories: true)
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd 'um' HH.mm.ss"
        let ziel = ordner.appendingPathComponent("Ausschnitt \(f.string(from: Date())).png")
        guard let png = NSBitmapImageRep(cgImage: bild).representation(using: .png, properties: [:]),
              (try? png.write(to: ziel)) != nil else { return }
        NSWorkspace.shared.open([ziel], withApplicationAt: app, configuration: NSWorkspace.OpenConfiguration())
    }
}

extension EditorModell {
    func alleZeichnungenLoeschen() {
        beendeTextBearbeitung()
        ersetzeBildUndElemente(bild)
    }
}

// MARK: - 2 · Rechtsklick aufs Dock-Symbol (wie die Sprungliste in der Windows-Taskleiste)

@MainActor
final class DockMenue: NSObject {
    static let shared = DockMenue()

    func baue() -> NSMenu {
        let menue = NSMenu()
        func eintrag(_ titel: String, _ symbol: String, _ aktion: Selector, tag: Int = 0) {
            let e = NSMenuItem(title: titel, action: aktion, keyEquivalent: "")
            e.target = self
            e.tag = tag
            e.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
            menue.addItem(e)
        }
        let st = AufnahmeSteuerung.shared
        if st.nimmtAuf {
            eintrag("Bildschirmaufnahme beenden", "stop.circle", #selector(aufnahmeBeenden))
            return menue
        }
        eintrag("Neuer Ausschnitt", "rectangle.dashed", #selector(ausschnitt), tag: 0)
        eintrag("Fenster", "macwindow", #selector(fenster))
        eintrag("Vollbild", "display", #selector(vollbild))
        eintrag("Scrollaufnahme", "scroll", #selector(scrollen))
        eintrag("Bildschirmaufnahme", "video", #selector(video))
        menue.addItem(.separator())
        eintrag("Ausschnitt in 3 Sekunden", "timer", #selector(ausschnitt), tag: 3)
        eintrag("Ausschnitt in 5 Sekunden", "timer", #selector(ausschnitt), tag: 5)
        eintrag("Ausschnitt in 10 Sekunden", "timer", #selector(ausschnitt), tag: 10)
        menue.addItem(.separator())
        eintrag("Verlauf durchsuchen …", "clock.arrow.circlepath", #selector(verlauf))
        eintrag("Datei öffnen …", "folder", #selector(oeffnen))
        eintrag("Farbpipette", "eyedropper", #selector(pipette))
        eintrag("Messen", "ruler", #selector(messen))
        return menue
    }

    private func starte(_ modus: Modus, art: Art = .foto, verzoegerung: Int? = nil) {
        let st = AufnahmeSteuerung.shared
        st.ausApp = false
        st.starte(modus: modus, art: art, verzoegerung: verzoegerung)
    }

    @objc private func ausschnitt(_ e: NSMenuItem) { starte(.rechteck, verzoegerung: e.tag) }
    @objc private func fenster() { starte(.fenster, verzoegerung: 0) }
    @objc private func vollbild() { starte(.vollbild, verzoegerung: 0) }
    @objc private func scrollen() { starte(.scroll, verzoegerung: 0) }
    @objc private func video() {
        AufnahmeSteuerung.shared.ausApp = false
        AufnahmeSteuerung.shared.zeigeLeiste(art: .video)
    }
    @objc private func aufnahmeBeenden() { AufnahmeSteuerung.shared.stoppeVideo(verwerfen: false) }
    @objc private func verlauf() { VerlaufFenster.shared.zeigen() }
    @objc private func oeffnen() {
        Hauptfenster.shared.zeigen()
        Hauptfenster.shared.zustand.oeffnen()
    }
    @objc private func pipette() { HilfsSteuerung.shared.starte(.farbe) }
    @objc private func messen() { HilfsSteuerung.shared.starte(.messen) }
}

// MARK: - 3 · Rechtsklick auf Bilder im Finder (Dienste)

/// Die Namen der Methoden stehen auch in der Info.plist (NSServices → NSMessage).
@MainActor
final class FinderDienste: NSObject {
    static let shared = FinderDienste()

    private func dateien(_ pb: NSPasteboard) -> [URL] {
        let urls = pb.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL] ?? []
        return urls.filter { UTType(filenameExtension: $0.pathExtension)?.conforms(to: .image) == true }
    }

    private func bild(_ url: URL) -> CGImage? {
        guard let q = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        return CGImageSourceCreateImageAtIndex(q, 0, nil)
    }

    @objc func bearbeiten(_ pb: NSPasteboard, userData: String?, error: AutoreleasingUnsafeMutablePointer<NSString?>) {
        guard let url = dateien(pb).first else { error.pointee = "Kein Bild gefunden" as NSString; return }
        NSApp.activate()
        Hauptfenster.shared.zustand.laden(url)
    }

    @objc func schwaerzen(_ pb: NSPasteboard, userData: String?, error: AutoreleasingUnsafeMutablePointer<NSString?>) {
        guard let url = dateien(pb).first else { error.pointee = "Kein Bild gefunden" as NSString; return }
        NSApp.activate()
        guard Hauptfenster.shared.zustand.laden(url), let m = Hauptfenster.shared.zustand.editor else { return }
        Task { await m.sucheSensibleDaten() }
    }

    @objc func textKopieren(_ pb: NSPasteboard, userData: String?, error: AutoreleasingUnsafeMutablePointer<NSString?>) {
        let bilder = dateien(pb).compactMap(bild)
        guard !bilder.isEmpty else { error.pointee = "Kein Bild gefunden" as NSString; return }
        Task {
            var teile: [String] = []
            for b in bilder {
                let t = await Texterkennung.erkenne(b)
                if !t.isEmpty { teile.append(t) }
            }
            if teile.isEmpty {
                Kurzhinweis.zeige("Kein Text gefunden")
            } else {
                let ablage = NSPasteboard.general
                ablage.clearContents()
                ablage.setString(teile.joined(separator: "\n\n"), forType: .string)
                Kurzhinweis.zeige("Text in die Zwischenablage kopiert")
            }
        }
    }
}
