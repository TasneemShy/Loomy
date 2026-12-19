//
//  DashboardView.swift
//  Loomy
//
//  Created by Tasneem Sh.Y. on 25/04/2026.
//

import SwiftUI
import SwiftData
import Charts

struct DashboardView: View {
    @Environment(\.theme) private var theme
    
    // MARK: - Dependencies
    @Query private var students: [Student]
    @Query private var sessions: [Session]
    @Query private var attendanceRecords: [Attendance]
    @Query private var payments: [Payment]
    @Query private var subjects: [Subject]
    @State private var selectedMonth: String? = nil
    @State private var chartPlotWidth: CGFloat = 0
    @AppStorage("dashboardPeriod") private var period: DashboardPeriod = .month
    /// Moves on at midnight, so "this month" and "up to today" stay true while the app is open.
    @State private var now = Date.now
    @State private var balanceList: BalanceList?
    @State private var pickedStudent: Student?
    @State private var openedStudent: Student?
    @State private var showsAllSubjects = false
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .subheadline) private var methodIconWidth: CGFloat = 20
    @ScaledMetric(relativeTo: .body) private var statIconWidth: CGFloat = 26
    
    // ربط العملة بالإعدادات
    @AppStorage("selectedCurrency") private var selectedCurrency: Currency = .ils
    
    // MARK: - Main Body
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    //  كروت الملخص المالي
                    mainFinancialCards
                    
                    overallPerformanceChart

                    receivedByMethodSection
                    
                    //  إحصائيات سريعة
                    quickStatsSection
                    
                    subjectDistributionChart
                }
                .padding()
            }
            .startsAtTop(in: .dashboard)
            .navigationTitle("Dashboard")
            .toolbarTitleDisplayMode(.inlineLarge)
            .background(theme.background) // لون الخلفية الجديد
            .navigationDestination(item: $openedStudent) { StudentDetailView(student: $0) }
            // The student's page opens once the sheet has closed, so it can show its own sheets and alerts.
            .sheet(item: $balanceList, onDismiss: {
                openedStudent = pickedStudent
                pickedStudent = nil
            }) { list in
                BalanceListView(list: list, balances: balances(list), period: period, currency: selectedCurrency) { student in
                    pickedStudent = student
                    balanceList = nil
                }
            }
            .onReceive(NotificationCenter.default.publisher(for: UIApplication.significantTimeChangeNotification)) { _ in
                now = .now
            }
        }
    }
}

// MARK: - Subviews
extension DashboardView {
    private var periodSessions: [Session] { DashboardStats.sessions(sessions, in: period, now: now) }
    private var periodAttendance: [Attendance] { DashboardStats.attendance(attendanceRecords, in: period, now: now) }
    private var periodPayments: [Payment] { DashboardStats.payments(payments, in: period, now: now) }

    /// This month apart from the rest; for a year and all time, everything is in `rest`.
    private func balances(_ list: BalanceList) -> BalanceSplit {
        switch (list, period) {
        case (.owing, .month): DashboardStats.owingByMonth(students, now: now)
        case (.paidAhead, .month): DashboardStats.paidAheadByMonth(students, now: now)
        case (.owing, _): BalanceSplit(rest: DashboardStats.owing(students))
        case (.paidAhead, _): BalanceSplit(rest: DashboardStats.paidAhead(students))
        }
    }

    /// Title of a card that follows the period switch, with the period spelled out next to it.
    private func periodTitle(_ title: LocalizedStringKey) -> some View {
        DashboardSectionTitle(title: title, detail: period.title)
    }

    /// كروت المبالغ الكلية (ديون وأرباح)
    private var mainFinancialCards: some View {
        VStack(spacing: 12) {
            Picker("Period", selection: $period) {
                ForEach(DashboardPeriod.allCases) { Text($0.title).tag($0) }
            }
            .pickerStyle(.segmented)
            .padding(.bottom, 4)

            // السطر الأول: الحالي مقابل المتوقع
            cardPair {
                moneyCard(title: "Received", value: periodPayments.totalReceived,
                          icon: "wallet.pass.fill", color: theme.success, prominent: true)
                moneyCard(title: "Earned", value: periodAttendance.totalExpectedEarnings,
                          icon: "target", color: theme.accent, prominent: true)
            }

            cardPair {
                balanceCard(.owing, total: students.totalGlobalDebt,
                            icon: "exclamationmark.triangle.fill", color: theme.danger)
                balanceCard(.paidAhead, total: students.totalGlobalExtra,
                            icon: "plus.circle.fill", color: theme.info)
            }
            .fixedSize(horizontal: false, vertical: true)
        }
    }

    /// Two cards side by side, or one under the other at the largest text sizes, where half the width cuts the names.
    private func cardPair(@ViewBuilder _ cards: () -> some View) -> some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: 12)) : AnyLayout(HStackLayout(spacing: 12))
        return layout { cards() }
    }

    /// This month's part, with the total under it when there is more. Opens the list of students behind it;
    /// there is nothing to open when the total is 0.
    @ViewBuilder
    private func balanceCard(_ list: BalanceList, total: Decimal, icon: String, color: Color) -> some View {
        let value = period == .month ? balances(list).month.reduce(0) { $0 + abs($1.amount) } : total
        let card = moneyCard(title: list.title, value: value, total: value == total ? nil : total,
                             icon: icon, color: color, prominent: false, opensList: total != 0)
        if total == 0 {
            card
        } else {
            Button { balanceList = list } label: { card }
                .buttonStyle(.plain)
                .accessibilityHint("Shows the students")
        }
    }

    /// توزيع الساعات
    private var quickStatsSection: some View {
        // All time counts everyone and everything; a month or a year, only what was taught in it.
        let studentCount = period == .all ? students.count : DashboardStats.studentCount(in: periodAttendance)
        let subjectCount = period == .all ? subjects.count : DashboardStats.subjectCount(in: periodSessions)

        return VStack(spacing: 0) {
            periodTitle("Quick Stats")
                .padding(.top, 12)
                .padding(.bottom, 4)
            statRow("Total Students", value: studentCount.formatted(), icon: "person.2.fill")
            statDivider
            statRow("Total Sessions", value: periodSessions.count.formatted(), icon: "calendar")
            statDivider
            statRow("Total Hours", value: hours(\.totalHours), icon: "clock.fill")
            statDivider
            hoursSplit
            statDivider
            statRow("Total Subjects", value: subjectCount.formatted(), icon: "book.closed.fill")
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 4)
        .background(theme.surface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    /// In person and online next to each other, on the same left and right edges as the rows around them.
    private var hoursSplit: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 10) {
                inPersonHours.frame(maxWidth: .infinity)
                Divider()
                onlineHours.frame(maxWidth: .infinity)
            }
            .fixedSize(horizontal: false, vertical: true)
            // Not enough room, as with large text: one under the other.
            VStack(spacing: 10) {
                inPersonHours
                onlineHours
            }
        }
        .padding(.vertical, 12)
    }

    private var inPersonHours: some View {
        statRow("In person", value: hours(\.offlineHours), icon: "house.fill", detailColor: theme.inPerson)
    }

    private var onlineHours: some View {
        statRow("Online", value: hours(\.onlineHours), icon: "globe", detailColor: theme.online)
    }

    private func hours(_ kind: KeyPath<HoursSplit, Double>) -> String {
        "\(DashboardStats.hours(of: periodSessions)[keyPath: kind].formatted())h"
    }
    
    /// Money received per payment method, as share bars (R3.1).
    @ViewBuilder
    private var receivedByMethodSection: some View {
        let totals = DashboardStats.receivedByMethod(periodPayments, unrecordedName: PaymentMethod.missingName)
        if !totals.isEmpty {
            let largest = totals.map(\.amount).max() ?? 1
            VStack(alignment: .leading, spacing: 14) {
                periodTitle("Received by Method")
                ForEach(totals) { total in
                    methodRow(total, share: Money.double(total.amount) / max(Money.double(largest), 1))
                }
            }
            .padding()
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(theme.surface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        }
    }

    private func methodRow(_ total: MethodTotal, share: Double) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            LargeTextStack(spacing: 8) {
                Image(systemName: total.systemImage)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(total.id == nil ? theme.secondaryText : theme.accent)
                    .frame(width: methodIconWidth)
                    .accessibilityHidden(true)
                Text(total.name)
                    .font(.subheadline)
                    .foregroundStyle(total.id == nil ? theme.secondaryText : theme.text)
                RowSpacer()
                Text(total.amount.formatted(currency: selectedCurrency))
                    .font(.subheadline.bold())
                    .fixedSize()
            }
            GeometryReader { proxy in
                Capsule()
                    .fill(theme.badgeFill(theme.accent))
                    .overlay(alignment: .leading) {
                        Capsule()
                            .fill(total.id == nil ? theme.secondaryText : theme.accent)
                            .frame(width: max(proxy.size.width * share, 6))
                    }
            }
            .frame(height: 6)
            .accessibilityHidden(true)
        }
        .accessibilityElement(children: .combine)
    }

    private var overallPerformanceChart: some View {
        let received = periodPayments.map { (date: $0.date, amount: $0.amount) }
        let months = switch period {
        case .month: DashboardStats.weeklyEarnings(received, now: now)
        case .year: DashboardStats.monthlyEarnings(received)
        case .all: DashboardStats.allEarnings(received)
        }
        let average = DashboardStats.averageEarnings(of: months)
        // 25% headroom above the tallest bar so the selected-month bubble fits.
        let maxAmount = Money.double(months.map(\.amount).max() ?? 0)
        let yAxisUpperBound = maxAmount == 0 ? 100 : maxAmount * 1.25

        return VStack(alignment: .leading, spacing: 14) {
            periodTitle("Performance")
            if received.isEmpty {
                Text(period.noPaymentsText(hasOtherPayments: !payments.isEmpty))
                    .foregroundStyle(theme.secondaryText)
                    .frame(maxWidth: .infinity, minHeight: 120)
            } else {
                Chart {
                    ForEach(months) { month in
                        BarMark(
                            x: .value("Month", month.label),
                            y: .value("Earnings", Money.double(month.amount))
                        )
                        .foregroundStyle(theme.accent.gradient)
                        .cornerRadius(5)
                        .accessibilityLabel(spokenLabel(month))
                        .accessibilityValue(month.amount.formatted(currency: selectedCurrency))
                        .annotation(position: .top, overflowResolution: .init(x: .fit(to: .chart), y: .fit(to: .chart))) {
                            if selectedMonth == month.label {
                                selectedMonthBubble(amount: month.amount)
                            }
                        }
                    }

                    if let average, months.count > 1, period != .month {
                        // Clears a strip in the bars, where the dashes would nearly vanish in dark mode.
                        RuleMark(y: .value("Average", Money.double(average)))
                            .lineStyle(StrokeStyle(lineWidth: 6))
                            .foregroundStyle(theme.surface)
                            .accessibilityHidden(true)
                        RuleMark(y: .value("Average", Money.double(average)))
                            .lineStyle(StrokeStyle(lineWidth: 2, dash: [5]))
                            .foregroundStyle(theme.secondaryText)
                            .annotation(position: .top, alignment: .leading) {
                                Text("Avg \(average.formatted(currency: selectedCurrency))")
                                    .font(.caption2.bold())
                                    .foregroundStyle(theme.secondaryText)
                                    .padding(.horizontal, 3)
                                    .background(theme.surface, in: RoundedRectangle(cornerRadius: 4))
                            }
                            .accessibilityLabel("Average")
                            .accessibilityValue(average.formatted(currency: selectedCurrency))
                    }
                }
                .chartYScale(domain: 0...yAxisUpperBound)
                .chartYAxis { AxisMarks(position: .leading) }
                .chartXAxis {
                    AxisMarks { value in
                        AxisGridLine()
                        AxisValueLabel {
                            if let label = value.as(String.self), let month = months.first(where: { $0.label == label }) {
                                monthLabel(month, among: months)
                                    .frame(width: chartPlotWidth / CGFloat(months.count))
                            }
                        }
                    }
                }
                .chartXSelection(value: $selectedMonth)
                // The axis does not tell its labels how much room a month has.
                .chartBackground { proxy in
                    Color.clear.onChange(of: proxy.plotSize.width, initial: true) { _, width in
                        chartPlotWidth = width
                    }
                }
                .frame(height: 250)
            }
        }
        .padding()
        .background(theme.surface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private func spokenLabel(_ bar: MonthlyEarning) -> String {
        guard let name = bar.name else { return bar.month.formatted(.gregorian.month(.wide).year()) }
        return period == .month ? "\(name) \(bar.month.formatted(.gregorian.month(.wide)))" : name
    }

    /// "Dec", in smaller type when the months are tight, and "D" only when that does not fit either.
    private func monthLabel(_ month: MonthlyEarning, among months: [MonthlyEarning]) -> some View {
        // As wide as the widest month, so all of them switch together.
        func label(_ format: Date.FormatStyle, _ font: Font) -> some View {
            ZStack {
                ForEach(months) { Text($0.name ?? $0.month.formatted(format)).hidden() }
                Text(month.name ?? month.month.formatted(format))
            }
            .font(font)
            .lineLimit(1)
        }
        return ViewThatFits(in: .horizontal) {
            label(.gregorian.month(.abbreviated), .caption)
            label(.gregorian.month(.abbreviated), .caption2)
            label(.gregorian.month(.narrow), .caption2)
            // The axis has a fixed width: smaller text rather than "1…". VoiceOver reads the bar itself.
            label(.gregorian.month(.narrow), .caption2).dynamicTypeSize(...DynamicTypeSize.xxxLarge)
            label(.gregorian.month(.narrow), .caption2).dynamicTypeSize(...DynamicTypeSize.large)
        }
        .foregroundStyle(theme.secondaryText)
    }

    /// Amount shown above the bar the user is touching.
    private func selectedMonthBubble(amount: Decimal) -> some View {
        VStack(spacing: 2) {
            Text(amount.formatted(currency: selectedCurrency))
                .font(.caption.bold())
                .foregroundStyle(theme.text)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(theme.background)
                .cornerRadius(8)
                .shadow(color: theme.text.opacity(0.15), radius: 3, x: 0, y: 2)

            Image(systemName: "arrowtriangle.down.fill")
                .font(.system(size: 8))
                .foregroundStyle(theme.background)
                .offset(y: -3)
                .accessibilityHidden(true)
        }
        .padding(.bottom, 2)
    }

    private var subjectDistributionChart: some View {
        let sessions = periodSessions
        let stats = DashboardStats.sessionsPerSubject(sessions, noSubjectName: Subject.missingName)
        let slices = subjectSlices(stats)

        return VStack(alignment: .leading, spacing: 10) {
            periodTitle("Subjects Breakdown")
                .padding(.bottom, 5)

            if stats.isEmpty {
                Text("No sessions yet.")
                    .foregroundStyle(theme.secondaryText)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding()
            } else {
                // Side by side when it fits; ring above the legend at large text sizes.
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 24) {
                        subjectRing(slices, total: sessions.count)
                        subjectLegend(stats, slices: slices)
                            .frame(minWidth: 150)
                    }
                    VStack(alignment: .leading, spacing: 16) {
                        subjectRing(slices, total: sessions.count)
                            .frame(maxWidth: .infinity)
                        subjectLegend(stats, slices: slices)
                    }
                }
            }
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(theme.surface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    /// One slice of the ring with its color and legend line.
    private struct SubjectSlice: Identifiable {
        let id: Int
        let name: String
        let count: Int
        let color: Color
    }

    /// Shades of the accent, strongest for the subject with the most sessions, so the ring belongs to the theme.
    /// More shades than `maxSubjectSlices` look alike, so the smaller subjects share one grey slice.
    private func subjectSlices(_ stats: [SubjectSessionCount]) -> [SubjectSlice] {
        let (shown, others) = DashboardStats.subjectSlices(stats)
        let step = shown.count > 1 ? min(0.28, 0.75 / Double(shown.count - 1)) : 0
        var slices = shown.enumerated().map { index, stat in
            SubjectSlice(id: index, name: stat.name, count: stat.count, color: theme.accent.opacity(1 - step * Double(index)))
        }
        if !others.isEmpty {
            slices.append(SubjectSlice(id: shown.count, name: String(localized: "\(others.count) others"),
                                       count: others.reduce(0) { $0 + $1.count }, color: theme.secondaryText.opacity(0.5)))
        }
        return slices
    }

    /// Legend: the name and numbers carry the meaning, the dot only links them to the ring.
    private func subjectLegend(_ stats: [SubjectSessionCount], slices: [SubjectSlice]) -> some View {
        let isGrouped = stats.count > slices.count
        // Opened up, every subject has its own line; the grouped ones keep the grey dot of their slice.
        let rows = isGrouped && showsAllSubjects
            ? stats.enumerated().map { index, stat in
                SubjectSlice(id: index, name: stat.name, count: stat.count, color: slices[min(index, slices.count - 1)].color)
            }
            : slices
        return VStack(alignment: .leading, spacing: 14) {
            ForEach(rows) { row in
                subjectLegendRow(row, total: max(stats.reduce(0) { $0 + $1.count }, 1))
            }
            if isGrouped {
                Button(showsAllSubjects ? "Show fewer" : "Show all \(stats.count)") {
                    showsAllSubjects.toggle()
                }
                .font(.subheadline.weight(.medium))
                .foregroundStyle(theme.accent)
            }
        }
    }

    private func subjectLegendRow(_ row: SubjectSlice, total: Int) -> some View {
        HStack(spacing: 8) {
            Circle()
                .fill(row.color)
                .frame(width: 10, height: 10)
            Text(row.name)
                .font(.subheadline)
                .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 2) // room for the level after a long name
            Spacer(minLength: 8)
            Text(row.count, format: .number)
                .font(.subheadline.bold())
                .monospacedDigit()
            Text(Double(row.count) / Double(total), format: .percent.precision(.fractionLength(0)))
                .font(.caption)
                .monospacedDigit()
                .foregroundStyle(theme.secondaryText)
                .frame(minWidth: 36, alignment: .trailing)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(row.name)
        .accessibilityValue(row.count == 1 ? "1 session" : "\(row.count) sessions")
    }

    private func subjectRing(_ slices: [SubjectSlice], total: Int) -> some View {
        Chart(slices) { slice in
            SectorMark(
                angle: .value("Sessions", slice.count),
                innerRadius: .ratio(0.68),
                angularInset: 1.5
            )
            .cornerRadius(5)
            .foregroundStyle(slice.color)
        }
        .chartBackground { _ in
            VStack(spacing: 0) {
                Text(total, format: .number)
                    .font(.title2.bold())
                Text("sessions")
                    .font(.caption2)
                    .foregroundStyle(theme.secondaryText)
            }
            .dynamicTypeSize(...DynamicTypeSize.xxLarge) // has to fit inside the ring
        }
        .frame(width: 140, height: 140)
        // The legend next to it already reads out every subject and count.
        .accessibilityHidden(true)
    }
}

// MARK: - Helper Components
extension DashboardView {
    /// One money figure. All four cards share this look: the surface color, no colored borders or shadows,
    /// and color only on the icon chip (and on the amount for debt and credit, where the color carries meaning).
    private func moneyCard(title: LocalizedStringKey, value: Decimal, total: Decimal? = nil, icon: String, color: Color, prominent: Bool, opensList: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: prominent ? 14 : 10) {
            HStack(spacing: 8) {
                Image(systemName: icon)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(color)
                    .frame(width: 28, height: 28)
                    .background(theme.badgeFill(color), in: Circle())
                    .accessibilityHidden(true)

                Text(title)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(theme.secondaryText)
                    .lineLimit(2)
            }

            HStack {
                Text(value.formatted(currency: selectedCurrency))
                    .font(.system(prominent ? .title : .title2, design: .rounded).weight(.bold))
                    .foregroundStyle(prominent ? theme.text : (value == 0 ? theme.secondaryText : color))
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                if opensList {
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.forward")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(theme.secondaryText)
                        .accessibilityHidden(true)
                }
            }
            if let total {
                Text("\(total.formatted(currency: selectedCurrency)) in total")
                    .font(.caption)
                    .foregroundStyle(theme.secondaryText)
                    .padding(.top, -6)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(theme.surface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    private var statSpacing: CGFloat { 12 }

    /// Starts where the titles start, so icons, titles and numbers each keep one straight column.
    private var statDivider: some View {
        Divider().padding(.leading, statIconWidth + statSpacing)
    }

    /// One line of Quick Stats. A `detailColor` makes it the smaller line used for the two kinds of hours.
    private func statRow(_ title: LocalizedStringKey, value: String, icon: String, detailColor: Color? = nil) -> some View {
        HStack(spacing: 0) {
            Image(systemName: icon)
                .frame(width: statIconWidth)
                .foregroundStyle(detailColor ?? theme.secondaryText)
                .accessibilityHidden(true)
            Text(title)
                .padding(.leading, statSpacing)
                .foregroundStyle(detailColor == nil ? theme.text : theme.secondaryText)
                .lineLimit(detailColor == nil ? nil : 1)
            Spacer(minLength: 6)
            Text(value)
                .bold()
                .monospacedDigit()
                .foregroundStyle(detailColor ?? theme.text)
        }
        .font(detailColor == nil ? .body : .subheadline)
        .padding(.vertical, detailColor == nil ? 14 : 0)
        .accessibilityElement(children: .combine)
    }
}
