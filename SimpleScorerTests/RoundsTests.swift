//
//  RoundsTests.swift
//  SimpleScorerTests
//
//  Rounds, corrections and cards, for every game.
//

import XCTest
@testable import SimpleScorer

final class RoundsTests: GameTestCase {

    // A game added to the library needs its own tests : add them, then its id here
    func testEveryGameOfTheLibraryIsTested() {
        XCTAssertEqual(Set(GameLibrary.games.map { $0.id }), [
            "coinche", "belote", "tarot", "molkky", "uno", "petanque", "scrabble", "gangoffour", "cabo",
            "darts", "darts.501", "darts.301", "darts.cricket", "darts.clock", "darts.shanghai"])
    }

    func testTeamsNeedTwoOrFourPlayers() {
        for name in ["Coinche", "Belote"] {
            let rules = GameLibrary.rules(named: name)
            XCTAssertEqual((1...6).filter { rules.supports(playerCount: $0) }, [2, 4], name)
        }
    }

    // SwiftUI redraws a card only when its player isn't equal anymore :
    // equal ids alone left the Coinche teams on the score of their first deal
    func testNewPointsChangeThePlayer() {
        let game = makeGame("Coinche", players: 4)
        deal(game, [100, 0])
        let before = game.playerScores
        XCTAssertEqual(before, game.playerScores)
        deal(game, [0, 90])
        for (old, new) in zip(before, game.playerScores) {
            XCTAssertNotEqual(old, new)
        }
        let scored = game.playerScores[0]
        game.modifyPointsFor(player: scored.player, round: 0, points: 110)
        XCTAssertNotEqual(scored, game.playerScores[0])
    }

    // A deal deleted goes for everyone : the next ones still face each other
    func testDeletedDeal() {
        for name in ["Coinche", "Belote", "Tarot"] {
            let game = makeGame(name, players: 4)
            round(game, [1, 1, 2, 2])
            round(game, [3, 3, 4, 4])
            round(game, [5, 5, 6, 6])
            game.deletePointsFor(player: game.playerScores[2].player, round: 1)
            XCTAssertEqual(columns(game), [[1, 5], [1, 5], [2, 6], [2, 6]], name)
            XCTAssertEqual(game.playerScores[0].pointsList.map { $0.round }, [0, 1], name)
            XCTAssertEqual(game.maxNbrOfRounds, 2, name)
            round(game, [7, 7, 8, 8])
            XCTAssertEqual(totals(game), [13, 13, 16, 16], name)
        }
    }

    func testCorrectedDeal() {
        let game = makeGame("Belote", players: 4)
        deal(game, [100, 62])
        deal(game, [62, 100])
        // Both partners, not the other team
        game.modifyPointsFor(player: game.playerScores[1].player, round: 0, points: 90)
        XCTAssertEqual(columns(game), [[90, 62], [90, 62], [62, 100], [62, 100]])
    }

    func testCorrectionsOfASinglePlayer() {
        let game = makeGame("Uno", players: 2)
        round(game, [10, 20])
        round(game, [30, 40])
        game.modifyPointsFor(player: game.playerScores[0].player, round: 1, points: 5)
        XCTAssertEqual(totals(game), [15, 60])
        game.deletePointsFor(player: game.playerScores[0].player, round: 1)
        XCTAssertEqual(totals(game), [10, 60])
    }

    func testRoundNotComplete() {
        let game = makeGame("Uno", players: 3)
        score(game, 0, 10)
        XCTAssertEqual(game.entryWarning(for: game.playerScores[0]), .roundIncomplete)
        XCTAssertNil(game.entryWarning(for: game.playerScores[1]))
        game.completeRound(of: game.playerScores[0])
        score(game, 0, 5)
        XCTAssertEqual(columns(game), [[10, 5], [0], [0]])
    }

    func testNewGameKeepsThePlayers() {
        let game = makeGame("Belote", players: 4)
        deal(game, [100, 62])
        game.resetScores(keepingGame: true)
        XCTAssertEqual(totals(game), [0, 0, 0, 0])
        XCTAssertEqual(game.maxNbrOfRounds, 0)
        XCTAssertEqual(game.activeKind, .belote)
    }

    func testSavedGame() {
        let game = makeGame("Coinche", players: 4)
        deal(game, [100, 0])
        deal(game, [0, 160])
        let restored = makeGame("Coinche", players: 4)
        restored.setPlayers(game.savedPlayers)
        XCTAssertEqual(columns(restored), columns(game))
        XCTAssertEqual(restored.maxNbrOfRounds, 2)
    }
}
