import SwiftUI

/// Hoe Okki zich voelt. Het scherm kiest de bui; Okki speelt hem.
enum OkkiMood {
    /// Zweeft rustig, knippert en laat af en toe zijn bootje dansen.
    case idle
    /// Kijkt omhoog met een rond mondje en een vraagteken.
    case think
    /// Springt, zwaait snel en lacht met open mond.
    case cheer
}

/// Okki, het octopusje: een roze kopje met vier zwaaiende armpjes en in de
/// vijfde een zeilbootje, want in Raak speel je op zee. Dezelfde Okki als in
/// Dobbel en Memo, alleen met een ander speeltje in zijn arm. Getekend op een vlak van 120 bij 120,
/// zodat hij op elke maat even scherp blijft.
///
/// Puur decor: VoiceOver slaat hem over, want de tekst ernaast zegt al wat
/// er gebeurt. Met Verminder beweging staat hij stil.
struct OkkiView: View {
    var mood: OkkiMood = .idle
    var size: CGFloat = 120

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(minimumInterval: nil, paused: reduceMotion)) { context in
            let t = reduceMotion ? 0 : context.date.timeIntervalSinceReferenceDate
            Canvas { gc, canvasSize in
                gc.scaleBy(x: canvasSize.width / 120, y: canvasSize.height / 120)
                OkkiPainter(t: t, mood: mood).paint(&gc)
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// Tekent één beeldje van Okki op tijdstip `t`. Alle beweging is een sinus
/// van de tijd, zodat er geen staat nodig is en een bui meteen kan wisselen.
private struct OkkiPainter {
    let t: Double
    let mood: OkkiMood

    private static let body = AppTheme.mascot
    private static let shade = AppTheme.mascotShade
    private static let face = Color(red: 0.23, green: 0.08, blue: 0.13)

    private func wave(_ period: Double, _ phase: Double = 0) -> Double {
        sin((t / period + phase) * 2 * .pi)
    }

    private func cycle(_ period: Double) -> Double {
        (t / period).truncatingRemainder(dividingBy: 1)
    }

    private func circle(_ x: Double, _ y: Double, _ r: Double) -> Path {
        Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2))
    }

    func paint(_ gc: inout GraphicsContext) {
        let cheering = mood == .cheer

        // Hoe hoog hij zweeft of springt; negatief is omhoog.
        let lift: Double
        var tilt = 0.0
        if cheering {
            let p = cycle(0.7)
            lift = -16 * sin(p * .pi)
            tilt = 4 * sin(p * 2 * .pi)
        } else {
            lift = -3.5 + 3.5 * wave(mood == .think ? 3.2 : 2.4)
        }

        // Schaduw op de grond: kleiner naarmate hij hoger hangt.
        let shrink = 1 + lift / 40
        gc.fill(
            Path(ellipseIn: CGRect(x: 60 - 30 * shrink, y: 115 - 4 * shrink, width: 60 * shrink, height: 8 * shrink)),
            with: .color(.black.opacity(0.12))
        )

        var g = gc
        g.translateBy(x: 60, y: 86 + lift)
        g.rotate(by: .degrees(tilt))
        g.translateBy(x: -60, y: -86)

        // Vier armpjes die om de beurt zwaaien.
        let tentaclePeriod = cheering ? 0.5 : 1.4
        let tentacles: [(x: Double, bend: Double)] = [(36, -6), (52, 5), (68, -5), (84, 6)]
        for (i, tentacle) in tentacles.enumerated() {
            var tg = g
            tg.translateBy(x: tentacle.x, y: 78)
            tg.rotate(by: .degrees(9 * wave(tentaclePeriod, -Double(i) * 0.25)))
            var p = Path()
            p.move(to: .zero)
            p.addQuadCurve(to: CGPoint(x: 0, y: 26), control: CGPoint(x: tentacle.bend, y: 14))
            p.addQuadCurve(to: CGPoint(x: tentacle.bend > 0 ? 6 : -6, y: 32), control: CGPoint(x: -2, y: 32))
            tg.stroke(p, with: .color(Self.body), style: StrokeStyle(lineWidth: 10, lineCap: .round, lineJoin: .round))
        }

        // Het kopje, met een donkerdere rand onderaan voor wat dikte.
        var head = Path()
        head.move(to: CGPoint(x: 22, y: 66))
        head.addCurve(to: CGPoint(x: 60, y: 20), control1: CGPoint(x: 22, y: 36), control2: CGPoint(x: 40, y: 20))
        head.addCurve(to: CGPoint(x: 98, y: 66), control1: CGPoint(x: 80, y: 20), control2: CGPoint(x: 98, y: 36))
        head.addCurve(to: CGPoint(x: 60, y: 86), control1: CGPoint(x: 98, y: 82), control2: CGPoint(x: 82, y: 86))
        head.addCurve(to: CGPoint(x: 22, y: 66), control1: CGPoint(x: 38, y: 86), control2: CGPoint(x: 22, y: 82))
        head.closeSubpath()
        g.fill(head, with: .color(Self.body))

        var belly = Path()
        belly.move(to: CGPoint(x: 24, y: 74))
        belly.addCurve(to: CGPoint(x: 60, y: 86), control1: CGPoint(x: 30, y: 84), control2: CGPoint(x: 44, y: 86))
        belly.addCurve(to: CGPoint(x: 96, y: 74), control1: CGPoint(x: 76, y: 86), control2: CGPoint(x: 90, y: 84))
        belly.addCurve(to: CGPoint(x: 60, y: 82), control1: CGPoint(x: 88, y: 80), control2: CGPoint(x: 76, y: 82))
        belly.addCurve(to: CGPoint(x: 24, y: 74), control1: CGPoint(x: 44, y: 82), control2: CGPoint(x: 32, y: 80))
        belly.closeSubpath()
        g.fill(belly, with: .color(Self.shade))

        // Glimmers en wangetjes.
        g.fill(circle(44, 34, 4), with: .color(.white.opacity(0.45)))
        g.fill(circle(54, 28, 2.5), with: .color(.white.opacity(0.45)))
        g.fill(circle(36, 70, 5), with: .color(.white.opacity(0.35)))
        g.fill(circle(84, 70, 5), with: .color(.white.opacity(0.35)))

        paintArm(g, cheering: cheering)
        paintFace(g)

        if mood == .think {
            gc.draw(
                Text(verbatim: "?")
                    .font(.system(size: 22, weight: .black, design: .rounded))
                    .foregroundColor(Self.shade),
                at: CGPoint(x: 16, y: 22)
            )
        }
    }

    /// De zwaaiarm met het zeilbootje, dat hij elke paar tellen even
    /// omhoog laat dansen, alsof het over een golf gaat.
    private func paintArm(_ g: GraphicsContext, cheering: Bool) {
        var arm = g
        arm.translateBy(x: 96, y: 66)
        arm.rotate(by: .degrees(-14 + 14 * wave(cheering ? 0.35 : 1.2)))
        var path = Path()
        path.move(to: .zero)
        path.addQuadCurve(to: CGPoint(x: 14, y: -16), control: CGPoint(x: 14, y: -2))
        arm.stroke(path, with: .color(Self.body), style: StrokeStyle(lineWidth: 9, lineCap: .round))

        // Dansen: stil tot 60% van de cyclus, dan omhoog en weer terug, en
        // het bootje schommelt heen en weer in plaats van om te kiepen.
        let p = cycle(cheering ? 1.2 : 2.4)
        var up = 0.0
        var rock = 6 * wave(1.8)
        if p > 0.6 && p <= 0.9 {
            let k = (p - 0.6) / 0.3
            up = -14 * sin(k * .pi)
            rock = 22 * sin(k * 2 * .pi)
        }

        var boat = arm
        boat.translateBy(x: 14, y: -22 + up)
        boat.rotate(by: .degrees(rock))
        boat.scaleBy(x: 0.85, y: 0.85)
        paintBoat(&boat)
    }

    /// Een zeilbootje van een rode romp, een mastje en een wit zeil, met de
    /// randen in een donkerdere tint van hun eigen kleur, net als de tegels.
    private func paintBoat(_ g: inout GraphicsContext) {
        let hullColor = Color(red: 0.98, green: 0.36, blue: 0.30)
        var hull = Path()
        hull.move(to: CGPoint(x: -12, y: 0))
        hull.addLine(to: CGPoint(x: 12, y: 0))
        hull.addQuadCurve(to: CGPoint(x: 6, y: 7), control: CGPoint(x: 10, y: 6))
        hull.addLine(to: CGPoint(x: -6, y: 7))
        hull.addQuadCurve(to: CGPoint(x: -12, y: 0), control: CGPoint(x: -10, y: 6))
        hull.closeSubpath()
        g.fill(hull, with: .color(hullColor))
        g.stroke(hull, with: .color(AppTheme.edge(hullColor)), style: StrokeStyle(lineWidth: 1.5, lineJoin: .round))

        var mast = Path()
        mast.move(to: CGPoint(x: 0, y: 0))
        mast.addLine(to: CGPoint(x: 0, y: -19))
        g.stroke(mast, with: .color(Self.face), style: StrokeStyle(lineWidth: 1.8, lineCap: .round))

        var sail = Path()
        sail.move(to: CGPoint(x: 1.5, y: -18))
        sail.addQuadCurve(to: CGPoint(x: 1.5, y: -3), control: CGPoint(x: 14, y: -6))
        sail.closeSubpath()
        g.fill(sail, with: .color(.white))
        g.stroke(sail, with: .color(.black.opacity(0.15)), style: StrokeStyle(lineWidth: 1.5, lineJoin: .round))

        var flag = Path()
        flag.move(to: CGPoint(x: 0, y: -19))
        flag.addLine(to: CGPoint(x: -6, y: -16.5))
        flag.addLine(to: CGPoint(x: 0, y: -14))
        flag.closeSubpath()
        g.fill(flag, with: .color(Self.shade))
    }

    private func paintFace(_ g: GraphicsContext) {
        // Om de vier tellen even knipperen.
        let blink = cycle(4)
        let lid = (blink > 0.93 && blink < 0.97) ? 0.12 : 1.0
        for x in [46.0, 74.0] {
            g.fill(
                Path(ellipseIn: CGRect(x: x - 8.5, y: 54 - 10.5 * lid, width: 17, height: 21 * lid)),
                with: .color(.white)
            )
        }
        if lid > 0.5 {
            let look = mood == .think ? CGPoint(x: 2, y: -3) : CGPoint(x: 2, y: 2)
            for x in [46.0, 74.0] {
                g.fill(circle(x + look.x, 54 + look.y, 5), with: .color(Self.face))
                g.fill(circle(x + look.x + 1.5, 52 + look.y, 1.6), with: .color(.white))
            }
        }

        switch mood {
        case .idle:
            var smile = Path()
            smile.move(to: CGPoint(x: 52, y: 70))
            smile.addQuadCurve(to: CGPoint(x: 68, y: 70), control: CGPoint(x: 60, y: 78))
            g.stroke(smile, with: .color(Self.face), style: StrokeStyle(lineWidth: 4, lineCap: .round))
        case .think:
            g.fill(Path(ellipseIn: CGRect(x: 56, y: 68.5, width: 8, height: 9)), with: .color(Self.face))
        case .cheer:
            var grin = Path()
            grin.move(to: CGPoint(x: 50, y: 68))
            grin.addQuadCurve(to: CGPoint(x: 70, y: 68), control: CGPoint(x: 60, y: 82))
            grin.closeSubpath()
            g.fill(grin, with: .color(Self.face))
        }
    }
}

#Preview {
    HStack(spacing: 24) {
        OkkiView(mood: .idle)
        OkkiView(mood: .think)
        OkkiView(mood: .cheer)
    }
    .padding()
    .background(AppTheme.cream)
}
