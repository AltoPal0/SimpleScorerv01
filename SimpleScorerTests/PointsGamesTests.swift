//
//  PointsGamesTests.swift
//  SimpleScorerTests
//
//  The games whose points are added up, and Mölkky.
//

import XCTest
@testable import SimpleScorer

final class PointsGamesTests: GameTestCase {

    // MARK: Mölkky
    func testMolkky() {
        let game = makeGame("Mölkky", players: 2)
        for points in [12, 12, 12, 12] { score(game, 0, points) }
        XCTAssertEqual(totals(game), [48, 0])
        // Over 50 : back to 25
        score(game, 0, 3)
        XCTAssertEqual(totals(game), [25, 0])
        score(game, 0, 12); score(game, 0, 12)
        XCTAssertNil(game.winner())
        score(game, 0, 1)
        XCTAssertEqual(totals(game), [50, 0])
        XCTAssertEqual(winnerIndex(game), 0)
    }

    func testMolkkyMisses() {
        let game = makeGame("Mölkky", players: 2)
        for points in [0, 0, 5, 0, 0] { score(game, 0, points) }
        XCTAssertFalse(game.isEliminated(game.playerScores[0]))
        score(game, 0, 0)
        XCTAssertTrue(game.isEliminated(game.playerScores[0]))
        game.keepEliminatedPlaying()
        XCTAssertFalse(game.isEliminated(game.playerScores[0]))
    }

    // MARK: Uno
    func testUno() {
        let game = makeGame("Uno", players: 3)
        round(game, [200, 0, 50])
        round(game, [299, 100, 0])
        XCTAssertEqual(totals(game), [499, 100, 50])
        XCTAssertNil(game.winner())
        round(game, [1, 0, 0])
        XCTAssertEqual(winnerIndex(game), 0)
        game.options.unoLowestWins = true
        XCTAssertEqual(winnerIndex(game), 2)
    }

    func testUnoInRounds() {
        let game = makeGame("Uno", players: 2)
        game.options.unoRounds = 2
        round(game, [600, 10])
        XCTAssertNil(game.winner())
        score(game, 0, 5)
        XCTAssertNil(game.winner(), "The second player is still to score")
        score(game, 1, 20)
        XCTAssertEqual(totals(game), [605, 30])
        XCTAssertEqual(winnerIndex(game), 0)
        game.options.unoLowestWins = true
        XCTAssertEqual(winnerIndex(game), 1)
    }

    // MARK: Pétanque
    func testPetanque() {
        let game = makeGame("Pétanque", players: 2)
        score(game, 0, 6); score(game, 1, 0)
        score(game, 0, 6); score(game, 1, 0)
        XCTAssertEqual(totals(game), [12, 0])
        XCTAssertNil(game.winner())
        score(game, 0, 1)
        XCTAssertEqual(winnerIndex(game), 0)
        game.options.target = 15
        XCTAssertNil(game.winner())
    }

    // MARK: Scrabble
    func testScrabble() {
        let game = makeGame("Scrabble", players: 2)
        score(game, 0, 24); score(game, 1, 74)
        score(game, 0, 31); score(game, 1, -5)
        XCTAssertEqual(totals(game), [55, 69])
        XCTAssertNil(game.winner())
    }

    // MARK: Gang of 4 and Cabo
    func testLowestScoreWinsAtOneHundred() {
        for name in ["Gang of 4", "Cabo"] {
            let game = makeGame(name, players: 3)
            round(game, [60, 10, 0])
            round(game, [39, 0, 20])
            XCTAssertNil(game.winner(), name)
            round(game, [1, 0, 0])
            XCTAssertEqual(totals(game), [100, 10, 20], name)
            XCTAssertEqual(winnerIndex(game), 1, name)
        }
    }

    // MARK: A game typed by the players
    func testGameOutsideTheLibrary() {
        let game = makeGame("Uno", players: 2)
        game.rules = GameLibrary.rules(named: "Skyjo")
        XCTAssertEqual(game.activeKind, .universal)
        score(game, 0, 12); score(game, 1, -2)
        score(game, 0, 1000)
        XCTAssertEqual(totals(game), [1012, -2])
        XCTAssertNil(game.winner())
    }
}
