//
//  GameTestCase.swift
//  SimpleScorerTests
//
//  Plays games on the real Game, as the cards and the round screens do.
//

import XCTest
@testable import SimpleScorer

class GameTestCase: XCTestCase {

    // A game of the library, with its default options : nothing of it is saved on the device
    func makeGame(_ name: String, players: Int, file: StaticString = #filePath, line: UInt = #line) -> Game {
        let game = Game()
        game.isMirror = true
        for number in 1...players {
            game.addPlayer(player: Player(name: "Player \(number)", initials: "\(number)", gradientIndex: number))
        }
        game.rules = GameLibrary.rules(named: name)
        XCTAssertTrue(game.rules!.isInLibrary, "\(name) isn't in the library", file: file, line: line)
        XCTAssertFalse(game.hasWrongPlayerCount, "\(name) can't be played with \(players) players", file: file, line: line)
        return game
    }

    // Points typed on the card of a player
    func score(_ game: Game, _ player: Int, _ points: Int, marks: [Int]? = nil) {
        game.addPointsFor(player: game.playerScores[player].player, points: points, marks: marks)
    }

    // A whole round at once, one value per player
    func round(_ game: Game, _ points: [Int]) {
        game.addRound(points: Dictionary(uniqueKeysWithValues: zip(game.playerScores.map { $0.player.id }, points)))
    }

    // A deal of Coinche or Belote : every partner gets the points of the team
    func deal(_ game: Game, _ teamScores: [Int]) {
        round(game, game.playerScores.map { teamScores[game.team(of: $0)] })
    }

    func totals(_ game: Game) -> [Int] {
        game.playerScores.map { game.total(for: $0) }
    }

    // Lines of the scores table, one list per player
    func columns(_ game: Game) -> [[Int]] {
        game.playerScores.map { $0.pointsList.map { $0.score } }
    }

    func winnerIndex(_ game: Game) -> Int? {
        game.winner().flatMap { game.indexOf(player: $0.player) }
    }
}
