//
//  GameSetupView.swift
//  SimpleScorerv01
//
//  Created by Stephane Giloppe on 5/7/20.
//  Copyright © 2020 Stephane Giloppe. All rights reserved.
//

import SwiftUI

struct GameSetupView: View {
    
    @EnvironmentObject var displayInfo : GlobalDisplayInfo
    @EnvironmentObject var game : Game
    
    let dismissHelpForever = UserDefaults.standard.bool(forKey: UserDefaultsKeys.didShowHelpAllScores)
    @State private var showHelp = false
    
    @State private var showingActionSheet = false
    @State private var showSettings = false
    
    @ObservedObject var updates = UpdateChecker.shared
    @Environment(\.openURL) var openURL
    
    let maxHeight = CGFloat(100)
    let maxWidth = CGFloat(300)
    
    var body: some View {
        
        ZStack {
            
            LinearGradient(gradient: Gradient(colors: [Color.red, Color.orange, Color.purple]), startPoint: UnitPoint(x: 0.2, y: 0.2), endPoint: UnitPoint(x: 0.8, y: 0.8))
            
            VStack (spacing : 20) {
                
                RoundedRectangle(cornerRadius: 14)
                    .stroke(Color.offWhite, lineWidth: 1)
                    .frame(maxWidth: maxWidth, maxHeight: maxHeight)
                    .overlay(
                        Text(L("RESET SCORES"))
                            .fontWeight(.semibold)
                            .font(.system(.largeTitle, design: .rounded))
                            .foregroundColor(Color .offWhite)
                    )
                    .onTapGesture {
                        self.showingActionSheet = true
                    }
                    .actionSheet(isPresented: $showingActionSheet) {
                        ActionSheet(title: Text(L("Reset")).font(.system(.headline, design: .rounded)), buttons: self.resetButtons())
                    }
                
                
                
                HStack {
                    Rectangle().fill(Color.clear).border(width: 1, edge: .trailing, color: .offWhite)
                        .contentShape(Rectangle())
                        .overlay(
                            Text(" −")
                                .font(Font.system(size: 40, weight: .light, design: .rounded))
                                .foregroundColor(Color.offWhite)
                                .opacity(game.playerScores.count == 0 ? 0.5 : 1)
                        )
//                        .padding(.trailing)
                        .onTapGesture {
                            if self.game.playerScores.count > 0 {
                                if let index = self.game.playerScores.last?.player.gradientIndex {
                                    self.displayInfo.gradientIndices.append(index)
                                }
                                self.game.removeLastPlayer()
                                self.displayInfo.setSizeAndScroll(nbrPlayers: self.game.playerScores.count)
                            }
                        }
                        .frame(width: 100)
                    
                    
                    
                    VStack {
                        Text("\(self.game.playerScores.count)")
                            .font(Font.system(size: 30, weight: .regular, design: .rounded))
                            .foregroundColor(Color .offWhite)
                        
                        Text(self.game.playerScores.count > 1 ? L("PLAYERS") : L("PLAYER"))
                            .font(Font.system(size: 15, weight: .light, design: .rounded))
                            .lineLimit(1)
                            .minimumScaleFactor(0.1)
                            .foregroundColor(Color .offWhite)
                    }.frame(width: 100)
                    
                    
                    Rectangle().fill(Color.clear).border(width: 1, edge: .leading, color: .offWhite)
                        .contentShape(Rectangle())
                        .overlay(
                            Text("+ ")
                            .font(Font.system(size: 40, weight: .light, design: .rounded))
                            .foregroundColor(Color.offWhite)
                            .opacity(self.displayInfo.gradientIndices.count > 0 ? 1 : 0.5)
                        )
                            
                        .onTapGesture {
                            
                            if let index = self.displayInfo.gradientIndices.popLast() {
                                self.game.addEmptyPlayer(withGradientIndex: index)
                                self.displayInfo.setSizeAndScroll(nbrPlayers: self.game.playerScores.count)
                            }
                        }
                        .frame(width: 100)
                    
                }
                .overlay(
                    RoundedRectangle(cornerRadius: 14).stroke(Color.offWhite, lineWidth: 1)
                )
                .frame(maxWidth: maxWidth, maxHeight: maxHeight)

                RoundedRectangle(cornerRadius: 14)
                    .stroke(Color.offWhite, lineWidth: 1)
                    .frame(maxWidth: maxWidth, maxHeight: maxHeight)
                    .contentShape(Rectangle())
                    .overlay(
                        VStack {
                            Text(L("PLAY"))
                                .fontWeight(.semibold)
                                .font(.system(.largeTitle, design: .rounded))
                                .foregroundColor(Color .offWhite)
                            if let rules = self.game.rules, !rules.name.isEmpty {
                                // While the players are set : what the game needs, without an alert at each tap
                                Text(self.game.hasWrongPlayerCount
                                     ? "\(rules.displayName) · \(rules.playerCountHint)".uppercased()
                                     : rules.displayName.uppercased())
                                    .font(Font.system(size: 15, weight: .light, design: .rounded))
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.1)
                                    .foregroundColor(Color .offWhite)
                            }
                        }
                    ).onTapGesture {
                        self.moveNextScreen()
                    }
            }
            .padding()
        }
        .mask(
            VStack (spacing : 20) {
                Rectangle().cornerRadius(14).frame(maxWidth: maxWidth, maxHeight: maxHeight)
                Rectangle().cornerRadius(14).frame(maxWidth: maxWidth, maxHeight: maxHeight)
                Rectangle().cornerRadius(14).frame(maxWidth: maxWidth, maxHeight: maxHeight)
            }
                .padding()
        )
        .shadow(color: Color.black.opacity(0.3), radius: 10, x: 0, y: 10)
        // Settings of the app, between the arrows : appearance and language. Part of this screen, it turns away with it
        .overlay(alignment: .bottom) {
            Image(systemName: "gearshape")
                .font(.system(.largeTitle, design: .rounded).weight(.light))
                .foregroundColor(Color.gray.opacity(0.5))
                .contentShape(Circle())
                .onTapGesture {
                    self.showSettings = true
                }.padding()
        }
        // The screens behind take the new language once the settings are closed
        .sheet(isPresented: $showSettings, onDismiss: {
            AppSettings.shared.applyLanguage()
        }) {
            SettingsView()
        }
        .alert(L("Version %@ is available", updates.versionToAnnounce ?? ""), isPresented: announcesUpdate) {
            Button(L("Update")) {
                updates.markAnnounced()
                openURL(AppConfig.appStoreURL)
            }
            Button(L("Not now"), role: .cancel) {
                updates.markAnnounced()
            }
        } message: {
            Text(L("You can also update later, from the settings."))
        }
    }
    
    // Only on this screen, with nothing open over it : a game is never interrupted
    var announcesUpdate: Binding<Bool> {
        Binding(
            get: {
                self.updates.versionToAnnounce != nil && self.displayInfo.screenDisplayed == .gameSetup
                    && !self.showSettings && !self.showingActionSheet
            },
            set: { _ in })
    }
    
    // Same game again or another one : changing the game also starts from 0
    // Reset scores : same players, same game, scores back to 0. Reset all : as when the app starts
    // Change game : same players, scores back to 0 and another game to choose
    func resetButtons() -> [ActionSheet.Button] {
        var buttons : [ActionSheet.Button] = [
            .default(Text(L("Reset scores"))) {
                self.game.resetScores(keepingGame: true)
                if game.playerScores.count > 0 {
                    self.moveNextScreen()
                }
            }
        ]
        if self.game.rules != nil && game.playerScores.count > 0 {
            buttons.append(.default(Text(L("Change game"))) {
                self.game.resetScores(keepingGame: false)
                self.moveNextScreen()
            })
        }
        buttons.append(.destructive(Text(L("Reset all"))) {
            withAnimation {
                self.game.resetAll()
                self.displayInfo.gradientIndices = Array(gradiants.indices).shuffled()
                self.displayInfo.setSizeAndScroll(nbrPlayers: 0)
            }
        })
        buttons.append(.cancel(Text(L("Cancel"))))
        return buttons
    }
    
    // Slides to the names of the players, then the game : only what is still missing
    func moveNextScreen() {
        guard self.game.playerScores.count > 0 else { return }
        withAnimation {
            self.displayInfo.screenDisplayed = self.displayInfo.screenAfterSetup(game: self.game)
        }
    }
    
}



struct GameSetupView_Previews: PreviewProvider {
    static var previews: some View {
        
        GameSetupView()
            .environmentObject(Game())
            .environmentObject(GlobalDisplayInfo())
    }
}




