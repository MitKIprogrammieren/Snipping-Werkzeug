import SwiftUI
import AppKit

enum Schluessel {
    static let darstellung = "darstellung"
    static let art = "art"
    static let modus = "modus"
    static let verzoegerung = "verzoegerung"
    static let autoKopieren = "autoKopieren"
    static let autoKopierenAenderungen = "autoKopierenAenderungen"
    static let autoSpeichern = "autoSpeichern"
    static let ordner = "speicherOrdner"
    static let mauszeiger = "mauszeiger"
    static let systemton = "systemton"
    static let mikrofon = "mikrofon"
    static let verlauf = "verlauf"
    static let verlaufAnzahl = "verlaufAnzahl"
    static let meldewerkAdresse = "meldewerkAdresse"
    static let meldewerkSchluessel = "meldewerkSchluessel"
    static let klicksZeigen = "klicksZeigen"
    static let tastenZeigen = "tastenZeigen"
    static let schnellAusschnitt = "schnellAusschnitt"
    static let maustaste = "maustaste"
    static let imHintergrundStarten = "imHintergrundStarten"
    static let nurMenueleiste = "nurMenueleiste"
    static let nachAufnahme = "nachAufnahme"
}

enum Einstellungen {
    static var standardOrdner: String {
        let bilder = FileManager.default.urls(for: .picturesDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSHomeDirectory())
        return bilder.appendingPathComponent("Snipping Werkzeug").path
    }

    static func registrieren() {
        UserDefaults.standard.register(defaults: [
            Schluessel.darstellung: Darstellung.windows.rawValue,
            Schluessel.art: Art.foto.rawValue,
            Schluessel.modus: Modus.rechteck.rawValue,
            Schluessel.verzoegerung: 0,
            Schluessel.autoKopieren: true,
            Schluessel.autoKopierenAenderungen: true,
            Schluessel.autoSpeichern: true,
            Schluessel.ordner: standardOrdner,
            Schluessel.mauszeiger: true,
            Schluessel.systemton: false,
            Schluessel.mikrofon: false,
            Schluessel.verlauf: true,
            Schluessel.verlaufAnzahl: 100,
            Schluessel.meldewerkAdresse: "http://192.168.1.30:8077",
            Schluessel.meldewerkSchluessel: "",
            Schluessel.klicksZeigen: true,
            Schluessel.tastenZeigen: false,
            Schluessel.schnellAusschnitt: true,
            Schluessel.maustaste: 2,
            Schluessel.imHintergrundStarten: true,
            Schluessel.nurMenueleiste: true,
            Schluessel.nachAufnahme: NachAufnahme.gross.rawValue,
        ])
    }

    private static var d: UserDefaults { .standard }

    static var art: Art { Art(rawValue: d.string(forKey: Schluessel.art) ?? "") ?? .foto }
    static var modus: Modus { Modus(rawValue: d.string(forKey: Schluessel.modus) ?? "") ?? .rechteck }
    static var verzoegerung: Int { d.integer(forKey: Schluessel.verzoegerung) }
    static var autoKopieren: Bool { d.bool(forKey: Schluessel.autoKopieren) }
    static var autoKopierenAenderungen: Bool { d.bool(forKey: Schluessel.autoKopierenAenderungen) }
    static var autoSpeichern: Bool { d.bool(forKey: Schluessel.autoSpeichern) }
    static var mauszeiger: Bool { d.bool(forKey: Schluessel.mauszeiger) }
    static var systemton: Bool { d.bool(forKey: Schluessel.systemton) }
    static var mikrofon: Bool { d.bool(forKey: Schluessel.mikrofon) }
    static var klicksZeigen: Bool { d.bool(forKey: Schluessel.klicksZeigen) }
    static var tastenZeigen: Bool { d.bool(forKey: Schluessel.tastenZeigen) }
    static var schnellAusschnitt: Bool { d.bool(forKey: Schluessel.schnellAusschnitt) }
    static var maustaste: Int { d.integer(forKey: Schluessel.maustaste) }
    static var imHintergrundStarten: Bool { d.bool(forKey: Schluessel.imHintergrundStarten) }
    static var nurMenueleiste: Bool { d.bool(forKey: Schluessel.nurMenueleiste) }
    static var nachAufnahme: NachAufnahme { NachAufnahme(rawValue: d.string(forKey: Schluessel.nachAufnahme) ?? "") ?? .gross }
    static var ordner: URL {
        URL(fileURLWithPath: d.string(forKey: Schluessel.ordner) ?? standardOrdner, isDirectory: true)
    }

    static var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0.0.1"
    }
}

struct EinstellungenAnsicht: View {
    @AppStorage(Schluessel.darstellung) private var darstellung: Darstellung = .windows
    @AppStorage(Schluessel.autoKopieren) private var autoKopieren = true
    @AppStorage(Schluessel.autoKopierenAenderungen) private var autoKopierenAenderungen = true
    @AppStorage(Schluessel.autoSpeichern) private var autoSpeichern = true
    @AppStorage(Schluessel.ordner) private var ordner = Einstellungen.standardOrdner
    @AppStorage(Schluessel.mauszeiger) private var mauszeiger = true
    @AppStorage(Schluessel.systemton) private var systemton = false
    @AppStorage(Schluessel.mikrofon) private var mikrofon = false
    @AppStorage(Schluessel.verlauf) private var verlauf = true
    @AppStorage(Schluessel.verlaufAnzahl) private var verlaufAnzahl = 100
    @AppStorage(Schluessel.meldewerkAdresse) private var meldewerkAdresse = "http://192.168.1.30:8077"
    @AppStorage(Schluessel.meldewerkSchluessel) private var meldewerkSchluessel = ""
    @AppStorage(Schluessel.klicksZeigen) private var klicksZeigen = true
    @AppStorage(Schluessel.tastenZeigen) private var tastenZeigen = false
    @AppStorage(Schluessel.schnellAusschnitt) private var schnellAusschnitt = true
    @AppStorage(Schluessel.imHintergrundStarten) private var imHintergrundStarten = true
    @AppStorage(Schluessel.nurMenueleiste) private var nurMenueleiste = true
    @AppStorage(Schluessel.nachAufnahme) private var nachAufnahme: NachAufnahme = .gross
    @ObservedObject private var test = MeldewerkTest.shared
    @ObservedObject private var anmelden = AnmeldeStart.shared

    var body: some View {
        Form {
            Section("Darstellung") {
                Picker("Stil", selection: $darstellung) {
                    ForEach(Darstellung.allCases) { d in
                        Text(d.name).tag(d)
                    }
                }
                .pickerStyle(.segmented)
                Text(darstellung == .windows
                     ? "Wie das Snipping Tool von Windows 11: Fensterknöpfe rechts, Aufnahmeleiste oben, Hinweis unten rechts, Lineal."
                     : "Wie die Bildschirmfoto-App von macOS (⇧⌘5): Aufnahmeleiste unten mit „Aufnehmen“-Knopf.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section {
                Toggle("Schnellausschnitt: sofort Bereich ziehen (ohne Leiste)", isOn: $schnellAusschnitt)
                    .help("Gilt für das Tastenkürzel, den Klick auf die Schere in der Menüleiste und die Maustaste")
                MaustastenEinstellung()
                Picker("Nach dem Ausschnitt", selection: $nachAufnahme) {
                    ForEach(NachAufnahme.allCases) { n in Text(n.name).tag(n) }
                }
                Toggle("Beim Anmelden automatisch starten", isOn: anmelden.bindung)
                if let f = anmelden.fehler { Text(f).font(.caption).foregroundStyle(.red) }
                Toggle("Im Hintergrund starten (kein Fenster)", isOn: $imHintergrundStarten)
                Toggle("Dock-Symbol nur zeigen, wenn das Fenster offen ist", isOn: $nurMenueleiste)
                    .onChange(of: nurMenueleiste) { _, _ in
                        DockSymbol.fensterOffen(Hauptfenster.shared.fenster?.isVisible ?? false)
                    }
            } header: {
                Text("Im Hintergrund")
            } footer: {
                Text("Klick auf die Schere = Ausschnitt, Rechtsklick auf die Schere = Menü. Das Bild liegt danach in der Zwischenablage – einfach mit ⌘V einfügen.")
            }

            Section("Ausschnitte") {
                Toggle("Ausschnitt automatisch in die Zwischenablage kopieren", isOn: $autoKopieren)
                Toggle("Änderungen automatisch kopieren", isOn: $autoKopierenAenderungen)
                    .help("Nach jedem Zeichnen, Schwärzen oder Zuschneiden liegt das bearbeitete Bild in der Zwischenablage")
                Toggle("Automatisch speichern", isOn: $autoSpeichern)
                Toggle("Verlauf behalten", isOn: $verlauf)
                Picker("Im Verlauf aufheben", selection: $verlaufAnzahl) {
                    ForEach(Verlauf.optionen, id: \.self) { n in
                        Text(Verlauf.name(n)).tag(n)
                    }
                }
                .disabled(!verlauf)
                LabeledContent("Speicherort") {
                    HStack {
                        Text((ordner as NSString).abbreviatingWithTildeInPath)
                            .lineLimit(1)
                            .truncationMode(.middle)
                            .foregroundStyle(.secondary)
                        Button("Ändern …") { waehleOrdner() }
                    }
                }
                Button("Speicherort im Finder öffnen") {
                    let url = URL(fileURLWithPath: ordner, isDirectory: true)
                    try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
                    NSWorkspace.shared.open(url)
                }
            }

            Section {
                TextField("Adresse", text: $meldewerkAdresse, prompt: Text("http://192.168.1.30:8077"))
                SecureField("Schlüssel", text: $meldewerkSchluessel, prompt: Text("aus Meldewerk → Einstellungen → Schnittstelle"))
                HStack {
                    Text(test.status).font(.caption).foregroundStyle(.secondary)
                    Spacer()
                    Button("Testnachricht senden") { test.senden() }
                        .disabled(meldewerkAdresse.isEmpty || meldewerkSchluessel.isEmpty)
                }
            } header: {
                Text("Meldewerk (WhatsApp)")
            } footer: {
                Text("Mit dem Papierflieger im Editor geht der Ausschnitt per WhatsApp an dich.")
            }

            Section("Bildschirmaufnahme") {
                Toggle("Mauszeiger aufnehmen", isOn: $mauszeiger)
                Toggle("Mausklicks hervorheben", isOn: $klicksZeigen)
                Toggle("Tastenkürzel einblenden (⌘, ⌃, ⌥ und Sondertasten)", isOn: $tastenZeigen)
                    .help("Braucht die Freigabe „Bedienungshilfen“. Normale Buchstaben werden nie eingeblendet – Passwörter bleiben also unsichtbar.")
                Toggle("Systemton aufnehmen", isOn: $systemton)
                Toggle("Mikrofon aufnehmen", isOn: $mikrofon)
            }

            Section {
                ForEach(Aktion.allCases.filter(\.global)) { a in KuerzelZeile(aktion: a) }
            } header: {
                Text("Tastenkürzel – überall")
            } footer: {
                Text("Funktionieren auch, wenn die App im Hintergrund ist.")
            }

            Section {
                ForEach(Aktion.allCases.filter { !$0.global }) { a in KuerzelZeile(aktion: a) }
            } header: {
                Text("Tastenkürzel – in der App")
            } footer: {
                HStack {
                    Text("esc bricht ab, ↩ bestätigt – diese beiden sind fest.")
                    Spacer()
                    Button("Alle zurücksetzen") { KuerzelSpeicher.shared.allesZuruecksetzen() }
                }
            }

            Section("Über") {
                LabeledContent("Version", value: Einstellungen.version)
            }
        }
        .formStyle(.grouped)
        .frame(width: 540, height: 720)
    }

    private func waehleOrdner() {
        let p = NSOpenPanel()
        p.canChooseDirectories = true
        p.canChooseFiles = false
        p.canCreateDirectories = true
        p.prompt = "Auswählen"
        p.directoryURL = URL(fileURLWithPath: ordner, isDirectory: true)
        if p.runModal() == .OK, let url = p.url {
            ordner = url.path
        }
    }
}

@MainActor
final class EinstellungenFenster {
    static let shared = EinstellungenFenster()
    private var fenster: NSWindow?

    func zeigen() {
        if fenster == nil {
            let w = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 540, height: 720),
                             styleMask: [.titled, .closable],
                             backing: .buffered, defer: false)
            w.title = "Einstellungen"
            w.isReleasedWhenClosed = false
            w.contentView = NSHostingView(rootView: EinstellungenAnsicht())
            w.center()
            fenster = w
        }
        fenster?.makeKeyAndOrderFront(nil)
        NSApp.activate()
    }
}

@MainActor
final class MeldewerkTest: ObservableObject {
    static let shared = MeldewerkTest()
    @Published var status = ""

    func senden() {
        status = "Sende …"
        Task {
            do {
                try await Meldewerk.senden(bild: nil, titel: "Snipping Werkzeug", text: "Testnachricht – Meldewerk ist verbunden.")
                status = "Angekommen – schau aufs Handy."
            } catch {
                status = error.localizedDescription
            }
        }
    }
}
