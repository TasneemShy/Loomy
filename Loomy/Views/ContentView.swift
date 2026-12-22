//
//  ContentView.swift
//  Loomy
//
//  Created by Tasneem Sh.Y. on 23/04/2026.
//

import SwiftUI

struct ContentView: View {
    @State private var selectedTab = AppTab.dashboard

    var body: some View {
        TabView(selection: $selectedTab) {
            Tab("Dashboard", systemImage: "chart.pie.fill", value: AppTab.dashboard) { DashboardView() }
            Tab("Students", systemImage: "person.2", value: AppTab.students) { StudentListView() }
            Tab("Sessions", systemImage: "calendar", value: AppTab.sessions) { SessionsListView() }
            Tab("Subjects", systemImage: "book", value: AppTab.subjects) { SubjectListView() }
            Tab("Settings", systemImage: "gearshape.fill", value: AppTab.settings) { SettingsView() }
        }
        // iPhone keeps the tab bar at the bottom. On iPad the bar at the top can open into a sidebar,
        // so every tab can be reached when the bar is too narrow for all five.
        .tabViewStyle(.sidebarAdaptable)
        .environment(\.selectedTab, selectedTab)
    }
}

#Preview {
    ContentView()
        .environment(AppLock())
        .environment(SaveErrorReporter())
}
