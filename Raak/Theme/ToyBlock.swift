import SwiftUI

/// Het kenmerk van deze stijl: een gevuld blok met daarachter hetzelfde blok
/// een paar punten lager, in een donkerdere tint van de vulling. Geen
/// vervaging en geen zwarte lijn: dat leest als een dik, indrukbaar snoepje.
/// Geef je geen rand- of schaduwkleur mee, dan volgt die uit de vulling.
// MainActor omdat de standaardwaarden uit het (MainActor-)thema komen.
@MainActor
struct ToyBlock: ViewModifier {
    var fill: Color
    var radius: CGFloat = 16
    var depth: CGFloat = 5
    var border: CGFloat = 3
    var borderColor: Color? = nil
    var shadowColor: Color? = nil

    func body(content: Content) -> some View {
        let edge = AppTheme.edge(fill)
        return content
            .background(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .fill(fill)
            )
            .overlay {
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .strokeBorder(borderColor ?? edge, lineWidth: border)
            }
            .background(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .fill(shadowColor ?? edge)
                    .offset(y: depth)
            )
    }
}

extension View {
    @MainActor
    func toyBlock(
        fill: Color,
        radius: CGFloat = 16,
        depth: CGFloat = 5,
        border: CGFloat = 3,
        borderColor: Color? = nil,
        shadowColor: Color? = nil
    ) -> some View {
        modifier(ToyBlock(
            fill: fill,
            radius: radius,
            depth: depth,
            border: border,
            borderColor: borderColor,
            shadowColor: shadowColor
        ))
    }
}

