//
//  BattleTabView.swift
//  PokeNotch
//
//  The Battle tab (replaces Expeditions): Raid and Gyms side by side.
//

import SwiftUI

struct BattleTabView: View {
    enum Mode: Hashable { case raid, gyms }
    @State private var mode: Mode

    init(initialMode: Mode = .raid) {
        _mode = State(initialValue: initialMode)
    }

    var body: some View {
        VStack(spacing: 6) {
            PokeSegmentBar(items: [.init(id: Mode.raid, title: "Raid"), .init(id: Mode.gyms, title: "Gyms")],
                           selection: $mode)
                .padding(.horizontal, 14)

            switch mode {
            case .raid: RaidView()
            case .gyms: GymsView()
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }
}
