//
//  DartsTests.swift
//  SimpleScorerTests
//

import XCTest
@testable import SimpleScorer

final class DartsTests: GameTestCase {

    // MARK: 501 and 301
    func testCountsDown() {
        let game = makeGame("Darts 501", players: 2)
        score(game, 0, 180); score(game, 1, 60)
        score(game, 0, 141); score(game, 1, 100)
        XCTAssertEqual(game.playerScores.map { game.displayedTotal(for: $0) }, [180, 341])
        XCTAssertNil(game.winner())
        score(game, 0, 180)
        XCTAssertEqual(game.displayedTotal(for: game.playerScores[0]), 0)
        XCTAssertEqual(winnerIndex(game), 0)
    }

    func testBust() {
        let game = makeGame("Darts 301", players: 1)
        score(game, 0, 180)
        // 121 left : too much, then 1 left with a double out
        score(game, 0, 130)
        XCTAssertEqual(game.displayedTotal(for: game.playerScores[0]), 121)
        score(game, 0, 120)
        XCTAssertEqual(game.displayedTotal(for: game.playerScores[0]), 121)
        game.options.dartsDoubleOut = false
        XCTAssertEqual(game.displayedTotal(for: game.playerScores[0]), 1)
    }

    // MARK: Cricket
    // As the board does : the points come from the marks already there
    func throwDarts(_ game: Game, _ player: Int, _ hits: [Int]) {
        let marks = game.playerScores.map { game.cricketMarks(for: $0) }
        let scored = Darts.cricketPoints(hits: hits, player: player, marks: marks, cutThroat: game.options.cricketCutThroat)
        let points = Dictionary(uniqueKeysWithValues: scored.map { (game.playerScores[$0.key].player.id, $0.value) })
        game.addRound(points: points, marks: [game.playerScores[player].player.id: hits])
    }

    func testCricket() {
        let game = makeGame("Cricket", players: 2)
        XCTAssertEqual(game.cricketNextThrower, game.playerScores[0].player.id)
        // 5 marks on the 20 : 3 to close it, 2 score
        throwDarts(game, 0, [5, 0, 0, 0, 0, 0, 0])
        XCTAssertEqual(totals(game), [40, 0])
        XCTAssertEqual(game.cricketNextThrower, game.playerScores[1].player.id)
        // Closed by both : nothing more to score on it
        throwDarts(game, 1, [4, 0, 0, 0, 0, 0, 0])
        XCTAssertEqual(totals(game), [40, 0])
        throwDarts(game, 0, [3, 0, 0, 0, 0, 0, 4])
        XCTAssertEqual(totals(game), [65, 0])
        XCTAssertNil(game.winner())
        throwDarts(game, 0, [0, 3, 3, 3, 0, 0, 0])
        throwDarts(game, 0, [0, 0, 0, 0, 3, 3, 0])
        XCTAssertEqual(winnerIndex(game), 0)
    }

    func testCricketCutThroat() {
        let game = makeGame("Cricket", players: 3)
        game.options.cricketCutThroat = true
        throwDarts(game, 1, [3, 0, 0, 0, 0, 0, 0])
        throwDarts(game, 0, [5, 0, 0, 0, 0, 0, 0])
        // Only the player still open gets the points
        XCTAssertEqual(totals(game), [0, 0, 40])
        XCTAssertTrue(game.lowestScoreWins)
    }

    // MARK: Around the clock
    func testAroundTheClock() {
        let game = makeGame("Around the Clock", players: 2)
        for _ in 1...20 { score(game, 0, 1) }
        XCTAssertEqual(totals(game), [20, 0])
        XCTAssertNil(game.winner())
        score(game, 0, 1)
        XCTAssertEqual(winnerIndex(game), 0)
    }

    // MARK: Shanghai
    func testShanghaiPoints() {
        XCTAssertEqual(Darts.shanghaiPoints(number: 5, hits: [1, 0, 2]), 35)
        XCTAssertEqual(Darts.shanghaiPoints(number: 7, hits: [1, 1, 1]), 42)
    }

    func testShanghaiWinsAtOnce() {
        let game = makeGame("Shanghai", players: 2)
        score(game, 0, 9, marks: [0, 0, 3])
        XCTAssertNil(game.winner())
        score(game, 1, 6, marks: [1, 1, 1])
        XCTAssertEqual(winnerIndex(game), 1)
    }

    func testShanghaiAfterSevenRounds() {
        let game = makeGame("Shanghai", players: 2)
        for number in 1...7 {
            XCTAssertEqual(game.shanghaiNumber, number)
            XCTAssertNil(game.winner())
            score(game, 0, number, marks: [1, 0, 0])
            score(game, 1, number * 2, marks: [0, 1, 0])
        }
        XCTAssertEqual(totals(game), [28, 56])
        XCTAssertNil(game.shanghaiNumber)
        XCTAssertEqual(winnerIndex(game), 1)
    }
}
