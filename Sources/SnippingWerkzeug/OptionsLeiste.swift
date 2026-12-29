import SwiftUI
import AppKit

// Optionszeile unter der Werkzeugleiste: zeigt die Einstellungen des gewählten Werkzeugs
// als große Knöpfe – statt im kleinen Pfeil-Menü neben dem Werkzeug.

struct OptionsLeiste: View {
    @ObservedObject var m: EditorModell
    @AppStorage(Schluessel.darstellung) private var darstellung: Darstellung = .windows

    /// Hat das gewählte Werkzeug überhaupt Optionen?
    static func hatOptionen(_ w: Werkzeug) -> Bool {
        switch w {
        case .stift, .marker, .form, .text, .nummer, .lupe, .verpixeln: return true
        default: return false
        }
    }

    var body: some View {
        let stil = Stil(darstellung: darstellung)
        if Self.hatOptionen(m.werkzeug) {
            VStack(spacing: 0) {
                MittelLeiste {
                    HStack(spacing: 6) { inhalt }
                        .padding(.horizontal, 12)
                }
                .frame(height: 46)
                .background(stil.istWindows ? stil.leiste : Color(nsColor: .windowBackgroundColor))
                Rectangle().fill(stil.linie).frame(height: 1)
            }
        }
    }

    @ViewBuilder
    private var inhalt: some View {
        switch m.werkzeug {
        case .stift:
            farben(m.stiftFarbe) { m.stiftFarbe = $0 }
            Trennstrich()
            staerken([3, 6, 12], m.stiftBreite) { m.stiftBreite = $0 }

        case .marker:
            farben(m.markerFarbe) { m.markerFarbe = $0 }
            Trennstrich()
            staerken([16, 28, 44], m.markerBreite) { m.markerBreite = $0 }

        case .form:
            Beschriftung("Form")
            ForEach(FormArt.allCases) { a in
                OptionChip(titel: kurzname(a), symbol: a.symbol, aktiv: m.formArt == a) { m.formArt = a }
            }
            Trennstrich()
            farben(m.formFarbe) { m.formFarbe = $0 }
            Trennstrich()
            staerken([3, 6, 12], m.formBreite) { m.formBreite = $0 }
            if m.formArt == .rechteck || m.formArt == .ellipse {
                Trennstrich()
                Beschriftung("Füllung")
                OptionChip(titel: "Keine", symbol: "square", aktiv: m.fuellung == .keine) { m.fuellung = .keine }
                OptionChip(titel: "Halb", symbol: "square.lefthalf.filled", aktiv: m.fuellung == .halb) { m.fuellung = .halb }
                OptionChip(titel: "Voll", symbol: "square.fill", aktiv: m.fuellung == .voll) { m.fuellung = .voll }
            }
            Trennstrich()
            Text("⇧ = gerade bzw. gleichmäßig").font(.system(size: 11)).foregroundStyle(.secondary).fixedSize()

        case .text:
            farben(m.textFarbe) { m.textFarbe = $0 }
            Trennstrich()
            Beschriftung("Größe")
            ForEach([("Klein", CGFloat(22)), ("Mittel", 36), ("Groß", 56)], id: \.0) { e in
                OptionChip(titel: e.0, symbol: nil, aktiv: m.textGroesse == e.1) { m.textGroesse = e.1 }
            }
            Trennstrich()
            SchriftChip(art: m.textSchrift, familie: m.textFamilie) { art, fam in
                m.textSchrift = art
                m.textFamilie = fam
            }
            OptionChip(titel: "Weißer Hintergrund", symbol: "rectangle.fill", aktiv: m.textHintergrund) {
                m.textHintergrund.toggle()
            }

        case .nummer:
            Beschriftung("Form")
            ForEach(MarkerForm.allCases) { f in
                OptionChip(titel: nil, symbol: f.symbol, aktiv: m.nummerForm == f, hilfe: f.name) { m.nummerForm = f }
            }
            Trennstrich()
            ForEach(Zaehlweise.allCases) { z in
                OptionChip(titel: z.name, symbol: nil, aktiv: m.nummerZaehlweise == z) { m.nummerZaehlweise = z }
            }
            OptionChip(titel: "Nächste: \(m.nummerZaehlweise.text(m.naechsteNummer))", symbol: "number",
                       aktiv: false, hilfe: "Startwert ändern") { m.frageStartwert() }
            Trennstrich()
            groessen(m.nummerGroesse) { m.nummerGroesse = $0 }
            Trennstrich()
            farben(m.nummerFarbe) { m.nummerFarbe = $0 }
            Trennstrich()
            SchriftChip(art: m.nummerSchrift, familie: m.nummerFamilie) { art, fam in
                m.nummerSchrift = art
                m.nummerFamilie = fam
            }

        case .lupe:
            Beschriftung("Zoom")
            ForEach([CGFloat(2), 2.5, 3, 4], id: \.self) { z in
                OptionChip(titel: z == 2.5 ? "2,5×" : "\(Int(z))×", symbol: nil, aktiv: abs(m.lupeZoom - z) < 0.01) { m.lupeZoom = z }
            }
            Trennstrich()
            groessen(m.lupeGroesse) { m.lupeGroesse = $0 }
            Trennstrich()
            farben(m.lupeFarbe) { m.lupeFarbe = $0 }

        case .verpixeln:
            ForEach(VerpixelnArt.allCases) { a in
                OptionChip(titel: a.name, symbol: a.symbol, aktiv: m.verpixelnArt == a) { m.verpixelnArt = a }
            }

        default:
            EmptyView()
        }
    }

    private func kurzname(_ a: FormArt) -> String {
        a == .ellipse ? "Kreis" : a.name
    }

    // MARK: Bausteine

    @ViewBuilder
    private func farben(_ aktuell: Farbe, _ setzen: @escaping (Farbe) -> Void) -> some View {
        Beschriftung("Farbe")
        ForEach(Farbe.allCases) { f in
            FarbPunkt(farbe: f, aktiv: f == aktuell) { setzen(f) }
        }
    }

    @ViewBuilder
    private func staerken(_ werte: [CGFloat], _ aktuell: CGFloat, _ setzen: @escaping (CGFloat) -> Void) -> some View {
        Beschriftung("Stärke")
        ForEach(Array(werte.enumerated()), id: \.offset) { e in
            StaerkeChip(dicke: [2, 4, 7][min(e.offset, 2)], hilfe: ["Dünn", "Mittel", "Dick"][min(e.offset, 2)],
                        aktiv: e.element == aktuell) { setzen(e.element) }
        }
    }

    @ViewBuilder
    private func groessen(_ aktuell: CGFloat, _ setzen: @escaping (CGFloat) -> Void) -> some View {
        Beschriftung("Größe")
        ForEach([("Klein", CGFloat(0.7)), ("Mittel", 1), ("Groß", 1.4)], id: \.0) { e in
            OptionChip(titel: e.0, symbol: nil, aktiv: abs(aktuell - e.1) < 0.01) { setzen(e.1) }
        }
    }
}

private struct Beschriftung: View {
    let text: String
    init(_ text: String) { self.text = text }
    var body: some View {
        Text(text).font(.system(size: 11)).foregroundStyle(.secondary).fixedSize()
    }
}

private struct Trennstrich: View {
    var body: some View {
        Rectangle().fill(Color.primary.opacity(0.15)).frame(width: 1, height: 24).padding(.horizontal, 4)
    }
}

/// Großer Knopf mit Text und/oder Symbol
struct OptionChip: View {
    let titel: String?
    let symbol: String?
    let aktiv: Bool
    var hilfe: String = ""
    let aktion: () -> Void

    @AppStorage(Schluessel.darstellung) private var darstellung: Darstellung = .windows
    @ObservedObject private var hover = HoverSpeicher.shared

    private var kennung: String { "chip-\(titel ?? "")-\(symbol ?? "")" }

    var body: some View {
        let stil = Stil(darstellung: darstellung)
        let ueber = hover.id == kennung
        Button(action: aktion) {
            HStack(spacing: 6) {
                if let symbol { Image(systemName: symbol).font(.system(size: 13)) }
                if let titel { Text(titel).font(.system(size: 12, weight: aktiv ? .semibold : .regular)) }
            }
            .padding(.horizontal, titel == nil ? 9 : 11)
            .frame(minWidth: 32, minHeight: 30)
            .foregroundStyle(aktiv ? stil.akzent : Color.primary)
            .background(RoundedRectangle(cornerRadius: 6)
                .fill(aktiv ? stil.akzent.opacity(0.14) : (ueber ? Color.primary.opacity(0.07) : stil.karte)))
            .overlay(RoundedRectangle(cornerRadius: 6)
                .strokeBorder(aktiv ? stil.akzent : Color.primary.opacity(0.12), lineWidth: aktiv ? 1.5 : 0.5))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .fixedSize()
        .help(hilfe.isEmpty ? (titel ?? "") : hilfe)
        .onHover { hover.setze(kennung, $0) }
    }
}

struct FarbPunkt: View {
    let farbe: Farbe
    let aktiv: Bool
    let aktion: () -> Void
    @AppStorage(Schluessel.darstellung) private var darstellung: Darstellung = .windows

    var body: some View {
        let stil = Stil(darstellung: darstellung)
        Button(action: aktion) {
            Circle()
                .fill(farbe.color)
                .overlay(Circle().strokeBorder(Color.primary.opacity(0.25), lineWidth: 0.5))
                .frame(width: 22, height: 22)
                .padding(3)
                .overlay(Circle().strokeBorder(aktiv ? stil.akzent : Color.clear, lineWidth: 2))
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .help(farbe.name)
    }
}

struct StaerkeChip: View {
    let dicke: CGFloat
    let hilfe: String
    let aktiv: Bool
    let aktion: () -> Void
    @AppStorage(Schluessel.darstellung) private var darstellung: Darstellung = .windows

    var body: some View {
        let stil = Stil(darstellung: darstellung)
        Button(action: aktion) {
            Capsule()
                .fill(aktiv ? stil.akzent : Color.primary)
                .frame(width: 20, height: dicke)
                .frame(width: 38, height: 30)
                .background(RoundedRectangle(cornerRadius: 6).fill(aktiv ? stil.akzent.opacity(0.14) : stil.karte))
                .overlay(RoundedRectangle(cornerRadius: 6)
                    .strokeBorder(aktiv ? stil.akzent : Color.primary.opacity(0.12), lineWidth: aktiv ? 1.5 : 0.5))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(hilfe)
    }
}

/// Zeigt die aktuelle Schrift in ihrer eigenen Schriftart, Klick öffnet die Auswahl
struct SchriftChip: View {
    let art: Schriftart
    let familie: String?
    let setzen: (Schriftart, String?) -> Void
    @AppStorage(Schluessel.darstellung) private var darstellung: Darstellung = .windows

    var body: some View {
        let stil = Stil(darstellung: darstellung)
        let name = familie ?? art.name
        let schrift: NSFont = familie.flatMap { Schriftart.familie($0, 13, fett: false) } ?? art.schrift(13, fett: false)
        Button {
            Schriftmenue.zeige(art: art, familie: familie, setzen: setzen)
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "textformat").font(.system(size: 12)).foregroundStyle(.secondary)
                Text(name).font(Font(schrift as CTFont)).lineLimit(1)
                Image(systemName: "chevron.down").font(.system(size: 8, weight: .semibold))
            }
            .padding(.horizontal, 11)
            .frame(minHeight: 30)
            .background(RoundedRectangle(cornerRadius: 6).fill(stil.karte))
            .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(Color.primary.opacity(0.12), lineWidth: 0.5))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .fixedSize()
        .help("Schriftart")
    }
}

@MainActor
enum Schriftmenue {
    static func zeige(art: Schriftart, familie: String?, setzen: @escaping (Schriftart, String?) -> Void) {
        var e: [Klappmenue.Eintrag] = [.ueberschrift("Schriftart")]
        for s in Schriftart.allCases {
            e.append(.init(titel: s.name, schrift: s.schrift(14, fett: false), an: familie == nil && s == art) { setzen(s, nil) })
        }
        e.append(.trenner)
        e.append(.init(titel: "Alle Schriften des Macs …", symbol: "textformat.alt") {
            var liste: [Klappmenue.Eintrag] = [.ueberschrift("Alle Schriften")]
            for name in Schriftart.alleFamilien {
                liste.append(.init(titel: name, schrift: Schriftart.familie(name, 14, fett: false), an: name == familie) {
                    setzen(art, name)
                })
            }
            Klappmenue.zeige(liste)
        })
        Klappmenue.zeige(e)
    }
}
