import SwiftUI
import AppKit

/// Was nach einem Schnellausschnitt passieren soll
enum NachAufnahme: String, CaseIterable, Identifiable {
    case gross, editor, klein
    var id: String { rawValue }
    var name: String {
        switch self {
        case .gross: return "Große Vorschau in der Mitte"
        case .editor: return "Gleich den Editor öffnen"
        case .klein: return "Kleiner Hinweis unten rechts (wie Windows)"
        }
    }
}

// MARK: - Große Vorschau, die in der Bildschirmmitte aufploppt

@MainActor
final class GrossVorschau {
    static let shared = GrossVorschau()
    private var panel: SchwebePanel?
    private var klickMonitor: Any?
    private var nummer = 0

    func zeige(_ bild: CGImage, kopiert: Bool) {
        schliesse(animiert: false)
        nummer += 1
        let meine = nummer
        let p = SchwebePanel.erstelle()
        p.isMovableByWindowBackground = true
        p.setzeInhalt(GrossVorschauAnsicht(
            vorschau: NSImage(cgImage: bild, size: .zero),
            pixel: CGSize(width: bild.width, height: bild.height),
            kopiert: kopiert,
            bearbeiten: { [weak self] in
                self?.schliesse(animiert: false)
                Hauptfenster.shared.zeigeAktuellesBild()
            },
            speichern: { [weak self] in
                self?.schliesse(animiert: false)
                NSApp.activate()
                Hauptfenster.shared.zustand.speichern()
            },
            anheften: { [weak self] in
                self?.schliesse(animiert: false)
                Hauptfenster.shared.zustand.anheften()
            },
            schliessen: { [weak self] in self?.schliesse(animiert: true) }
        ))

        // Aufploppen: von etwas kleiner und durchsichtig auf volle Größe
        let vf = Bildschirm.screenUnterMaus().visibleFrame
        let ziel = NSRect(x: vf.midX - p.frame.width / 2, y: vf.midY - p.frame.height / 2,
                          width: p.frame.width, height: p.frame.height)
        p.setFrame(ziel.insetBy(dx: ziel.width * 0.06, dy: ziel.height * 0.06), display: false)
        p.alphaValue = 0
        p.orderFrontRegardless()
        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.18
            ctx.timingFunction = CAMediaTimingFunction(controlPoints: 0.2, 1.3, 0.4, 1)
            p.animator().setFrame(ziel, display: true)
            p.animator().alphaValue = 1
        }
        panel = p

        // Klick daneben schließt
        klickMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            MainActor.assumeIsolated { self?.schliesse(animiert: true) }
        }

        // Nach ein paar Sekunden von selbst weg – außer die Maus ist drauf
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(6))
            while let self, self.nummer == meine, let p = self.panel,
                  NSMouseInRect(NSEvent.mouseLocation, p.frame, false) {
                try? await Task.sleep(for: .seconds(1))
            }
            if let self, self.nummer == meine { self.schliesse(animiert: true) }
        }
    }

    func schliesse(animiert: Bool) {
        if let klickMonitor { NSEvent.removeMonitor(klickMonitor) }
        klickMonitor = nil
        guard let p = panel else { return }
        panel = nil
        guard animiert else { p.orderOut(nil); return }
        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = 0.15
            p.animator().alphaValue = 0
        }, completionHandler: {
            MainActor.assumeIsolated { p.orderOut(nil) }
        })
    }
}

struct GrossVorschauAnsicht: View {
    let vorschau: NSImage
    let pixel: CGSize
    let kopiert: Bool
    let bearbeiten: () -> Void
    let speichern: () -> Void
    let anheften: () -> Void
    let schliessen: () -> Void

    @AppStorage(Schluessel.darstellung) private var darstellung: Darstellung = .windows

    var body: some View {
        let stil = Stil(darstellung: darstellung)
        let faktor = NSScreen.main?.backingScaleFactor ?? 2
        let breite = max(260, min(560, pixel.width / faktor))
        let hoehe = min(360, breite * pixel.height / max(pixel.width, 1))
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
                Text(kopiert ? "In die Zwischenablage kopiert – mit ⌘V einfügen" : "Ausschnitt erstellt")
                    .font(.system(size: 13, weight: .semibold))
                Spacer()
                Button(action: schliessen) {
                    Image(systemName: "xmark").font(.system(size: 11, weight: .semibold))
                        .frame(width: 24, height: 24).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help("Schließen")
            }
            Button(action: bearbeiten) {
                Image(nsImage: vorschau)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: breite, height: hoehe)
                    .background(Color.primary.opacity(0.04))
                    .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(stil.linie, lineWidth: 1))
                    .clipShape(RoundedRectangle(cornerRadius: 6))
            }
            .buttonStyle(.plain)
            .help("Im Editor bearbeiten")
            HStack(spacing: 8) {
                VorschauKnopf(titel: "Bearbeiten", symbol: "pencil.tip", betont: true, stil: stil, aktion: bearbeiten)
                VorschauKnopf(titel: "Speichern", symbol: "square.and.arrow.down", betont: false, stil: stil, aktion: speichern)
                VorschauKnopf(titel: "Anheften", symbol: "pin", betont: false, stil: stil, aktion: anheften)
            }
        }
        .padding(16)
        .frame(width: breite + 32)
        .background {
            RoundedRectangle(cornerRadius: 12).fill(.regularMaterial)
                .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Color.primary.opacity(0.12), lineWidth: 0.5))
        }
    }
}

private struct VorschauKnopf: View {
    let titel: String
    let symbol: String
    let betont: Bool
    let stil: Stil
    let aktion: () -> Void
    @Environment(\.colorScheme) private var schema

    var body: some View {
        let textFarbe: Color = betont ? (schema == .dark && stil.istWindows ? .black : .white) : .primary
        Button(action: aktion) {
            Label(titel, systemImage: symbol)
                .font(.system(size: 13, weight: betont ? .semibold : .regular))
                .frame(maxWidth: .infinity, minHeight: 32)
                .foregroundStyle(textFarbe)
                .background(RoundedRectangle(cornerRadius: 6).fill(betont ? stil.akzent : stil.karte))
                .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(Color.primary.opacity(betont ? 0 : 0.12), lineWidth: 0.5))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
