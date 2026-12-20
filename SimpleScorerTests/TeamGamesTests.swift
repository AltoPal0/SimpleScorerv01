//
//  TeamGamesTests.swift
//  SimpleScorerTests
//
//  Coinche and Belote. The expected scores come from the rules, not from the code.
//

import XCTest
@testable import SimpleScorer

final class CoincheTests: GameTestCase {

    func testContractAnnounced() {
        XCTAssertEqual(CoincheDeal(contract: 100, takerPoints: 110).teamScores(), [100, 0])
        XCTAssertEqual(CoincheDeal(contract: 100, takerPoints: 100).teamScores(), [100, 0])
        XCTAssertEqual(CoincheDeal(contract: 100, takerPoints: 99).teamScores(), [0, 160])
        XCTAssertEqual(CoincheDeal(takerTeam: 1, contract: 90, takerPoints: 95).teamScores(), [0, 90])
        XCTAssertEqual(CoincheDeal(takerTeam: 1, contract: 90, takerPoints: 50).teamScores(), [160, 0])
    }

    func testCoincheAndSurcoinche() {
        XCTAssertEqual(CoincheDeal(contract: 100, multiplier: 2, takerPoints: 110).teamScores(), [200, 0])
        XCTAssertEqual(CoincheDeal(contract: 100, multiplier: 4, takerPoints: 110).teamScores(), [400, 0])
        XCTAssertEqual(CoincheDeal(contract: 100, multiplier: 2, takerPoints: 80).teamScores(), [0, 320])
        XCTAssertEqual(CoincheDeal(contract: 100, multiplier: 4, takerPoints: 80).teamScores(), [0, 640])
    }

    func testCapot() {
        XCTAssertEqual(CoincheDeal(contract: 250, takerPoints: 162, takerIsCapot: true).teamScores(), [250, 0])
        // All the points but not all the tricks : the capot is down
        XCTAssertEqual(CoincheDeal(contract: 250, takerPoints: 162).teamScores(), [0, 250])
        // Capot made without being announced : the contract only
        XCTAssertEqual(CoincheDeal(contract: 120, takerPoints: 162, takerIsCapot: true).teamScores(), [120, 0])
    }

    func testDefenseCardPoints() {
        XCTAssertEqual(CoincheDeal(contract: 100, takerPoints: 110, defenseScores: true).teamScores(), [100, 50])
        XCTAssertEqual(CoincheDeal(contract: 80, takerPoints: 82, defenseScores: true).teamScores(), [80, 80])
    }

    func testBelote() {
        XCTAssertEqual(CoincheDeal(contract: 100, takerPoints: 110, beloteTeam: 0, countsBelote: true).teamScores(), [120, 0])
        XCTAssertEqual(CoincheDeal(contract: 100, takerPoints: 110, beloteTeam: 1, countsBelote: true).teamScores(), [100, 20])
        // The belote helps to make the contract
        XCTAssertEqual(CoincheDeal(contract: 100, takerPoints: 80, beloteTeam: 0, countsBelote: true).teamScores(), [120, 0])
        // Not counted by the players
        XCTAssertEqual(CoincheDeal(contract: 100, takerPoints: 80, beloteTeam: 0).teamScores(), [0, 160])
    }

    func testContractPlusPointsMade() {
        XCTAssertEqual(CoincheDeal(contract: 100, takerPoints: 112, scoring: .pointsMade).teamScores(), [210, 0])
        XCTAssertEqual(CoincheDeal(contract: 100, takerPoints: 112, scoring: .pointsMade, defenseScores: true).teamScores(), [210, 50])
        XCTAssertEqual(CoincheDeal(contract: 100, takerPoints: 80, scoring: .pointsMade).teamScores(), [0, 260])
        XCTAssertEqual(CoincheDeal(contract: 100, multiplier: 2, takerPoints: 112, scoring: .pointsMade).teamScores(), [360, 0])
    }

    func testGameWithFourPlayers() {
        let game = makeGame("Coinche", players: 4)
        deal(game, [100, 0])
        deal(game, [0, 90])
        deal(game, [0, 160])
        deal(game, [80, 0])
        XCTAssertEqual(totals(game), [180, 180, 250, 250])
        XCTAssertEqual(game.maxNbrOfRounds, 4)
        XCTAssertNil(game.winner())
        XCTAssertEqual(game.remaining(for: game.playerScores[0]), 1820)
        deal(game, [1820, 0])
        XCTAssertEqual(game.total(for: game.winner()!), 2000)
        XCTAssertEqual(game.team(of: game.winner()!), 0)
    }

    func testGameWithTwoPlayers() {
        let game = makeGame("Coinche", players: 2)
        deal(game, [100, 0])
        deal(game, [0, 90])
        XCTAssertEqual(totals(game), [100, 90])
        XCTAssertNil(game.partnerTeams)
    }

    func testCustomTarget() {
        let game = makeGame("Coinche", players: 4)
        game.options.target = 300
        deal(game, [0, 250])
        XCTAssertNil(game.winner())
        deal(game, [0, 80])
        XCTAssertEqual(game.team(of: game.winner()!), 1)
    }
}

final class BeloteTests: GameTestCase {

    func testEachTeamScoresItsPoints() {
        XCTAssertEqual(BeloteDeal(takerPoints: 100).teamScores(), [100, 62])
        XCTAssertEqual(BeloteDeal(takerPoints: 82).teamScores(), [82, 80])
        XCTAssertEqual(BeloteDeal(takerTeam: 1, takerPoints: 100).teamScores(), [62, 100])
    }

    func testDealLost() {
        XCTAssertEqual(BeloteDeal(takerPoints: 80).teamScores(), [0, 162])
        XCTAssertEqual(BeloteDeal(takerTeam: 1, takerPoints: 0).teamScores(), [162, 0])
    }

    func testBeloteRebelote() {
        // 72 + 20 against 90
        XCTAssertEqual(BeloteDeal(takerPoints: 72, beloteTeam: 0).teamScores(), [92, 90])
        // 90 against 72 + 20
        XCTAssertEqual(BeloteDeal(takerPoints: 90, beloteTeam: 1).teamScores(), [0, 182])
        // Kept by its holder when the deal is lost
        XCTAssertEqual(BeloteDeal(takerPoints: 60, beloteTeam: 0).teamScores(), [20, 162])
    }

    func testCapot() {
        XCTAssertEqual(BeloteDeal(capotTeam: 0).teamScores(), [252, 0])
        XCTAssertEqual(BeloteDeal(capotTeam: 1).teamScores(), [0, 252])
        XCTAssertEqual(BeloteDeal(capotTeam: 0, beloteTeam: 0).teamScores(), [272, 0])
        XCTAssertEqual(BeloteDeal(capotTeam: 0, beloteTeam: 1).teamScores(), [252, 20])
    }

    func testTie() {
        XCTAssertEqual(BeloteDeal(takerPoints: 81).teamScores(), [0, 81])
        XCTAssertEqual(BeloteDeal(takerPoints: 71, beloteTeam: 0).teamScores(), [0, 91])
        XCTAssertEqual(BeloteDeal(takerPoints: 91, beloteTeam: 1).teamScores(), [0, 91])
    }

    func testPointsOfATieGoToTheNextWinner() {
        let game = makeGame("Belote", players: 4)
        deal(game, BeloteDeal(takerPoints: 81).teamScores())
        XCTAssertEqual(game.belotePending, 81)
        // A second tie in a row adds up
        deal(game, BeloteDeal(takerTeam: 1, takerPoints: 71, beloteTeam: 1, pending: game.belotePending).teamScores())
        XCTAssertEqual(game.belotePending, 172)
        deal(game, BeloteDeal(takerPoints: 100, pending: game.belotePending).teamScores())
        XCTAssertEqual(game.belotePending, 0)
        XCTAssertEqual(totals(game), [363, 363, 143, 143])
    }

    func testPointsOfATieSurviveASavedGame() {
        let game = makeGame("Belote", players: 4)
        deal(game, BeloteDeal(takerPoints: 81).teamScores())
        let restored = makeGame("Belote", players: 4)
        restored.setPlayers(game.savedPlayers)
        XCTAssertEqual(restored.belotePending, 81)
    }

    // Whatever the deals, no point is lost nor counted twice
    func testEveryDealAddsUp() {
        for taker in 0...1 {
            for points in 0...162 {
                for belote in [nil, 0, 1] as [Int?] {
                    for pending in [0, 81, 91, 162] {
                        let deal = BeloteDeal(takerTeam: taker, takerPoints: points, beloteTeam: belote, pending: pending)
                        let scores = deal.teamScores()
                        let waiting = Belote.tiedPoints(of: scores)
                        XCTAssertEqual(waiting != nil, deal.outcome == .tie, "\(deal)")
                        let dealt = 162 + (belote == nil ? 0 : 20)
                        XCTAssertEqual(scores[0] + scores[1] + (waiting ?? 0), dealt + (deal.outcome == .tie ? 0 : pending), "\(deal)")
                    }
                }
            }
        }
    }

    func testWinner() {
        let game = makeGame("Belote", players: 4)
        for _ in 1...3 { deal(game, [252, 0]) }
        XCTAssertNil(game.winner())
        deal(game, [252, 0])
        XCTAssertEqual(game.team(of: game.winner()!), 0)
        game.options.target = 1500
        XCTAssertNil(game.winner())
    }

    func testFoundByItsName() {
        XCTAssertEqual(GameLibrary.rules(named: "belote").id, "belote")
        XCTAssertEqual(GameLibrary.rules(named: "Belote coinchée").id, "coinche")
    }
}
