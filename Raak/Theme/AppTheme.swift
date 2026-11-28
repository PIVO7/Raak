import SwiftUI
import UIKit

/// Speelgoed-stijl: dikke randen in een donkerdere tint van de eigen kleur,
/// harde dikte zonder vervaging, verzadigde kleuren. Alles moet eruitzien alsof je het kan indrukken.
///
/// De kleuren komen uit het gekozen thema in `ThemeStore`; de namen hier
/// blijven de vaste woordenschat van de app.
enum AppTheme {
    @MainActor private static var palette: ThemePalette { ThemeStore.shared.palette }

    // Grond en inkt
    @MainActor static var cream: Color { palette.cream }
    @MainActor static var ink: Color { palette.ink }
    /// Voor tekst die rechtstreeks op de achtergrond staat; wijkt alleen in
    /// het nachtthema af van `ink`.
    @MainActor static var headline: Color { palette.headline }
    @MainActor static var sunk: Color { palette.sunk }

    // Accenten
    @MainActor static var amber: Color { palette.amber }
    @MainActor static var coral: Color { palette.coral }
    @MainActor static var mint: Color { palette.mint }
    @MainActor static var sky: Color { palette.sky }

    // Zachte vlakken achter iconen
    @MainActor static var tintAmber: Color { palette.tintAmber }
    @MainActor static var tintSky: Color { palette.tintSky }
    @MainActor static var tintCoral: Color { palette.tintCoral }
    @MainActor static var tintMint: Color { palette.tintMint }
    @MainActor static var tintStone: Color { palette.tintStone }

    // Tekst
    @MainActor static var faint: Color { palette.faint }
    @MainActor static var soft: Color { palette.soft }
    @MainActor static var dim: Color { palette.dim }

    // Uitgeschakeld
    @MainActor static var offFill: Color { palette.offFill }
    @MainActor static var offInk: Color { palette.offInk }

    // Kaarten
    /// Kaarten en knoppen; wit behalve in het nachtthema.
    @MainActor static var card: Color { palette.card }
    /// Gedempte tekst óp een kaart: altijd inkt-gebaseerd, want `soft` en
    /// `dim` zijn voor tekst op de achtergrond bedoeld.
    @MainActor static var cardSoft: Color { palette.ink.opacity(0.65) }
    @MainActor static var cardDim: Color { palette.ink.opacity(0.42) }

    /// De rand en de dikte van een vlak: dezelfde kleur, een stuk donkerder.
    /// Zo ogen knoppen en tegels als snoepjes in plaats van als stickers met
    /// een zwarte inktlijn. Witte en grijze vlakken krijgen een zacht grijs.
    static func edge(_ fill: Color) -> Color {
        var h: CGFloat = 0, s: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        guard UIColor(fill).getHue(&h, saturation: &s, brightness: &b, alpha: &a) else {
            return Color(white: 0.85)
        }
        if s < 0.18 {
            return Color(hue: h, saturation: s, brightness: b * 0.87, opacity: a)
        }
        return Color(hue: h, saturation: min(1, s * 1.08), brightness: b * 0.80, opacity: a)
    }

    /// Zachte omtreklijn voor kaarten, pillen en lege vakjes.
    @MainActor static var line: Color { edge(palette.card) }

    /// Okki is in elk thema en in elk spel hetzelfde roze octopusje: de
    /// kinderen moeten hem herkennen, wat de achtergrond ook is.
    static let mascot = Color(red: 1.00, green: 0.48, blue: 0.61)
    static let mascotShade = Color(red: 0.88, green: 0.32, blue: 0.47)

    /// Alle tekst in de app komt hier langs; de maat komt uit `AppMetrics`,
    /// zodat een iPad grotere letters krijgt zonder aparte fontconstanten.
    static func rounded(_ size: CGFloat, _ weight: Font.Weight = .black) -> Font {
        .system(size: size, weight: weight, design: .rounded)
    }
}
