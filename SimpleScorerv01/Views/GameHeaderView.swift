//
//  GameHeaderView.swift
//  SimpleScorerv01
//
//  Created by Stephane Giloppe on 10/28/26.
//  Copyright © 2026 Stephane Giloppe. All rights reserved.
//

import SwiftUI

// Top of the scores screens : the game played and its options, discreet like the arrows at the bottom.
// Above the cards and scrolling with them : out of sight while playing, the cards pulled down show it
struct GameHeaderView: View {

    @EnvironmentObject var game : Game
    @EnvironmentObject var displayInfo : GlobalDisplayInfo
    @ObservedObject var live = LiveShare.shared
    @State private var showOptions = false

    static let height = CGFloat(56)

    var body: some View {
        HStack {
            Text(game.rules?.displayName ?? "")
                .font(Font.system(size: 30, weight: .semibold, design: .rounded))
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .foregroundColor(.gray)

            Spacer()

            // Order of the cards : table order, highest first, lowest first
            if displayInfo.screenDisplayed == .scoreCards {
                Image(systemName: "arrow.up.arrow.down")
                    .font(.system(size: 22, weight: .light))
                    .foregroundColor(.gray)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
                    .onTapGesture {
                        UIImpactFeedbackGenerator(style: .soft).impactOccurred()
                        withAnimation {
                            displayInfo.cardOrder = displayInfo.cardOrder.next
                        }
                    }
            }

            // Streamed to the devices nearby : in sight, stopped from the options
            if live.role == .streaming {
                Image(systemName: "dot.radiowaves.left.and.right")
                    .font(.system(size: 22, weight: .light))
                    .foregroundColor(.green)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
                    .onTapGesture {
                        showOptions = true
                    }
            }

            // Options of the game and its stream to the devices nearby, for every game
            if game.rules != nil {
                Image(systemName: "gearshape")
                    .font(.system(size: 24, weight: .light))
                    .foregroundColor(.gray)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
                    .onTapGesture {
                        showOptions = true
                    }
            }
        }
        .padding(.horizontal, 20)
        .frame(height: GameHeaderView.height)
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(Color.gray.opacity(0.3))
                .frame(height: 0.5)
        }
        .sheet(isPresented: $showOptions) {
            GameOptionsView()
                .environmentObject(game)
        }
    }
}

struct GameOptionsView: View {

    @Environment(\.colorScheme) var colorScheme
    @Environment(\.dismiss) var dismiss
    @EnvironmentObject var game : Game
    @ObservedObject var live = LiveShare.shared

    var isStreaming : Bool { live.role == .streaming }

    var streamStatus : String {
        switch live.viewerCount {
        case 0: return L("Live : open %@ on the iPad, gear of the first screen, Watch a game nearby.", AppConfig.appName)
        case 1: return L("Live : 1 device watching")
        default: return L("Live : %ld devices watching", live.viewerCount)
        }
    }

    // Custom chip picked : the target is typed
    @State private var isCustomTarget = false
    
    var targets : [Int] {
        GameOptions.targets(for: game.activeKind)
    }
    
    // Custom chip picked, or a target typed before
    var showsCustomTarget : Bool {
        guard GameOptions.allowsCustomTarget(game.activeKind) else { return false }
        return isCustomTarget || !targets.contains(game.target ?? 0)
    }
    
    // 0 stands for the Custom chip
    var targetSelection : Binding<Int> {
        Binding(
            get: { showsCustomTarget ? 0 : game.target ?? 0 },
            set: {
                isCustomTarget = $0 == 0
                if $0 != 0 {
                    game.options.target = $0
                }
            })
    }
    
    var targetValue : Binding<Int> {
        Binding(
            get: { game.target ?? 0 },
            set: { game.options.target = $0 })
    }
    
    // Uno : to the target, or in a number of rounds
    var playsRounds : Binding<Bool> {
        Binding(
            get: { game.options.unoRounds != nil },
            set: { game.options.unoRounds = $0 ? GameOptions.defaultUnoRounds : nil })
    }
    
    var roundsValue : Binding<Int> {
        Binding(
            get: { game.options.unoRounds ?? GameOptions.defaultUnoRounds },
            set: { game.options.unoRounds = $0 })
    }

    // How the app counts, in one sentence, so the players know which variant is played
    var rulesSummary : String {
        switch game.activeKind {
        case .molkky:
            return L("Exactly 50 to win. Going over 50 sends you back to 25.")
        case .coinche:
            let options = game.options
            var rules = options.coincheScoring == .announced
                ? L("A contract made scores the contract announced, × 2 when coinchée, × 4 when surcoinchée. A contract down gives 160 to the other team, 250 for a capot, × 2 or × 4 as well.")
                : L("A contract made scores the contract plus the card points rounded to the ten. Coinchée made : 160 + contract × 2 or × 4. A contract down gives 160 + contract to the other team.")
            rules += " " + (options.coincheDefenseScores ? L("The defense scores its card points.") : L("Only the taking team scores."))
            rules += " " + (options.coincheBelote ? L("Belote +20 to its holder.") : L("Belote is not counted."))
            return rules + " " + L("With 4 players, 1st & 2nd play against 3rd & 4th.")
        case .belote:
            return L("The taker has to make more than the defense, belote included : each team then scores its points. Otherwise the defense scores 162. Capot : 252. Belote +20, always kept by its holder. A tie : the defense scores its points, those of the taker go to the winner of the next deal.") + " " + L("With 4 players, 1st & 2nd play against 3rd & 4th.")
        case .tarot:
            let petit = game.options.tarotPetitDefense ? L("Petit au bout ±10 × contract, for the attack or the defense") : L("Petit au bout +10 × contract, for the attack only")
            return L("French federation scoring : 25 + difference, times the contract (×1, ×2, ×4, ×6). %@. Poignée 20 / 30 / 40 to the winning side. Chelem not counted.", petit)
        case .scrabble:
            return L("The points are added up, the highest score wins.")
        case .uno:
            if let rounds = game.roundsToPlay {
                return game.options.unoLowestWins
                    ? L("The points are added up. After %ld rounds, the lowest score wins. The points can still be counted after : the lowest score keeps the lead.", rounds)
                    : L("The points are added up. After %ld rounds, the highest score wins. The points can still be counted after : the highest score keeps the lead.", rounds)
            }
            return game.options.unoLowestWins
                ? L("The points are added up. The game ends at the target, the lowest score wins.")
                : L("The points are added up. The game ends at the target, the highest score wins.")
        case .petanque:
            return L("The points are added up. The game ends at the target, the highest score wins.")
        case .gangOfFour:
            return L("The points are added up. The game ends at 100, the lowest score wins. The direction of play changes every round.")
        case .cabo:
            return L("The points are added up. The game ends at 100, the lowest score wins.")
        case .darts:
            switch game.rules?.darts {
            case .x501?, .x301?:
                let finish = game.options.dartsDoubleOut
                    ? L("The last dart must be a double : 1 left is a bust as well.")
                    : L("Any dart can finish.")
                return L("Each turn, enter the points of the 3 darts (180 at most) : they are taken off %ld. Going under 0 is a bust, the turn counts nothing. %@ First to exactly 0 wins.", game.rules?.target ?? 501, finish)
            case .cricket?:
                return game.options.cricketCutThroat
                    ? L("Only 15 to 20 and the bull count. 3 marks close a number (double = 2, triple = 3). Once closed, each new hit gives its points to the opponents who haven't closed it. Tap the numbers hit on the board, the points are counted : close everything with the fewest points to win.")
                    : L("Only 15 to 20 and the bull count. 3 marks close a number (double = 2, triple = 3). Once closed, each new hit scores its points for you while an opponent hasn't closed it. Tap the numbers hit on the board, the points are counted : close everything with the most points to win.")
            case .aroundTheClock?:
                return L("Hit 1, then 2… up to 20, then the bull (21). Each turn, the arrows move the player to the number reached. First to the bull wins.")
            case .shanghai?:
                return L("7 rounds : round 1 on the 1, round 2 on the 2… Count the singles, doubles and triples of that number, the points are counted. Hitting all three in one turn is a Shanghai and wins at once. Otherwise the highest score after 7 rounds wins.")
            case nil:
                return ""
            }
        case .universal:
            if let rules = game.rules, rules.isInLibrary {
                return L("%@ needs %@ : scores are entered freely.", rules.displayName, rules.playerCountHint)
            }
            return ""
        }
    }

    var body: some View {
        ZStack {
            (colorScheme == .dark ? Color.midnightBlue : Color.offWhite).edgesIgnoringSafeArea(.all)

            VStack(spacing: 0) {
                HStack {
                    Text(game.rules?.displayName ?? "")
                        .font(.system(.largeTitle, design: .rounded))
                        .fontWeight(.semibold)
                        .foregroundColor(.gray)
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                    // Stream to an iPad or another iPhone nearby, the scores shown there as here
                    Image(systemName: "dot.radiowaves.left.and.right")
                        .font(.system(size: 22, weight: isStreaming ? .semibold : .light))
                        .foregroundColor(isStreaming ? .green : .gray)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                        .onTapGesture {
                            UIImpactFeedbackGenerator(style: .soft).impactOccurred()
                            if isStreaming {
                                live.stop()
                            } else {
                                live.startStreaming(game)
                            }
                        }
                    Spacer()
                    Image(systemName: "xmark")
                        .font(.system(size: 22, weight: .light))
                        .foregroundColor(.gray)
                        .padding()
                        .contentShape(Rectangle())
                        .onTapGesture {
                            dismiss()
                        }
                }
                .padding([.horizontal, .top])

                ScrollView {
                    VStack(alignment: .leading, spacing: 24) {

                        if isStreaming {
                            Text(streamStatus)
                                .font(Font.system(size: 17, weight: .light, design: .rounded))
                                .foregroundColor(.green)
                                .fixedSize(horizontal: false, vertical: true)
                        }

                        if game.activeKind == .uno {
                            RoundSection(title: L("Game ends")) {
                                ChoiceChips(items: [false, true], selection: playsRounds, columns: 2) { $0 ? L("After rounds") : L("At a score") }
                            }
                        }
                        
                        if let rounds = game.roundsToPlay {
                            RoundSection(title: L("Number of rounds")) {
                                NumberField(value: roundsValue, unit: rounds > 1 ? L("rounds") : L("round"))
                            }
                        } else if !targets.isEmpty {
                            RoundSection(title: L("Game ends at")) {
                                let custom = GameOptions.allowsCustomTarget(game.activeKind)
                                ChoiceChips(items: targets + (custom ? [0] : []), selection: targetSelection, minimumWidth: custom ? 80 : 64) { $0 == 0 ? L("Custom") : "\($0)" }
                                if showsCustomTarget {
                                    NumberField(value: targetValue, unit: L("points"), focusOnAppear: isCustomTarget)
                                }
                            }
                        }

                        if game.activeKind == .molkky {
                            RoundSection(title: L("3 misses in a row")) {
                                ChoiceChips(items: [true, false], selection: $game.options.molkkyMissesOut) { $0 ? L("Out") : L("Keep playing") }
                            }
                        }

                        if game.activeKind == .coinche {
                            RoundSection(title: L("Scoring")) {
                                ChoiceList(items: [CoincheDeal.Scoring.announced, .pointsMade], selection: $game.options.coincheScoring) {
                                    $0 == .announced ? L("Contract announced") : L("Contract + card points")
                                }
                            }
                            RoundSection(title: L("Defense card points")) {
                                ChoiceChips(items: [false, true], selection: $game.options.coincheDefenseScores, minimumWidth: 150) { $0 ? L("Counted") : L("Not counted") }
                            }
                            RoundSection(title: L("Belote · Rebelote +20")) {
                                ChoiceChips(items: [false, true], selection: $game.options.coincheBelote, minimumWidth: 150) { $0 ? L("Counted") : L("Not counted") }
                            }
                        }
                        
                        if game.activeKind == .tarot {
                            RoundSection(title: L("Petit au bout by the defense")) {
                                ChoiceChips(items: [false, true], selection: $game.options.tarotPetitDefense, minimumWidth: 150) { $0 ? L("Counted") : L("Not counted") }
                            }
                        }
                        
                        if game.countsDown {
                            RoundSection(title: L("Finish")) {
                                ChoiceList(items: [true, false], selection: $game.options.dartsDoubleOut) {
                                    $0 ? L("On a double · double out") : L("Any dart · straight out")
                                }
                            }
                        }
                        
                        if game.isCricket {
                            RoundSection(title: L("Points")) {
                                ChoiceList(items: [false, true], selection: $game.options.cricketCutThroat) {
                                    $0 ? L("Given to the opponents · cut-throat, lowest wins") : L("For the player · classic, highest wins")
                                }
                            }
                        }
                        
                        if game.activeKind == .uno {
                            RoundSection(title: L("Winner")) {
                                ChoiceList(items: [false, true], selection: $game.options.unoLowestWins) {
                                    $0 ? L("Lowest score") : L("Highest score · official")
                                }
                            }
                        }

                        // Nothing to say for the games outside the library
                        if !rulesSummary.isEmpty {
                            RoundSection(title: L("Rules")) {
                                Text(rulesSummary)
                                    .font(Font.system(size: 17, weight: .light, design: .rounded))
                                    .foregroundColor(.gray)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                    .padding()
                }
            }
        }
    }
}

// A number typed by the players : the value changes only for a number above 0
struct NumberField: View {
    @Binding var value : Int
    var unit : String
    var focusOnAppear = false
    
    @State private var text = ""
    @FocusState private var focused : Bool
    
    var body: some View {
        HStack(spacing: 12) {
            TextField("", text: $text)
                .keyboardType(.numberPad)
                .focused($focused)
                .font(Font.system(size: 18, weight: .semibold, design: .rounded))
                .foregroundColor(.gray)
                .multilineTextAlignment(.center)
                .frame(width: 100, height: 44)
                .overlay(
                    RoundedRectangle(cornerRadius: 14)
                        .stroke(Color.gray.opacity(0.5), lineWidth: 1)
                )
            Text(unit)
                .font(Font.system(size: 18, weight: .light, design: .rounded))
                .foregroundColor(.gray)
        }
        .onAppear {
            text = "\(value)"
            focused = focusOnAppear
        }
        .onChange(of: text) {
            if let number = Int(text.filter(\.isNumber).prefix(5)), number > 0 {
                value = number
            }
        }
        // Left empty or at 0 : the value kept is shown again
        .onChange(of: focused) {
            if !focused {
                text = "\(value)"
            }
        }
        // Changed elsewhere, by the device streaming the game
        .onChange(of: value) {
            if !focused {
                text = "\(value)"
            }
        }
    }
}

struct GameHeaderView_Previews: PreviewProvider {
    static var previews: some View {
        let game = Game(withTestPlayers: ())
        game.rules = GameLibrary.rules(named: "Coinche")
        return VStack {
            GameHeaderView()
            Spacer()
        }
        .environmentObject(game)
        .environmentObject(GlobalDisplayInfo())
    }
}
