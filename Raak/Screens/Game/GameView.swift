import SwiftUI

/// Houdt het spel bij elkaar: bewaart de voortgang en vertaalt schoten naar
/// trillingen, banners en vieringen. Het tekenwerk zit in de losse views.
///
/// Aan één toestel zijn de zeeën geheim; het overgavescherm dekt daarom bij
/// elke beurtwissel alles af tot de volgende speler klaar zit.
struct GameView: View {
    let engine: GameEngine
    /// Vervangt het spel door een vers potje met dezelfde deelnemers; de
    /// eigenaar van de cover wisselt de engine.
    let onRematch: () -> Void
    let onClose: () -> Void

    @Environment(ProfileStore.self) private var profileStore
    @Environment(GameStore.self) private var gameStore
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.metrics) private var m

    @State private var didRecordResult = false
    @State private var isNewRecord = false
    @State private var showResult = false
    /// Het overgavescherm aan één toestel; dekt de geheime zeeën af.
    @State private var showHandover = false
    @State private var showExitConfirm = false
    @State private var resultReveal: Task<Void, Never>?
    /// Geeft na een misser de beurt door zodra het kind de plons zag; de
    /// computerlus regelt zijn eigen missers.
    @State private var resolveDelay: Task<Void, Never>?
    @State private var shotPulse = 0
    @State private var turnPulse = 0
    @State private var winPulse = 0
    /// De laatste uitkomst kleurt de statuschip: amber bij raak, sky bij
    /// mis, coral bij gezonken. Neutraal zodra de beurt wisselt.
    @State private var lastOutcome: ShotOutcome?
    /// De korte knal bij een gezonken boot; verdwijnt vanzelf weer.
    @State private var showSinkCallout = false
    /// Wie de boot liet zinken: Okki juicht voor een kind en schrikt als de
    /// computer een boot van jou raakt.
    @State private var sinkOkkiMood: OkkiMood = .cheer
    @State private var sinkCallout: Task<Void, Never>?
    /// De uitleg wordt aangeboden, niet opgedrongen: dit is de vraag vooraf.
    @State private var showCoachOffer = false
    @State private var coachStep: CoachStep = .none
    @State private var coachVisible = false

    private enum ShotOutcome { case hit, miss, sunk }

    /// De eerste-keer-uitleg: hints die elk op hun moment verschijnen. Eerst
    /// de vloot, dan het eerste schot, en tot slot wat dat schot betekent.
    private enum CoachStep {
        case none, place, fire, miss, hit, salvo
    }

    /// Wie er naar het scherm hoort te kijken: solo altijd de mens, aan één
    /// toestel wie er schikt of aan de beurt is.
    private var viewerIndex: Int {
        if engine.mode == .versusComputer {
            return engine.players.firstIndex { !$0.isComputer } ?? 0
        }
        if engine.phase == .placement {
            return engine.arrangingPlayerIndex ?? 0
        }
        return engine.currentPlayerIndex
    }

    private var targetIndex: Int { (viewerIndex + 1) % max(engine.players.count, 1) }

    /// Aan één toestel zijn beide spelers mensen en is elk bord geheim.
    private var needsPrivacy: Bool { engine.mode == .versusFriends }

    var body: some View {
        ZStack {
            ThemedBackground()

            Group {
                if engine.phase == .placement, let arranging = engine.arrangingPlayerIndex {
                    PlacementView(engine: engine, playerIndex: arranging, onClose: requestLeave)
                } else {
                    battleContent
                }
            }
            .padding(.horizontal, m.gutter)
            .padding(.vertical, m.gutter * 0.5)
            // De hele kolom op één maximumbreedte, anders rekt de kop op een
            // iPad uit over het volle scherm.
            .frame(maxWidth: m.contentMaxWidth)
            .frame(maxWidth: .infinity)

            if showSinkCallout {
                SinkCalloutView(okkiMood: sinkOkkiMood)
                    .zIndex(2)
            }

            if coachBubbleShown {
                coachOverlay
                    .zIndex(2)
            }

            if showHandover {
                HandoverView(
                    player: handoverPlayer,
                    title: handoverTitle,
                    buttonTitle: String(localized: "Ik zit klaar!"),
                    onReady: {
                        withAnimation(.easeOut(duration: 0.2)) {
                            showHandover = false
                        }
                        // Aan één toestel pas na het doorgeven: de vraag hoort
                        // bij wie het toestel nu vasthoudt.
                        startCoachingIfNeeded()
                    }
                )
                .transition(.opacity)
                .zIndex(3)
            }

            if showResult {
                GameResultOverlay(
                    players: engine.players,
                    winnerProfileIDs: engine.winnerProfileIDs,
                    message: engine.turnMessage,
                    hitCounts: engine.players.indices.map(engine.hitCount(of:)),
                    shipsSunk: engine.players.indices.map(engine.shipsSunk(by:)),
                    isNewRecord: isNewRecord,
                    onRematch: onRematch,
                    onClose: onClose
                )
                .zIndex(4)
            }

            if showExitConfirm {
                ToyDialog(
                    title: String(localized: "Spel verlaten?"),
                    message: String(localized: "Je voortgang wordt bewaard."),
                    confirmTitle: String(localized: "Verlaten"),
                    cancelTitle: String(localized: "Doorspelen"),
                    onConfirm: leave,
                    onCancel: {
                        withAnimation(.easeOut(duration: 0.15)) {
                            showExitConfirm = false
                        }
                    }
                )
                .zIndex(5)
            }

            if showCoachOffer {
                ToyDialog(
                    title: String(localized: "Eerste keer Raak?"),
                    message: String(localized: "Wil je tijdens het spelen korte uitleg krijgen?"),
                    confirmTitle: String(localized: "Ja, leg uit!"),
                    cancelTitle: String(localized: "Nee, ik kan het al"),
                    onConfirm: acceptCoaching,
                    onCancel: declineCoaching
                )
                .zIndex(5)
            }
        }
        .task(id: engine.currentPlayerIndex) {
            await engine.playComputerTurnIfNeeded()
        }
        .onAppear {
            if engine.isFinished {
                // Een hervat spel dat toch al uit bleek: meteen de eindstand.
                showResult = true
            } else if needsPrivacy {
                // Ook bij de start: zo komt het toestel gegarandeerd bij de
                // juiste speler terecht, ook na een hervatting.
                showHandover = true
            } else {
                // Aan één toestel wacht de vraag tot na het doorgeefscherm.
                startCoachingIfNeeded()
            }
        }
        .onChange(of: engine.saveVersion) { _, _ in
            persistProgress()
        }
        .onChange(of: engine.hitPulse) { _, _ in
            lastOutcome = .hit
            winPulse += 1
            SoundPlayer.shared.play(.score)
            AccessibilityNotification.Announcement(String(localized: "Raak!")).post()
            coachAfterShot(.hit)
        }
        .onChange(of: engine.missPulse) { _, _ in
            lastOutcome = .miss
            shotPulse += 1
            SoundPlayer.shared.play(.drop)
            AccessibilityNotification.Announcement(String(localized: "Mis, plons in het water")).post()
            coachAfterShot(.miss)
        }
        .onChange(of: engine.sunkPulse) { _, _ in
            lastOutcome = .sunk
            winPulse += 1
            SoundPlayer.shared.play(.score)
            AccessibilityNotification.Announcement(engine.turnMessage).post()
            sinkOkkiMood = engine.currentPlayer.isComputer ? .think : .cheer
            presentSinkCallout()
            coachAfterShot(.sunk)
        }
        .onChange(of: engine.isResolving) { _, resolving in
            resolveDelay?.cancel()
            guard resolving, !engine.currentPlayer.isComputer else { return }
            resolveDelay = Task {
                try? await Task.sleep(for: .milliseconds(reduceMotion ? 1000 : 1300))
                guard !Task.isCancelled else { return }
                engine.finishMiss()
            }
        }
        .onChange(of: engine.isFinished) { _, finished in
            guard finished else { return }
            gameDidFinish()
        }
        .onChange(of: engine.turnJustChanged) { _, changed in
            guard changed else { return }
            lastOutcome = nil
            presentTurnChange()
            coachAfterTurnChange()
            engine.acknowledgeTurnChange()
        }
        .sensoryFeedback(.impact(flexibility: .solid, intensity: 0.7), trigger: shotPulse)
        .sensoryFeedback(.selection, trigger: turnPulse)
        .sensoryFeedback(.success, trigger: winPulse)
    }

    // MARK: - Deelviews

    /// Het schietscherm: de vijandelijke zee groot om op te mikken, de eigen
    /// zee klein ter controle eronder.
    private var battleContent: some View {
        VStack(spacing: m.gutter * 0.7) {
            topBar

            GameHeaderView(
                players: engine.players,
                currentPlayerID: engine.currentPlayer.id,
                hitCount: engine.hitCount(of:)
            )

            statusLine

            BoardGridView(
                board: engine.boards[targetIndex],
                showsShips: false,
                isEnabled: engine.canFire && viewerIndex == engine.currentPlayerIndex,
                lastShot: engine.lastShotBoardIndex == targetIndex ? engine.lastShot : nil,
                onFire: { engine.fire(at: $0) }
            )
            // Vierkant in plaats van gulzig: zo sluit de vlootlegende aan op
            // het bord en valt er op een lang scherm geen gat middenin.
            .aspectRatio(1, contentMode: .fit)

            FleetLegendView(ships: engine.boards[targetIndex].ships)

            Text("JOUW ZEE")
                .font(AppTheme.rounded(m.captionSize * 0.82))
                .kerning(1.4)
                .foregroundStyle(AppTheme.faint)

            BoardGridView(
                board: engine.boards[viewerIndex],
                showsShips: true,
                isEnabled: false,
                // Ook hier de highlight: zo zie je meteen wáár de ander
                // net op jouw zee schoot.
                lastShot: engine.lastShotBoardIndex == viewerIndex ? engine.lastShot : nil
            )
            .frame(height: m.discSize * 3.0)
        }
    }

    /// De spelstand als toy-chip onder de kop: wie er mag, raak of mis.
    /// Het kleuraccent volgt de uitkomst, zodat een kind één duidelijk
    /// "ding" heeft om naar te kijken. Tijdens het eindscherm wijkt hij.
    private var statusLine: some View {
        Text(engine.turnMessage)
            .font(AppTheme.rounded(m.bodySize, .bold))
            .foregroundStyle(AppTheme.ink)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .padding(.horizontal, m.gutter)
            .padding(.vertical, m.gutter * 0.45)
            .frame(maxWidth: .infinity)
            .toyBlock(fill: statusFill, radius: m.cellCorner, depth: m.shallowDepth, border: m.thinBorder + 0.5)
            .animation(.easeOut(duration: 0.15), value: engine.turnMessage)
            .opacity(showResult ? 0 : 1)
    }

    private var statusFill: Color {
        switch lastOutcome {
        case .hit: AppTheme.tintAmber
        case .miss: AppTheme.tintSky
        case .sunk: AppTheme.tintCoral
        case nil: AppTheme.card
        }
    }

    /// De dunne bovenrand: schot- en botenteller (passieve meta-info) met
    /// de sluitknop ernaast.
    private var topBar: some View {
        HStack(spacing: 8) {
            let shot = Text("Schot \(engine.attempts + (engine.isFinished ? 0 : 1))")
            let boats = Text("Nog \(engine.boards[targetIndex].shipsAfloat) boten")
            Text("\(shot) · \(boats)")
                .textCase(.uppercase)
                .font(AppTheme.rounded(m.captionSize * 0.92))
                .kerning(1.6)
                .foregroundStyle(AppTheme.faint)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.leading, 4)

            Button(action: requestLeave) {
                Label("Spel verlaten", systemImage: "xmark")
                    .labelStyle(.iconOnly)
                    .font(.system(size: m.captionSize + 2, weight: .black))
                    .foregroundStyle(AppTheme.ink)
                    .frame(width: m.tapTarget, height: m.tapTarget)
            }
            .buttonStyle(ToyButtonStyle(fill: AppTheme.card, radius: m.cellCorner, depth: m.shallowDepth, border: m.thinBorder))
        }
    }

    // MARK: - Zetten

    /// Een afgelopen spel valt niets meer te bewaren, dus dan slaan we de
    /// bevestiging over.
    private func requestLeave() {
        if engine.isFinished {
            leave()
        } else {
            withAnimation(.easeOut(duration: 0.15)) {
                showExitConfirm = true
            }
        }
    }

    private func leave() {
        persistProgress()
        onClose()
    }

    // MARK: - Eerste-keer-uitleg

    /// Alleen bij een vers spel met een mens aan zet — en dan nog als vraag,
    /// want ongevraagde uitleg is vervelend voor wie het spel al kent. Niet
    /// tijdens de beurt van de computer; aan één toestel roept pas het
    /// doorgeefscherm dit aan als het weggetikt is.
    private func startCoachingIfNeeded() {
        let humanAtTurn = engine.phase == .placement
            ? engine.arrangingPlayerIndex != nil
            : !engine.currentPlayer.isComputer
        guard !CoachTour.seen,
              coachStep == .none,
              !showCoachOffer,
              engine.attempts == 0,
              !engine.isFinished,
              humanAtTurn else { return }
        withAnimation(.easeOut(duration: 0.15)) {
            showCoachOffer = true
        }
    }

    private func acceptCoaching() {
        withAnimation(.easeOut(duration: 0.15)) {
            showCoachOffer = false
        }
        advanceCoach(to: engine.phase == .placement ? .place : .fire)
    }

    private func declineCoaching() {
        // Niet meer vragen: wie het al kan, kan het volgende potje ook al.
        CoachTour.seen = true
        withAnimation(.easeOut(duration: 0.15)) {
            showCoachOffer = false
        }
    }

    private func advanceCoach(to step: CoachStep) {
        coachStep = step
        withAnimation(reduceMotion ? .easeOut(duration: 0.15) : .spring(response: 0.35, dampingFraction: 0.8)) {
            coachVisible = true
        }
    }

    private func hideCoachBubble() {
        withAnimation(.easeOut(duration: 0.15)) {
            coachVisible = false
        }
    }

    private func finishCoaching() {
        CoachTour.seen = true
        coachStep = .none
        withAnimation(.easeOut(duration: 0.15)) {
            coachVisible = false
        }
    }

    /// De bubbel wijkt voor het doorgeefscherm en het eindscherm, en de
    /// schiethint wacht tot er weer een mens aan zet is.
    private var coachBubbleShown: Bool {
        guard coachVisible, !showHandover, !showResult else { return false }
        if coachStep == .fire {
            return engine.phase == .playing && !engine.currentPlayer.isComputer
        }
        return true
    }

    /// Het eerste eigen schot zegt wat er nu gebeurt; daarmee is de
    /// rondleiding rond. Het volgende schot ruimt de laatste bubbel op.
    private func coachAfterShot(_ outcome: ShotOutcome) {
        guard !engine.currentPlayer.isComputer else { return }
        switch coachStep {
        case .fire:
            if engine.isFinished {
                finishCoaching()
                return
            }
            CoachTour.seen = true
            if engine.variant == .salvo {
                advanceCoach(to: .salvo)
            } else {
                advanceCoach(to: outcome == .miss ? .miss : .hit)
            }
        case .miss, .hit:
            finishCoaching()
        case .none, .place, .salvo:
            break
        }
    }

    /// Na het vlootleggen volgt de schiethint (ook voor de tweede speler
    /// aan één toestel); na de eerste beurtwissel is de uitleg klaar.
    private func coachAfterTurnChange() {
        switch coachStep {
        case .place:
            advanceCoach(to: engine.phase == .placement ? .place : .fire)
        case .miss, .hit, .salvo:
            // Solo blijft "nu is de ander" staan zolang de computer schiet;
            // is er weer een mens aan zet, dan is de rondleiding klaar.
            if needsPrivacy || !engine.currentPlayer.isComputer {
                finishCoaching()
            }
        case .none, .fire:
            break
        }
    }

    @ViewBuilder
    private var coachOverlay: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 0)
            switch coachStep {
            case .place:
                // Boven de knoppen Schud en Klaar!.
                CoachBubbleView(
                    text: String(localized: "Tik op Schud tot je vloot goed ligt, en dan op Klaar!"),
                    onDismiss: hideCoachBubble
                )
                .padding(.bottom, m.defaultButton.height + m.gutter * 2)
            case .fire:
                // Onderaan, over de eigen zee: zo blijft de zee van de ander
                // vrij om op te mikken.
                CoachBubbleView(
                    text: String(localized: "Tik op een vakje in de zee van de ander om te schieten."),
                    onDismiss: hideCoachBubble
                )
                .padding(.bottom, m.gutter * 2)
            case .miss:
                CoachBubbleView(
                    text: String(localized: "Mis! Nu is de ander aan de beurt."),
                    onDismiss: hideCoachBubble
                )
                .padding(.bottom, m.gutter * 2)
            case .hit:
                CoachBubbleView(
                    text: String(localized: "Raak! Je mag meteen nog een keer schieten."),
                    onDismiss: hideCoachBubble
                )
                .padding(.bottom, m.gutter * 2)
            case .salvo:
                CoachBubbleView(
                    text: String(localized: "Bij Salvo schiet je zo vaak als je nog boten hebt. Daarna is de ander aan de beurt."),
                    onDismiss: hideCoachBubble
                )
                .padding(.bottom, m.gutter * 2)
            case .none:
                EmptyView()
            }
        }
        .padding(.horizontal, 24)
    }

    // MARK: - Reacties op het spel

    /// Wie het toestel moet krijgen: tijdens het vlootleggen de schikker,
    /// daarna wie er mag schieten.
    private var handoverPlayer: GamePlayer {
        if engine.phase == .placement, let arranging = engine.arrangingPlayerIndex {
            return engine.players[arranging]
        }
        return engine.currentPlayer
    }

    private var handoverTitle: String {
        engine.phase == .placement
            ? String(localized: "Leg je vloot klaar — de ander mag niet spieken!")
            : String(localized: "Jouw beurt om te schieten. De zeeën blijven geheim!")
    }

    /// Aan één toestel dekt het overgavescherm de zeeën af; solo volstaat de
    /// statusregel — een banner erbovenop was een dubbele melding.
    private func presentTurnChange() {
        guard !engine.isFinished else { return }
        turnPulse += 1
        SoundPlayer.shared.play(.turn)
        if needsPrivacy {
            AccessibilityNotification.Announcement(
                String(localized: "Geef het toestel aan \(handoverPlayer.name)")
            ).post()
            withAnimation(reduceMotion ? .easeOut(duration: 0.15) : .spring(response: 0.35, dampingFraction: 0.8)) {
                showHandover = true
            }
            return
        }
        AccessibilityNotification.Announcement(
            engine.currentPlayer.isComputer
                ? engine.turnMessage
                : String(localized: "Jij bent aan de beurt")
        ).post()
    }

    /// De knal even laten staan en dan vanzelf laten gaan. Een nieuwe
    /// treffer onderbreekt de vorige, zodat er nooit twee overlappen.
    private func presentSinkCallout() {
        sinkCallout?.cancel()
        sinkCallout = Task {
            withAnimation(reduceMotion ? .easeOut(duration: 0.15) : .spring(response: 0.3, dampingFraction: 0.6)) {
                showSinkCallout = true
            }
            try? await Task.sleep(for: .milliseconds(1100))
            guard !Task.isCancelled else { return }
            withAnimation(.easeOut(duration: 0.2)) {
                showSinkCallout = false
            }
        }
    }

    private func gameDidFinish() {
        winPulse += 1
        SoundPlayer.shared.play(.fanfare)
        recordResult()
        AccessibilityNotification.Announcement(engine.turnMessage).post()
        // Het zinkende schip eerst even laten zien; daarna pas de eindstand
        // eroverheen.
        resultReveal?.cancel()
        resultReveal = Task {
            try? await Task.sleep(for: .milliseconds(reduceMotion ? 400 : 1200))
            guard !Task.isCancelled else { return }
            withAnimation(reduceMotion ? .easeOut(duration: 0.15) : .spring(response: 0.35, dampingFraction: 0.8)) {
                showResult = true
            }
        }
    }

    private func recordResult() {
        guard !didRecordResult else { return }
        didRecordResult = true
        let hitCounts = engine.players.indices.map(engine.hitCount(of:))
        // Record checken vóór de statistieken worden bijgewerkt; het eerste
        // potje ooit telt niet als record.
        if engine.winnerProfileIDs.count == 1,
           let winnerIndex = engine.players.indices.first(where: { engine.winnerProfileIDs.contains(engine.players[$0].profileID) }),
           let profile = profileStore.humanProfiles.first(where: { $0.id == engine.players[winnerIndex].profileID }),
           profile.gamesPlayed > 0,
           hitCounts[winnerIndex] > profile.mostHits {
            isNewRecord = true
        }
        gameStore.clear()
        profileStore.recordGameResult(
            players: engine.players,
            winnerProfileIDs: engine.winnerProfileIDs,
            hitCounts: hitCounts
        )
    }

    private func persistProgress() {
        if engine.isFinished {
            gameStore.clear()
        } else {
            gameStore.save(engine.snapshot)
        }
    }
}

#Preview {
    let profiles = [
        PlayerProfile(name: "Lene", avatarColorIndex: 0),
        PlayerProfile(name: "Ellis", avatarColorIndex: 1)
    ]
    GameView(
        engine: GameEngine(mode: .versusFriends, profiles: profiles),
        onRematch: {},
        onClose: {}
    )
    .environment(ProfileStore(fileURL: URL.temporaryDirectory.appending(path: "preview-\(UUID()).json")))
    .environment(GameStore(fileURL: URL.temporaryDirectory.appending(path: "preview-\(UUID()).json")))
    .appMetrics()
}
