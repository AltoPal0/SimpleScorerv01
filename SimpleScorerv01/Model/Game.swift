//
//  Game.swift
//  SimpleScorerv01
//
//  Created by Stephane Giloppe on 3/19/20.
//  Copyright © 2020 Stephane Giloppe. All rights reserved.
//

import SwiftUI
import Foundation

struct SavedPlayer: Codable {
    var name: String
    var counter : Int
}


class Game : ObservableObject {
    
    @Published var playerScores = [PlayerScore] ()
    @Published var maxNbrOfRounds = 0

    // nil until the players chose which game they play
    @Published var rules : GameRules?
    @Published var options = GameOptions() {
        didSet {
            if let rules = rules, !isMirror {
                options.save(for: rules)
            }
        }
    }

    // The game streamed by another device and watched here : nothing of it is saved on this device
    var isMirror = false

    // History entry of the game being played, created with its first points
    private var recordID : UUID?
    private var recordDate = Date()

    // MARK: - Game choice
    func choose(rules : GameRules) {
        self.rules = rules
        self.options = GameOptions.load(for: rules)
        RecentGames.record(name: rules.name)
        self.saveSnapshot()
    }

    func needsGameChoice() -> Bool {
        return rules == nil && playerScores.count > 0 && nbrPlayersUnanmed() == 0
    }

    // Game specific entry only when the game is played with a supported number of players
    var activeKind : GameKind {
        guard let rules = rules, rules.supports(playerCount: playerScores.count) else { return .universal }
        return rules.kind
    }

    // A game of the library played with a number of players it doesn't allow
    var hasWrongPlayerCount : Bool {
        guard let rules = rules, rules.isInLibrary, !playerScores.isEmpty else { return false }
        return !rules.supports(playerCount: playerScores.count)
    }

    var entersRounds : Bool {
        return rules?.entersRounds == true && activeKind != .universal
    }

    // MARK: - Game rules
    func total(for playerScore : PlayerScore) -> Int {
        let points = playerScore.pointsList.map { $0.score }
        if countsDown, let start = rules?.target {
            return Darts.countdownTotal(of: points, start: start, doubleOut: options.dartsDoubleOut)
        }
        return rules?.total(of: points) ?? points.reduce(0, +)
    }

    // Darts 501 and 301 : the players see what is left to score, down to 0
    var countsDown : Bool {
        activeKind == .darts && rules?.darts?.countsDown == true
    }

    // Around the clock : the players move from a number to the next, the card shows where they are
    var entersPosition : Bool {
        activeKind == .darts && rules?.darts == .aroundTheClock
    }

    // The big number of the cards and columns
    func displayedTotal(for playerScore : PlayerScore) -> Int {
        if countsDown, let remaining = remaining(for: playerScore) {
            return remaining
        }
        return total(for: playerScore)
    }

    // Shanghai : the number aimed at by the players still to play this round, nil once the 7 rounds are over
    var shanghaiNumber : Int? {
        guard isShanghai else { return nil }
        let round = (playerScores.map { $0.pointsList.count }.min() ?? 0) + 1
        return round <= Darts.shanghaiRounds ? round : nil
    }

    var target : Int? {
        guard activeKind != .universal, roundsToPlay == nil else { return nil }
        return options.target ?? rules?.target
    }
    
    // Uno played in a number of rounds instead of a target, nil otherwise
    var roundsToPlay : Int? {
        activeKind == .uno ? options.unoRounds : nil
    }
    
    // Every player played the rounds of the game : a winner, and the points can still be counted
    var roundsPlayed : Bool {
        guard let rounds = roundsToPlay, !playerScores.isEmpty else { return false }
        return playerScores.allSatisfy { $0.pointsList.count >= rounds }
    }

    var lowestScoreWins : Bool {
        return rules?.lowestScoreWins == true || (activeKind == .uno && options.unoLowestWins) || (isCricket && options.cricketCutThroat)
    }

    // MARK: - Darts
    var isCricket : Bool {
        activeKind == .darts && rules?.darts == .cricket
    }

    var isShanghai : Bool {
        activeKind == .darts && rules?.darts == .shanghai
    }

    // Cricket : the marks of the player on 20 … 15 and the bull
    func cricketMarks(for playerScore : PlayerScore) -> [Int] {
        Darts.cricketMarks(of: playerScore.pointsList.compactMap { $0.marks })
    }

    // Cricket : each turn is a line of the scores, with the marks of the player who threw. The next one follows him
    var cricketNextThrower : UUID? {
        guard !playerScores.isEmpty else { return nil }
        let round = currentMaxNumberOfRounds() - 1
        guard let last = playerScores.firstIndex(where: { $0.pointsList.indices.contains(round) && $0.pointsList[round].marks != nil }) else {
            return playerScores.first?.player.id
        }
        return playerScores[(last + 1) % playerScores.count].player.id
    }

    func hasClosedAll(_ playerScore : PlayerScore) -> Bool {
        cricketMarks(for: playerScore).allSatisfy { $0 >= Darts.marksToClose }
    }

    // Shanghai : the number aimed at by this player on his next turn, nil once his 7 rounds are played
    func shanghaiNumber(for playerScore : PlayerScore) -> Int? {
        let round = playerScore.pointsList.count + 1
        return round <= Darts.shanghaiRounds ? round : nil
    }

    func didShanghai(_ playerScore : PlayerScore) -> Bool {
        playerScore.pointsList.contains { Darts.isShanghai($0.marks ?? []) }
    }

    // Darts without a target to reach : who won, nil while the game goes on
    func dartsWinner() -> PlayerScore? {
        if isCricket {
            // Everything closed, with the best score
            return playerScores.first { playerScore in
                hasClosedAll(playerScore) && playerScores.allSatisfy {
                    lowestScoreWins ? total(for: playerScore) <= total(for: $0) : total(for: playerScore) >= total(for: $0)
                }
            }
        }
        if isShanghai {
            if let shanghai = playerScores.first(where: { didShanghai($0) }) {
                return shanghai
            }
            guard playerScores.allSatisfy({ shanghaiNumber(for: $0) == nil }) else { return nil }
            return playerScores.max { total(for: $0) < total(for: $1) }
        }
        return nil
    }

    func isEliminated(_ playerScore : PlayerScore) -> Bool {
        return activeKind == .molkky && options.molkkyMissesOut
            && Molkky.consecutiveMisses(playerScore.pointsList.map { $0.score }) >= Molkky.missesToBeOut
    }

    // Why entering a score for this player deserves a warning, nil when it doesn't :
    // Mölkky out or turn already played, or a round where the others are still to score
    enum EntryWarning {
        case eliminated, alreadyPlayed, roundIncomplete
    }

    func entryWarning(for playerScore : PlayerScore) -> EntryWarning? {
        if isEliminated(playerScore) {
            return .eliminated
        }
        if !playersMissing(inRoundOf: playerScore).isEmpty {
            return .roundIncomplete
        }
        return playersYetToPlay(before: playerScore).isEmpty ? nil : .alreadyPlayed
    }

    func entryWarningTitle(_ warning : EntryWarning, for playerScore : PlayerScore) -> String {
        switch warning {
        case .eliminated: return L("%@ is out after 3 misses", playerScore.player.name)
        case .alreadyPlayed: return L("%@ already played this turn", playerScore.player.name)
        case .roundIncomplete: return L("Round %ld isn't complete", playerScore.pointsList.count)
        }
    }

    func entryWarningMessage(_ warning : EntryWarning, for playerScore : PlayerScore) -> String {
        switch warning {
        case .eliminated:
            return L("Let %@ keep playing? Players won't be out after 3 misses anymore.", playerScore.player.name)
        case .alreadyPlayed:
            return L("Still to play : %@.", playersYetToPlay(before: playerScore).map { $0.player.name }.joined(separator: ", "))
        case .roundIncomplete:
            let missing = playersMissing(inRoundOf: playerScore).map { $0.player.name }.joined(separator: ", ")
            return L("%@ already scored in this round. Still to enter : %@. Fill them with 0 and go on to the next round?", playerScore.player.name, missing)
        }
    }
    
    // Every player scores in each round : the players without a score in the last round of this one.
    // Not for the games entered a whole round at once, nor the free ones
    func playersMissing(inRoundOf playerScore : PlayerScore) -> [PlayerScore] {
        guard activeKind != .universal, rules?.roundsInSync == true, !entersRounds else { return [] }
        let rounds = playerScore.pointsList.count
        return playerScores.filter { $0.id != playerScore.id && $0.pointsList.count < rounds }
    }
    
    // The players still to score in the round of this one get 0
    func completeRound(of playerScore : PlayerScore) {
        let rounds = playerScore.pointsList.count
        for index in playerScores.indices {
            while playerScores[index].pointsList.count < rounds {
                playerScores[index].addPoints(scoreValue: 0)
            }
        }
        maxNbrOfRounds = currentMaxNumberOfRounds()
        recordHistory()
    }

    // Players won't be out after 3 misses anymore
    func keepEliminatedPlaying() {
        options.molkkyMissesOut = false
    }

    // Mölkky : players still in the game who played fewer turns than this one
    func playersYetToPlay(before playerScore : PlayerScore) -> [PlayerScore] {
        guard activeKind == .molkky else { return [] }
        return playerScores.filter {
            $0.id != playerScore.id && !isEliminated($0) && $0.pointsList.count < playerScore.pointsList.count
        }
    }

    // Points still needed to reach the target, nil for games without target
    func remaining(for playerScore : PlayerScore) -> Int? {
        guard let target = target else { return nil }
        return max(0, target - total(for: playerScore))
    }

    func winner() -> PlayerScore? {
        if activeKind == .darts, let winner = dartsWinner() {
            return winner
        }
        // Once the rounds are played, the best score leads at every new round
        if roundsToPlay != nil {
            guard roundsPlayed else { return nil }
            return lowestScoreWins
                ? playerScores.min { total(for: $0) < total(for: $1) }
                : playerScores.max { total(for: $0) < total(for: $1) }
        }
        guard let target = target else { return nil }

        if activeKind == .molkky {
            return playerScores.first { total(for: $0) == target }
        }
        if lowestScoreWins {
            // The game ends when someone reaches the target, the lowest score wins
            guard playerScores.contains(where: { total(for: $0) >= target }) else { return nil }
            return playerScores.min { total(for: $0) < total(for: $1) }
        }
        return playerScores
            .filter { total(for: $0) >= target }
            .max { total(for: $0) < total(for: $1) }
    }

    // Coinche and Belote : 2 players are 2 teams, 4 players make 2 teams of partners
    func team(of playerScore : PlayerScore) -> Int {
        return Coinche.team(ofPlayerAt: indexOf(player: playerScore.player) ?? 0, playerCount: playerScores.count)
    }

    // Coinche and Belote with 4 players : the two teams, as indices of their players. nil for any other game
    var partnerTeams : [[Int]]? {
        guard activeKind.hasTeams && playerScores.count == 4 else { return nil }
        return [[0, 1], [2, 3]]
    }

    // Belote : the points of the tied deals just played, for the winner of the next one
    var belotePending : Int {
        guard activeKind == .belote, let first = playerScores.first, let last = playerScores.last else { return 0 }
        // The first and the last players are never partners
        let rounds = zip(first.pointsList, last.pointsList).map { [$0.score, $1.score] }
        return Belote.pending(after: rounds)
    }

    // The player and the partner sharing the score, or the player alone
    func teamIndices(of index : Int) -> [Int] {
        partnerTeams?.first { $0.contains(index) } ?? [index]
    }

    func teamName(_ team : Int) -> String {
        return playerScores
            .filter { self.team(of: $0) == team }
            .map { $0.player.initials.isEmpty ? $0.player.name : $0.player.initials }
            .joined(separator: " & ")
    }

    // MARK: - History
    // MARK: - Interrupted game
    func saveSnapshot() {
        guard !isMirror else { return }
        GameSnapshot(
            players: savedPlayers,
            gameName: rules?.name,
            recordID: recordID,
            recordDate: recordDate
        ).save()
    }

    // The players as saved, the same for the interrupted game and the live game sent to the devices watching
    var savedPlayers : [GameSnapshot.SavedPlayer] {
        playerScores.map { playerScore in
            GameSnapshot.SavedPlayer(
                id: playerScore.player.id,
                name: playerScore.player.name,
                initials: playerScore.player.initials,
                gradientIndex: playerScore.player.gradientIndex,
                points: playerScore.pointsList.map { $0.score },
                marks: playerScore.savedMarks)
        }
    }

    // Saved players back in the game, each card keeping the id of its player
    func setPlayers(_ players : [GameSnapshot.SavedPlayer]) {
        playerScores = players.map { saved in
            var playerScore = PlayerScore(
                id: saved.id,
                player: Player(id: saved.id, name: saved.name, initials: saved.initials, gradientIndex: saved.gradientIndex),
                pointsList: [])
            playerScore.addPoints(saved.points, marks: saved.marks)
            return playerScore
        }
        maxNbrOfRounds = currentMaxNumberOfRounds()
    }

    // A game of the history played again : its scores go on in the same history entry
    func resume(players : [RecordedPlayer], gameID : String, gameName : String, recordID : UUID, date : Date) {
        playerScores = players.map { saved in
            var playerScore = PlayerScore(
                player: Player(name: saved.name, initials: saved.initials, gradientIndex: saved.gradientIndex),
                pointsList: [])
            playerScore.addPoints(saved.points, marks: saved.marks)
            return playerScore
        }
        
        let rules = gameID == GameRules.universal.id
            ? GameRules.universal
            : GameLibrary.games.first { $0.id == gameID } ?? GameLibrary.rules(named: gameName)
        self.rules = rules
        self.options = GameOptions.load(for: rules)
        self.recordID = recordID
        self.recordDate = date
        self.maxNbrOfRounds = currentMaxNumberOfRounds()
        saveSnapshot()
    }

    // The game as it was when the app was left, empty the first time
    static func restored() -> Game {
        let game = Game()
        guard let snapshot = GameSnapshot.load() else { return game }

        game.setPlayers(snapshot.players)
        if let gameName = snapshot.gameName {
            let rules = GameLibrary.rules(named: gameName)
            game.rules = rules
            game.options = GameOptions.load(for: rules)
        }
        game.recordID = snapshot.recordID
        game.recordDate = snapshot.recordDate
        return game
    }

    func recordHistory() {
        guard !isMirror else { return }
        self.saveSnapshot()

        let hasPoints = playerScores.contains { !$0.pointsList.isEmpty }

        MainActor.assumeIsolated {
            guard hasPoints else {
                // Every point was deleted : the game is no longer worth keeping
                if let recordID = recordID {
                    HistoryStore.shared.delete(id: recordID)
                    self.recordID = nil
                }
                return
            }

            if recordID == nil {
                recordID = UUID()
                recordDate = Date()
            }
            HistoryStore.shared.save(
                id: recordID!,
                gameName: rules?.displayName ?? GameRules.universal.displayName,
                gameID: rules?.id ?? GameRules.universal.id,
                date: recordDate,
                lowestScoreWins: lowestScoreWins,
                players: playerScores.map { playerScore in
                    RecordedPlayer(
                        name: playerScore.player.name,
                        initials: playerScore.player.initials,
                        gradientIndex: playerScore.player.gradientIndex,
                        points: playerScore.pointsList.map { $0.score },
                        total: total(for: playerScore),
                        marks: playerScore.savedMarks)
                })
        }
    }

    // A whole round at once : every player gets his points, 0 when absent from the dictionary
    func addRound(points : [UUID : Int], marks : [UUID : [Int]] = [:]) {
        let round = self.currentMaxNumberOfRounds()

        for index in self.playerScores.indices {
            while self.playerScores[index].pointsList.count < round {
                self.playerScores[index].addPoints(scoreValue: 0)
            }
            let id = self.playerScores[index].player.id
            self.playerScores[index].addPoints(scoreValue: points[id] ?? 0, marks: marks[id])
        }

        self.maxNbrOfRounds = self.currentMaxNumberOfRounds()
        self.recordHistory()
    }

    // MARK: - Player functins
    func addPlayer(player: Player) {
        playerScores.append(PlayerScore(player: player, pointsList: []))
    }
    
    func indexOf(player : Player) -> Int? {
        for index in self.playerScores.indices {
            if self.playerScores[index].player.id == player.id {
                return index
            }
        }
        return nil
    }
    
    func indexOf(playerID : UUID) -> Int? {
        for index in self.playerScores.indices {
            if self.playerScores[index].player.id == playerID {
                return index
            }
        }
        return nil
    }
    
    func addEmptyPlayer() {
        self.addPlayer(player: Player())
    }
    
    func addEmptyPlayer(withGradientIndex gradientIndex : Int) {
        var player = Player()
        player.gradientIndex = gradientIndex
        self.addPlayer(player: player)
    }
    
    func removeLastPlayer() {
        if playerScores.count > 0 {
            playerScores.removeLast()
        }
    }
    
    func removePlayer(player : Player) {
        self.playerScores.remove(at: self.indexOf(player: player)!)
    }
    
    func nbrPlayersUnanmed() -> Int {
        
        var nbrPlayers = 0
        
        for playerScore in self.playerScores {
            if playerScore.player.name == Player.defaultName {
                nbrPlayers += 1
            }
        }
        
        return nbrPlayers
    }
    
    func indexOfPlayerWithNoName (playerScore : PlayerScore) -> Int {
        
        var playersWithNoName : [PlayerScore] = []
        
        for playerScore in self.playerScores {
            if playerScore.player.name == Player.defaultName {
                playersWithNoName.append(playerScore)
            }
        }
        
        for (index, pScoreNoName) in playersWithNoName.enumerated() {
            if pScoreNoName.id == playerScore.id {
                return index
            }
        }
        
        return -1
    }
    
    func nbrOfPlayersNeedingNames () -> Int {
        var count = 0
        for playerScore in self.playerScores {
            if playerScore.player.name == Player.defaultName {
                count += 1
            }
        }
        return count
    }
    
    func listNames() -> [String] {
        var names = [String]()
        for playerScore in self.playerScores {
            if playerScore.player.name != Player.defaultName {
                names.append(playerScore.player.name)
            }
        }
        
        return names
    }
    
    func createPreviousPlayers() -> [SavedPlayer] {
        let defaultNames = ["P1","P2","P3","P4","P5","P6","P7","P8","P9","P10","P11","P12","P13","P14","P15","P16","P17","P18","P19","P20"]
        
        var names = [SavedPlayer]()
        for playerScore in self.playerScores {
            if playerScore.player.name != Player.defaultName && !defaultNames.contains(playerScore.player.name) {
                names.append(SavedPlayer(name: playerScore.player.name, counter: 1))
            }
        }
        
        return names
    }
    
    
    
    func updatePreviousPlayers() {

        let defaultNames = ["P1","P2","P3","P4","P5","P6","P7","P8","P9","P10","P11","P12","P13","P14","P15","P16","P17","P18","P19","P20"]
        
        guard let fetchedData = UserDefaults.standard.data(forKey: "previousPlayers")
        else {
            let savedPlayersData = try! JSONEncoder().encode(self.createPreviousPlayers())
            UserDefaults.standard.set(savedPlayersData, forKey: "previousPlayers")
            return
        }
        
        var savedPlayers = try! JSONDecoder().decode([SavedPlayer].self, from: fetchedData)
        
        print("before --- ",savedPlayers.description)

        for playerScore in self.playerScores {
            
            let name = playerScore.player.name
            
            if let idx = savedPlayers.firstIndex(where: { $0.name == name }) {
                savedPlayers[idx].counter += 1
            } else {
                // Verify it's not P1, P2 ...
                if !defaultNames.contains(name) && name != Player.defaultName {
//                    savedPlayers.append(SavedPlayer(name: name, counter: 1))
                    savedPlayers.insert(SavedPlayer(name: name, counter: 1), at: savedPlayers.lastIndex(where: { $0.counter > 1 }) ?? 0)
                }
            }
        }
        
        let savedPlayersData = try! JSONEncoder().encode(savedPlayers.sorted(by: {$0.counter > $1.counter}))
        UserDefaults.standard.set(savedPlayersData, forKey: "previousPlayers")
        
        
        print("after ---",savedPlayers.description)
        
    }
    
    func allPreviousPlayersSelected() -> Bool {
        guard let fetchedData = UserDefaults.standard.data(forKey: "previousPlayers")
        else {
            return true
        }
        
        var savedPlayers = try! JSONDecoder().decode([SavedPlayer].self, from: fetchedData)
        
        for playerScore in self.playerScores {
            let name = playerScore.player.name
            if let idx = savedPlayers.firstIndex(where: { $0.name == name }) {
                savedPlayers.remove(at: idx)
            }
        }
        
        if savedPlayers.count == 0 {
            return true
        } else {
            return false
        }
    }
    
    func checkIdenticalName(name : String) -> Bool {
        for playerScore in self.playerScores {
            if name.caseInsensitiveCompare(playerScore.player.name) == .orderedSame {
                return true
            }
        }
        
        return false
    }
    
    func avatarInitialsForPlayers() {
        
        var indexOfDifference = 0
        
        var maxDiffs: [Int] = [Int](repeating: 0, count: self.playerScores.count)
        
        for playerScore in self.playerScores.sorted(by: {$0.player.name.lowercased() < $1.player.name.lowercased()}) {
            
            
//                print(playerScore.player.name,"-",player.name)

            for (index, pScore) in self.playerScores.enumerated() {
                
                if playerScore.player.name != pScore.player.name
                    && playerScore.player.name.lowercased()[0] == pScore.player.name.lowercased()[0] {

//                    print(pScore.player.name, " vs.", playerScore.player.name)
                    
//                    print(playerScore.player.name.lowercased()[indexOfDifference],"=?",pScore.player.name.lowercased()[indexOfDifference])
                    
                    while playerScore.player.name.lowercased()[indexOfDifference] == pScore.player.name.lowercased()[indexOfDifference]
                            &&  pScore.player.name.length >= indexOfDifference
                            && playerScore.player.name.length >= indexOfDifference
                    {
                        indexOfDifference += 1
                        
                        if maxDiffs[index] < indexOfDifference {
                            maxDiffs[index] = indexOfDifference
                        }
                    }
                    
                    
                }
                indexOfDifference = 0
            }
            
        }
        
        for (i,maxDiff) in maxDiffs.enumerated() {
//            print("max ",maxDiff," for ",self.playerScores[i].player.name, " - ", self.playerScores[i].player.name)
            if maxDiff > 0 {
                self.playerScores[i].player.initials = self.playerScores[i].player.name[0] + self.playerScores[i].player.name[maxDiff]
            } else {
                self.playerScores[i].player.initials = self.playerScores[i].player.name[0]
            }
        }
    }
    
    // MARK: - Score functions
    
    func addPointsFor(player : Player, points : Int, marks : [Int]? = nil) {
        
        let nbrOfRounds = self.currentMaxNumberOfRounds()
        let pIndex = self.indexOf(player: player)!

        if self.rules?.roundsInSync == false {
            // Players score independently : no 0 to fill the rounds they did not play
            self.playerScores[pIndex].addPoints(scoreValue: points, marks: marks)
        } else if self.playerScores[pIndex].pointsList.count == nbrOfRounds {
            self.playerScores[pIndex].addPoints(scoreValue: points, marks: marks)
        } else if self.playerScores[pIndex].pointsList.count == (nbrOfRounds - 1) {
            self.playerScores[pIndex].addPoints(scoreValue: points, marks: marks)
        } else {
            self.playerScores[pIndex].addPoints(scoreValue: 0)
            self.addPointsFor(player: player, points: points, marks: marks)
        }
        
        self.maxNbrOfRounds = self.currentMaxNumberOfRounds()
        self.recordHistory()
    }
    
    func addPointsFor(player : Player, points : Int, round : Int) {
        
        let pIndex = self.indexOf(player: player)!
        
        if self.playerScores[pIndex].pointsList.count == round {
            self.playerScores[pIndex].addPoints(scoreValue: points)
        } else {
            self.playerScores[pIndex].addPoints(scoreValue: 0)
            self.addPointsFor(player: player, points: points, round: round)
        }
        self.recordHistory()
        
//        self.maxNbrOfRounds = self.currentMaxNumberOfRounds()
    }
    
    // Games entered a whole round at once (Coinche, Belote, Tarot, Cricket) : the round goes for everyone,
    // otherwise the next rounds of this player shift and no longer face those of the others
    func deletePointsFor(player : Player, round : Int) {
        let indices = self.entersRounds ? Array(self.playerScores.indices) : [self.indexOf(player: player)!]
        for index in indices
            where self.playerScores[index].pointsList.indices.contains(round) {
            
            self.playerScores[index].pointsList.remove(at: round)
            
            // Adjust roundNbr for all points
            // (Decrease round for those after)
            for point in self.playerScores[index].pointsList {
                if point.round > round {
                    let pointIndex = self.playerScores[index].indexFor(round: point.round)!
                    self.playerScores[index].pointsList[pointIndex].round -= 1
                }
            }
        }
        
        self.maxNbrOfRounds = self.currentMaxNumberOfRounds()
        self.recordHistory()
    }
    
    // Coinche and Belote : partners share their score, a correction goes to both
    func modifyPointsFor(player : Player, round : Int, points : Int) {
        for index in self.teamIndices(of: self.indexOf(player: player)!)
            where self.playerScores[index].indexFor(round: round) != nil {
            self.playerScores[index].modifyScore(newScore: points, forRound: round)
        }
        self.recordHistory()
    }
    
    func findScore(playerScore: PlayerScore) -> PlayerScore {
        return playerScores[playerScores.firstIndex(where: {$0.id == playerScore.id})!]
    }
    
    // No players and no game, as when the app starts : the game played stays in the history
    func resetAll() {
        self.recordID = nil
        self.playerScores = []
        self.maxNbrOfRounds = 0
        self.rules = nil
        self.saveSnapshot()
    }

    // keepingGame : a new game of the same game, otherwise the players are asked which game they play
    func resetScores (keepingGame : Bool) {
        // The game ends : its history entry stays as it is
        self.recordID = nil

        for (index, _) in playerScores.enumerated() {
            playerScores[index].resetScore()
        }

        self.maxNbrOfRounds = 0
        if !keepingGame {
            self.rules = nil
        }
        
        self.saveSnapshot()
    }
    
    //    func maxScore() -> Int {
    //        var maxScore = Int (0)
    //        for score in self.playerScores {
    //            if maxScore < score.totalScore()  {
    //                maxScore = score.totalScore()
    //            }
    //        }
    //        return maxScore
    //    }
    
    func currentMaxNumberOfRounds() -> Int {
        var maxNbrRounds = 0
        for score in self.playerScores {
            if score.pointsList.count > maxNbrRounds  {
                maxNbrRounds = score.pointsList.count
            }
        }
        return maxNbrRounds
    }
    
    
    
    
    //    func ranking(for playerScore:PlayerScore) -> Int {
    //
    //        var ranking = 1
    //
    //        let playerScore = self.findScore(playerScore: playerScore).totalScore()
    //
    //        for score in self.playerScores {
    //            if score.totalScore() > playerScore {
    //                ranking += 1
    //            }
    //        }
    //        return ranking
    //    }
    
    func addTestPlayers (){
        
        //        self.addPlayer(player: Player(name: "Steph", photoImage: UIImage(named: "steph-test"), gradientIndex: 0))
        //        self.addPlayer(player: Player(name: "Sof", photoImage: UIImage(named: "vertical"), gradientIndex: 1))
        //        self.addPlayer(player: Player(name: "Chloé", photoImage: UIImage(named: "chloe"), gradientIndex: 3))
        //        self.addPlayer(player: Player(name: "Gaby", photoImage: UIImage(named: "gaby"), gradientIndex: 4))
        //
        self.addPlayer(player: Player(name: "Emma", initials: "Em",  gradientIndex: Int.random(in: 1 ..< 5)))
        self.addPlayer(player: Player(name: "Marc", initials: "M",  gradientIndex: Int.random(in: 5 ..< 10)))
        self.addPlayer(player: Player(name: "Mat", initials: "Mt",  gradientIndex: Int.random(in: 10 ..< 15)))
        self.addPlayer(player: Player(name: "Eva", initials: "Ev",  gradientIndex: Int.random(in: 15 ..< 20)))
        self.addPlayer(player: Player(name: "Louis", initials: "Lo",  gradientIndex: Int.random(in: 1 ..< 20)))
        self.addPlayer(player: Player(name: "Zoe", initials: "Z",  gradientIndex: Int.random(in: 1 ..< 20)))
//        self.addPlayer(player: Player(name: "Gabriel", initials: "G",  gradientIndex: Int.random(in: 1 ..< 20)))
//        self.addPlayer(player: Player(name: "Emily", initials: "El",  gradientIndex: Int.random(in: 1 ..< 20)))
//        self.addPlayer(player: Player(name: "Chris", initials: "C",  gradientIndex: Int.random(in: 1 ..< 20)))
//        self.addPlayer(player: Player(name: "Steve", initials: "S",  gradientIndex: Int.random(in: 1 ..< 20)))
        
        //        self.addEmptyPlayer(with: gradiants[Int.random(in: 0 ..< 5)])
        //        self.addEmptyPlayer(with: gradiants[Int.random(in: 5 ..< 10)])
        //        self.addEmptyPlayer(with: gradiants[Int.random(in: 10 ..< 15)])
        //        self.addEmptyPlayer(with: gradiants[Int.random(in: 15 ..< 20)])
        
        self.playerScores[0].addPoints(scoreValue: -1)
        self.playerScores[0].addPoints(scoreValue: -2)
        self.playerScores[0].addPoints(scoreValue: 5)
        self.playerScores[0].addPoints(scoreValue: 7)
        self.playerScores[0].addPoints(scoreValue: 10)
        self.playerScores[0].addPoints(scoreValue: -12)
        self.playerScores[0].addPoints(scoreValue: 8)
        self.playerScores[0].addPoints(scoreValue: 13)
        self.playerScores[0].addPoints(scoreValue: 20)
        self.playerScores[0].addPoints(scoreValue: 12)
        self.playerScores[0].addPoints(scoreValue: 9)
        self.playerScores[0].addPoints(scoreValue: 0)
        self.playerScores[0].addPoints(scoreValue: 3)
        self.playerScores[0].addPoints(scoreValue: -12)
        self.playerScores[0].addPoints(scoreValue: -1)
        self.playerScores[0].addPoints(scoreValue: 5)
//        self.playerScores[0].addPoints(scoreValue: 7)
//        self.playerScores[0].addPoints(scoreValue: 7)
//
//        self.playerScores[1].addPoints(scoreValue: 10)
        self.playerScores[1].addPoints(scoreValue: 11)
//        self.playerScores[1].addPoints(scoreValue: 1)
//        self.playerScores[1].addPoints(scoreValue: 13)
//        self.playerScores[1].addPoints(scoreValue: 0)
//        self.playerScores[1].addPoints(scoreValue: -1)
//        self.playerScores[1].addPoints(scoreValue: -2)
//        self.playerScores[1].addPoints(scoreValue: -5)
//        self.playerScores[1].addPoints(scoreValue: 8)
//        self.playerScores[1].addPoints(scoreValue: 10)
//        self.playerScores[1].addPoints(scoreValue: 10)
//        self.playerScores[1].addPoints(scoreValue: 10)
//        self.playerScores[1].addPoints(scoreValue: 6)
//        self.playerScores[1].addPoints(scoreValue: 7)
//        self.playerScores[1].addPoints(scoreValue: 3)
//        self.playerScores[1].addPoints(scoreValue: 7)
//        self.playerScores[1].addPoints(scoreValue: 7)
//        self.playerScores[1].addPoints(scoreValue: 7)
//
        self.playerScores[2].addPoints(scoreValue: 2)
        self.playerScores[2].addPoints(scoreValue: 20)
//        self.playerScores[2].addPoints(scoreValue: 22)
//        self.playerScores[2].addPoints(scoreValue: 2)
//        self.playerScores[2].addPoints(scoreValue: 2)
//        self.playerScores[2].addPoints(scoreValue: 2)
//        self.playerScores[2].addPoints(scoreValue: 24)
//        self.playerScores[2].addPoints(scoreValue: -2)
//        self.playerScores[2].addPoints(scoreValue: 6)
//        self.playerScores[2].addPoints(scoreValue: 4)
//        self.playerScores[2].addPoints(scoreValue: 4)
//        self.playerScores[2].addPoints(scoreValue: 4)
//        self.playerScores[2].addPoints(scoreValue: 2)
//        self.playerScores[2].addPoints(scoreValue: -1)
//        self.playerScores[2].addPoints(scoreValue: 12)
//        self.playerScores[2].addPoints(scoreValue: 22)
//        self.playerScores[2].addPoints(scoreValue: 32)
//        self.playerScores[2].addPoints(scoreValue: 2)
//
        self.playerScores[3].addPoints(scoreValue: 1)
        self.playerScores[3].addPoints(scoreValue: 2)
        self.playerScores[3].addPoints(scoreValue: 3)
//        self.playerScores[3].addPoints(scoreValue: 4)
//        self.playerScores[3].addPoints(scoreValue: -4)
//        self.playerScores[3].addPoints(scoreValue: 32)
//        self.playerScores[3].addPoints(scoreValue: 103)
//        self.playerScores[3].addPoints(scoreValue: 3)
//        self.playerScores[3].addPoints(scoreValue: 2)
//        self.playerScores[3].addPoints(scoreValue: -30)
//        self.playerScores[3].addPoints(scoreValue: 4)
//        self.playerScores[3].addPoints(scoreValue: 22)
//        self.playerScores[3].addPoints(scoreValue: 0)
//        self.playerScores[3].addPoints(scoreValue: 0)
//        self.playerScores[3].addPoints(scoreValue: 13)
//        self.playerScores[3].addPoints(scoreValue: 53)
//        self.playerScores[3].addPoints(scoreValue: -43)
//        self.playerScores[3].addPoints(scoreValue: 3)
        
        self.maxNbrOfRounds = self.currentMaxNumberOfRounds()

    }
    
}

extension Game {
    convenience init(withTestPlayers: Void) {
        self.init()
        self.addTestPlayers()
    }
    
    convenience init(withTestEmptyNamePlayers: Void) {
        self.init()
        self.addPlayer(player: Player(name: Player.defaultName, initials: "",  gradientIndex: 1))
        self.addPlayer(player: Player(name: Player.defaultName, initials: "",  gradientIndex: 2))
        self.addPlayer(player: Player(name: Player.defaultName, initials: "",  gradientIndex: 3))
        self.addPlayer(player: Player(name: Player.defaultName, initials: "",  gradientIndex: 4))
        self.addPlayer(player: Player(name: Player.defaultName, initials: "",  gradientIndex: 5))
        self.addPlayer(player: Player(name: Player.defaultName, initials: "",  gradientIndex: 6))
        self.addPlayer(player: Player(name: Player.defaultName, initials: "",  gradientIndex: 7))

    }
}

extension Sequence where Element: Hashable {
    func uniqued() -> [Element] {
        var set = Set<Element>()
        return filter { set.insert($0).inserted }
    }
}





