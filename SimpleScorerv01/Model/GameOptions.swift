//
//  GameOptions.swift
//  SimpleScorerv01
//
//  Created by Stephane Giloppe on 10/28/26.
//  Copyright © 2026 Stephane Giloppe. All rights reserved.
//

import Foundation

// House rules of a game, remembered on the device for the next games
struct GameOptions: Codable, Equatable {

    // Score ending the game, nil to keep the one of the rules
    var target: Int?
    // Mölkky : 3 misses in a row and the player is out
    var molkkyMissesOut = true
    // Uno : the lowest score wins, the highest one with the official rules
    var unoLowestWins = false
    // Uno : number of rounds ending the game instead of the target, nil to play to the target
    var unoRounds: Int?
    // Coinche
    var coincheScoring = CoincheDeal.Scoring.announced
    var coincheDefenseScores = false
    var coincheBelote = false
    // Tarot : the defense can score the petit au bout, often luck so off by default
    var tarotPetitDefense = false
    // Darts 501 and 301 : the last dart is a double, so 1 left is a bust as well
    var dartsDoubleOut = true
    // Cricket cut-throat : the points go to the opponents still open and the lowest score wins
    var cricketCutThroat = false
    
    init() {}
    
    // Options saved by an older version lack the newer keys : they keep their default
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        target = try container.decodeIfPresent(Int.self, forKey: .target)
        molkkyMissesOut = try container.decodeIfPresent(Bool.self, forKey: .molkkyMissesOut) ?? true
        unoLowestWins = try container.decodeIfPresent(Bool.self, forKey: .unoLowestWins) ?? false
        unoRounds = try container.decodeIfPresent(Int.self, forKey: .unoRounds)
        coincheScoring = try container.decodeIfPresent(CoincheDeal.Scoring.self, forKey: .coincheScoring) ?? .announced
        coincheDefenseScores = try container.decodeIfPresent(Bool.self, forKey: .coincheDefenseScores) ?? false
        coincheBelote = try container.decodeIfPresent(Bool.self, forKey: .coincheBelote) ?? false
        tarotPetitDefense = try container.decodeIfPresent(Bool.self, forKey: .tarotPetitDefense) ?? false
        dartsDoubleOut = try container.decodeIfPresent(Bool.self, forKey: .dartsDoubleOut) ?? true
        cricketCutThroat = try container.decodeIfPresent(Bool.self, forKey: .cricketCutThroat) ?? false
    }

    // Targets the players can pick, empty when the game has no target to change
    static func targets(for kind: GameKind) -> [Int] {
        switch kind {
        case .coinche: return [1000, 1500, 2000]
        case .belote: return [501, 1000]
        case .uno: return [250, 500]
        case .petanque: return [11, 13, 15]
        default: return []
        }
    }

    // The players can also type their own target
    static func allowsCustomTarget(_ kind: GameKind) -> Bool {
        kind.hasTeams || kind == .uno
    }

    // Uno played in a number of rounds : the one offered first
    static let defaultUnoRounds = 10

    static func hasOptions(_ kind: GameKind) -> Bool {
        kind == .molkky || kind == .uno || kind == .coinche || kind == .tarot || kind == .darts || !targets(for: kind).isEmpty
    }

    static func key(for rules: GameRules) -> String {
        "gameOptions." + rules.id
    }

    static func load(for rules: GameRules) -> GameOptions {
        guard let data = UserDefaults.standard.data(forKey: key(for: rules)),
              let options = try? JSONDecoder().decode(GameOptions.self, from: data)
        else {
            return GameOptions()
        }
        return options
    }

    func save(for rules: GameRules) {
        if let data = try? JSONEncoder().encode(self) {
            UserDefaults.standard.set(data, forKey: GameOptions.key(for: rules))
        }
    }
}
