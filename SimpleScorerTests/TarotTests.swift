//
//  TarotTests.swift
//  SimpleScorerTests
//
//  French federation scoring : (25 + difference) × contract.
//

import XCTest
@testable import SimpleScorer

final class TarotTests: GameTestCase {

    func testPointsNeeded() {
        for (bouts, needed) in [(0, 56), (1, 51), (2, 41), (3, 36)] {
            XCTAssertTrue(TarotDeal(bouts: bouts, points: needed).isMade)
            XCTAssertFalse(TarotDeal(bouts: bouts, points: needed - 1).isMade)
        }
    }

    func testContracts() {
        // 1 oudler, 56 points : 25 + 5 = 30 from each defender
        XCTAssertEqual(TarotDeal(contract: .petite, bouts: 1, points: 56).scores(playerCount: 4), [90, -30, -30, -30])
        XCTAssertEqual(TarotDeal(contract: .garde, bouts: 1, points: 56).scores(playerCount: 4), [180, -60, -60, -60])
        XCTAssertEqual(TarotDeal(contract: .gardeSans, bouts: 1, points: 56).scores(playerCount: 4), [360, -120, -120, -120])
        XCTAssertEqual(TarotDeal(contract: .gardeContre, bouts: 1, points: 56).scores(playerCount: 4), [540, -180, -180, -180])
    }

    func testContractDown() {
        // 3 oudlers, 30 points : 6 short
        XCTAssertEqual(TarotDeal(taker: 2, contract: .petite, bouts: 3, points: 30).scores(playerCount: 4), [31, 31, -93, 31])
    }

    func testThreePlayers() {
        XCTAssertEqual(TarotDeal(contract: .garde, bouts: 1, points: 56).scores(playerCount: 3), [120, -60, -60])
    }

    func testFivePlayers() {
        XCTAssertEqual(TarotDeal(taker: 0, partner: 3, contract: .garde, bouts: 1, points: 56).scores(playerCount: 5), [120, -60, -60, 60, -60])
        // Alone against four
        XCTAssertEqual(TarotDeal(taker: 0, partner: 0, contract: .garde, bouts: 1, points: 56).scores(playerCount: 5), [240, -60, -60, -60, -60])
    }

    func testPetitAuBoutAndPoignee() {
        // (25 + 8) × 2 = 66, petit 10 × 2, poignée 20 : 106 from each
        XCTAssertEqual(TarotDeal(contract: .garde, bouts: 2, points: 49, petitAuBout: .attack, poignee: 20).scores(playerCount: 4), [318, -106, -106, -106])
        XCTAssertEqual(TarotDeal(contract: .garde, bouts: 2, points: 49, petitAuBout: .defense).scores(playerCount: 4), [138, -46, -46, -46])
        // Down by 1 : the poignée goes to the defense. 26 × 2 + 20 = 72
        XCTAssertEqual(TarotDeal(contract: .garde, bouts: 2, points: 40, poignee: 20).scores(playerCount: 4), [-216, 72, 72, 72])
    }

    func testMisere() {
        XCTAssertEqual(TarotDeal(contract: .petite, bouts: 1, points: 56, miseres: [1]).scores(playerCount: 4), [80, 0, -40, -40])
    }

    // What some win, the others lose
    func testEveryDealAddsUpToZero() {
        for players in 3...5 {
            for contract in TarotDeal.Contract.allCases {
                for bouts in 0...3 {
                    for points in 0...91 {
                        let deal = TarotDeal(taker: 1, partner: players == 5 ? 4 : nil, contract: contract, bouts: bouts, points: points,
                                             petitAuBout: .attack, poignee: 30, miseres: [0])
                        XCTAssertEqual(deal.scores(playerCount: players).reduce(0, +), 0)
                    }
                }
            }
        }
    }

    func testGame() {
        let game = makeGame("Tarot", players: 4)
        round(game, [180, -60, -60, -60])
        round(game, [31, 31, -93, 31])
        XCTAssertEqual(totals(game), [211, -29, -153, -29])
        // The players decide when to stop
        XCTAssertNil(game.winner())
    }
}
