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
            // 1. الشاشة الجديدة (الداشبورد)
            DashboardView()
                .tabItem {
                    Label("Dashboard", systemImage: "chart.pie.fill")
                }
                .tag(AppTab.dashboard)

            // 2. شاشة الطلاب
            StudentListView()
                .tabItem {
                    Label("Students", systemImage: "person.2")
                }
                .tag(AppTab.students)

            // 3. شاشة الحصص
            SessionsListView()
                .tabItem {
                    Label("Sessions", systemImage: "calendar")
                }
                .tag(AppTab.sessions)

            // 4. شاشة المواد
            SubjectListView()
                .tabItem {
                    Label("Subjects", systemImage: "book")
                }
                .tag(AppTab.subjects)
            
            SettingsView() // ⚙️ الإضافة الجديدة
                .tabItem { Label("Settings", systemImage: "gearshape.fill") }
                .tag(AppTab.settings)
        }
        .environment(\.selectedTab, selectedTab)
    }
}

#Preview {
    ContentView()
        .environment(AppLock())
        .environment(SaveErrorReporter())
}
