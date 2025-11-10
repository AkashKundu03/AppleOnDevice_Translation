//
//  ContentView.swift
//  appleTranslation
//
//  Created by Akash Kundu on 29/10/25.
//

import SwiftUI

struct ContentView: View {
    var body: some View {
        NavigationStack {          // optional, but handy for large titles
            TranslateWorkspaceView()
                .navigationTitle("Translate")
                .navigationBarTitleDisplayMode(.large)
        }
    }
}

#Preview { ContentView() }
