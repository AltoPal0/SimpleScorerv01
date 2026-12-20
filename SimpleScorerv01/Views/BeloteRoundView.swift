//
//  BeloteRoundView.swift
//  SimpleScorerv01
//
//  Created by Stephane Giloppe on 12/19/26.
//  Copyright © 2026 Stephane Giloppe. All rights reserved.
//

import SwiftUI

struct BeloteRoundView: View {

    @EnvironmentObject var game : Game

    var playerID : UUID
    var onConfirm : ([UUID : Int]) -> Void

    @State private var takerTeam = 0
    // Card points of the taking team, nil until typed
    @State private var takerPoints : Int?
    // Chips : -1 for none, team 0 or team 1
    @State private var capot = -1
    @State private var belote = -1

    var deal : BeloteDeal {
        BeloteDeal(takerTeam: takerTeam,
                   takerPoints: takerPoints ?? 0,
                   capotTeam: capot < 0 ? nil : capot,
                   beloteTeam: belote < 0 ? nil : belote,
                   pending: game.belotePending)
    }

    var isEntered : Bool { takerPoints != nil || capot >= 0 }

    // Every member of a team gets the team points
    var points : [UUID : Int] {
        let teamScores = deal.teamScores()
        var points = [UUID : Int]()
        for playerScore in game.playerScores {
            points[playerScore.player.id] = teamScores[game.team(of: playerScore)]
        }
        return points
    }

    var outcomeText : String {
        switch deal.outcome {
        case .made: return L("Deal made")
        case .down: return L("Deal lost")
        case .tie: return L("Tie")
        }
    }

    func teamChips(_ selection: Binding<Int>) -> some View {
        ChoiceChips(items: [-1, 0, 1], selection: selection, minimumWidth: 100) { $0 < 0 ? "—" : game.teamName($0) }
    }

    var body: some View {
        RoundEntryLayout(title: "Belote") {
            RoundSection(title: L("Taking team")) {
                ChoiceChips(items: [0, 1], selection: $takerTeam, minimumWidth: 150) { game.teamName($0) }
            }

            RoundSection(title: L("Points of %@", game.teamName(takerTeam))) {
                PointsKeypadEntry(text: capot >= 0 ? "" : takerPoints.map { "\($0)" } ?? "",
                                  caption: capot >= 0 ? nil : takerPoints.map { L("defense %ld", Belote.cardPoints - $0) },
                                  maximum: Belote.cardPoints) { points in
                    takerPoints = points
                    capot = -1
                }
            }

            RoundSection(title: L("Belote · Rebelote +20")) {
                teamChips($belote)
            }

            RoundSection(title: L("Capot")) {
                teamChips($capot)
            }
        } preview: {
            RoundPreview(points: isEntered ? points : [:], caption: isEntered ? outcomeText : nil)
        } confirm: {
            ConfirmBar(isEnabled: isEntered) {
                onConfirm(points)
            }
        }
        .onAppear {
            if let playerScore = game.playerScores.first(where: { $0.player.id == playerID }) {
                takerTeam = game.team(of: playerScore)
            }
        }
    }
}
