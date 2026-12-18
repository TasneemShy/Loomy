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
    @State private var showsAllSubjects = false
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
                    
                    VStack(alignment: .leading) {
                        Text("Performance")
                            .font(.headline)
                            .padding(.leading, 4)
                        
                        overallPerformanceChart
                    }

                    receivedByMethodSection
                    
                    //  إحصائيات سريعة
                    quickStatsSection
                    
                    subjectDistributionChart
                }
                .padding()
            }
            .startsAtTop(in: .dashboard)
            .navigationTitle("Dashboard")
            .background(theme.background) // لون الخلفية الجديد
        }
    }
}

// MARK: - Subviews
extension DashboardView {
    
    /// كروت المبالغ الكلية (ديون وأرباح)
    private var mainFinancialCards: some View {
        VStack(spacing: 16) {
            // السطر الأول: الحالي مقابل المتوقع
            HStack(spacing: 12) {
                moneyCard(title: "Received", value: payments.totalReceived,
                          icon: "wallet.pass.fill", color: theme.success, prominent: true)
                moneyCard(title: "Earned", value: attendanceRecords.totalExpectedEarnings,
                          icon: "target", color: theme.accent, prominent: true)
            }

            HStack(spacing: 12) {
                moneyCard(title: "Still owed", value: students.totalGlobalDebt,
                          icon: "exclamationmark.triangle.fill", color: theme.danger, prominent: false)
                moneyCard(title: "Paid in advance", value: students.totalGlobalExtra,
                          icon: "plus.circle.fill", color: theme.info, prominent: false)
            }
        }
    }
    
    /// توزيع الساعات
    private var quickStatsSection: some View {
        VStack(alignment: .leading) {
            Text("Quick Stats")
                .font(.headline)
                .padding(.leading, 4)
                .foregroundStyle(theme.text) // للتأكد من اللون بالوضع الغامق
                .accessibilityAddTraits(.isHeader)
            
            VStack(spacing: 0) {
                statRow("Total Students", value: students.count.formatted(), icon: "person.2.fill")
                statDivider
                statRow("Total Sessions", value: sessions.count.formatted(), icon: "calendar")
                statDivider
                statRow("Total Hours", value: hours(\.totalHours), icon: "clock.fill")
                statDivider
                hoursSplit
                statDivider
                statRow("Total Subjects", value: subjects.count.formatted(), icon: "book.closed.fill")
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 4)
            .background(theme.surface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        }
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

    private func hours(_ kind: KeyPath<Student, Double>) -> String {
        "\(students.reduce(0) { $0 + $1[keyPath: kind] }.formatted())h"
    }
    
    /// Money received per payment method, as share bars (R3.1).
    @ViewBuilder
    private var receivedByMethodSection: some View {
        let totals = DashboardStats.receivedByMethod(payments, unrecordedName: String(localized: "Not recorded"))
        if !totals.isEmpty {
            let largest = totals.map(\.amount).max() ?? 1
            VStack(alignment: .leading, spacing: 14) {
                Text("Received by Method")
                    .font(.headline)
                    .accessibilityAddTraits(.isHeader)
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
            HStack(spacing: 8) {
                Image(systemName: total.systemImage)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(total.id == nil ? theme.secondaryText : theme.accent)
                    .frame(width: methodIconWidth)
                    .accessibilityHidden(true)
                Text(total.name)
                    .font(.subheadline)
                    .foregroundStyle(total.id == nil ? theme.secondaryText : theme.text)
                Spacer()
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
        let months = DashboardStats.monthlyEarnings(payments.map { (date: $0.date, amount: $0.amount) })
        let average = DashboardStats.averageEarnings(of: months)
        // 25% headroom above the tallest bar so the selected-month bubble fits.
        let maxAmount = Money.double(months.map(\.amount).max() ?? 0)
        let yAxisUpperBound = maxAmount == 0 ? 100 : maxAmount * 1.25

        return Group {
            if months.isEmpty {
                Text("No payments yet.")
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
                        .accessibilityLabel(month.month.formatted(.dateTime.month(.wide).year()))
                        .accessibilityValue(month.amount.formatted(currency: selectedCurrency))
                        .annotation(position: .top, overflowResolution: .init(x: .fit(to: .chart), y: .fit(to: .chart))) {
                            if selectedMonth == month.label {
                                selectedMonthBubble(amount: month.amount)
                            }
                        }
                    }

                    if let average, months.count > 1 {
                        RuleMark(y: .value("Average", Money.double(average)))
                            .lineStyle(StrokeStyle(lineWidth: 2, dash: [5]))
                            .foregroundStyle(theme.secondaryText)
                            .annotation(position: .top, alignment: .leading) {
                                Text("Avg \(average.formatted(currency: selectedCurrency))")
                                    .font(.caption2.bold())
                                    .foregroundStyle(theme.secondaryText)
                            }
                            .accessibilityLabel("Monthly average")
                            .accessibilityValue(average.formatted(currency: selectedCurrency))
                    }
                }
                .chartYScale(domain: 0...yAxisUpperBound)
                .chartYAxis { AxisMarks(position: .leading) }
                .chartXSelection(value: $selectedMonth)
                .frame(height: 250)
            }
        }
        .padding()
        .background(theme.surface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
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
        let stats = DashboardStats.sessionsPerSubject(sessions, noSubjectName: String(localized: "No subject"))
        let slices = subjectSlices(stats)

        return VStack(alignment: .leading, spacing: 10) {
            Text("Subjects Breakdown")
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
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
                subjectLegendRow(row, total: max(sessions.count, 1))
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
                .lineLimit(1)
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
    private func moneyCard(title: LocalizedStringKey, value: Decimal, icon: String, color: Color, prominent: Bool) -> some View {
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

            Text(value.formatted(currency: selectedCurrency))
                .font(.system(prominent ? .title : .title2, design: .rounded).weight(.bold))
                .foregroundStyle(prominent ? theme.text : (value == 0 ? theme.secondaryText : color))
                .lineLimit(1)
                .minimumScaleFactor(0.5)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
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
