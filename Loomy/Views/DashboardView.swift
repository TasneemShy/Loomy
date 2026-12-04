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
                    
                    //  إحصائيات سريعة
                    quickStatsSection
                    
                    subjectDistributionChart
                }
                .padding()
            }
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
                heroCard(
                    title: "Current Total",
                    value: payments.totalReceived,
                    icon: "wallet.pass.fill",
                    color: theme.success
                )
                                            
                heroCard(
                    title: "Expected Total",
                    value: attendanceRecords.totalExpectedEarnings,
                    icon: "target",
                    color: theme.secondaryText
                )
            }
            
            HStack(spacing: 12) {
                // كرت الديون
                secondaryCard(
                    title: "Total Debt",
                    value: students.totalGlobalDebt,
                    icon: "exclamationmark.triangle.fill",
                    color: theme.danger
                )
                
                // كرت الدفع المسبق
                secondaryCard(
                    title: "Advance Paid",
                    value: students.totalGlobalExtra,
                    icon: "plus.circle.fill",
                    color: theme.info
                )
            }
        }
    }
    
    /// توزيع الساعات
    private var hoursBreakdownSection: some View {
        VStack(alignment: .leading) {
            HStack(spacing: 15) {
                hourStatBox(title: "Offline", hours: students.reduce(0) { $0 + $1.offlineHours }, icon: "house.fill", color: theme.offline)
                Divider()
                hourStatBox(title: "Online", hours: students.reduce(0) { $0 + $1.onlineHours }, icon: "globe", color: theme.online)
            }
        }
    }
    
    private var quickStatsSection: some View {
        VStack(alignment: .leading) {
            Text("Quick Stats")
                .font(.headline)
                .padding(.leading, 4)
                .foregroundStyle(theme.text) // للتأكد من اللون بالوضع الغامق
            
            VStack(spacing: 0) {
                // 1. إجمالي الطلاب
                statRow(title: "Total Students", value: "\(students.count)", icon: "person.2.fill")
                Divider().padding(.leading, 44)
                    
                // 2. إجمالي الحصص
                statRow(title: "Total Sessions", value: "\(sessions.count)", icon: "calendar")
                Divider().padding(.leading, 44)
                
                // 3.1. إجمالي الساعات الكلية
                let totalHours = students.reduce(0) { $0 + $1.totalHours }
                statRow(title: "Total Hours", value: "\(totalHours.formatted())h", icon: "clock.fill")
                Divider().padding(.leading, 44)
                
                // 3.2. تفاصيل الساعات (Online vs Offline)
                hoursBreakdownSection
                Divider().padding(.leading, 44)

                // 4. إجمالي المواد
                statRow(title: "Total Subjects", value: "\(subjects.count)", icon: "book.closed.fill")
            }
            .background(theme.surface) // التعديل الصح: لون الخلفية مش النص
            .cornerRadius(12)
        }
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
        .background(theme.surface)
        .cornerRadius(16)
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
        let colors = subjectColors(count: stats.count)

        return VStack(alignment: .leading, spacing: 10) {
            Text("Subjects Breakdown")
                .font(.headline)
                .padding(.bottom, 5)

            if stats.isEmpty {
                Text("No sessions yet.")
                    .foregroundStyle(theme.secondaryText)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding()
            } else {
                // Side by side when it fits; ring above the legend at large text sizes.
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 25) {
                        subjectLegend(stats, colors: colors)
                        Spacer(minLength: 0)
                        subjectRing(stats, colors: colors)
                    }
                    VStack(alignment: .leading, spacing: 16) {
                        subjectRing(stats, colors: colors)
                            .frame(maxWidth: .infinity)
                        subjectLegend(stats, colors: colors)
                    }
                }
            }
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(theme.surface)
        .cornerRadius(16)
    }

    /// Legend: the name and count carry the meaning, the dot only links it to the ring.
    private func subjectLegend(_ stats: [SubjectSessionCount], colors: [Color]) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            ForEach(Array(stats.enumerated()), id: \.element.id) { index, stat in
                HStack(spacing: 8) {
                    Circle()
                        .fill(colors[index])
                        .frame(width: 12, height: 12)
                        .accessibilityHidden(true)

                    Text(stat.name)
                        .font(.subheadline.bold())

                    Text("(\(stat.count))")
                        .font(.subheadline)
                        .foregroundStyle(theme.secondaryText)
                        .accessibilityLabel("\(stat.count) sessions")
                }
                .accessibilityElement(children: .combine)
            }
        }
        .fixedSize(horizontal: true, vertical: false)
    }

    private func subjectRing(_ stats: [SubjectSessionCount], colors: [Color]) -> some View {
        Chart(Array(stats.enumerated()), id: \.element.id) { index, stat in
            SectorMark(
                angle: .value("Sessions", stat.count),
                innerRadius: .ratio(0.6),
                angularInset: 1.5
            )
            .cornerRadius(4)
            .foregroundStyle(colors[index])
        }
        .frame(width: 160, height: 160)
        // The legend next to it already reads out every subject and count.
        .accessibilityHidden(true)
    }

    /// Distinct theme colors for the ring, in order; repeats only after every one is used.
    private func subjectColors(count: Int) -> [Color] {
        // solo is left out: in some palettes it is too close to the accent to tell apart.
        let palette = [theme.accent, theme.school, theme.info, theme.university, theme.group,
                       theme.online, theme.success, theme.offline, theme.danger]
        return (0..<count).map { palette[$0 % palette.count] }
    }
}

// MARK: - Helper Components
extension DashboardView {
    // الكرت الضخم للأرقام الرئيسية
    private func heroCard(title: String, value: Decimal, icon: String, color: Color) -> some View {
        VStack(alignment: .center, spacing: 8) {
            // تم ربط العملة هنا 👇
            Text(value.formatted(currency: selectedCurrency))
                .font(.system(size: 32, weight: .black, design: .rounded))
                .minimumScaleFactor(0.5)
            
            HStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.title2)
                    .foregroundStyle(color)
                
                Text(title)
                    .font(.caption)
                    .fontWeight(.bold)
                    .foregroundStyle(theme.secondaryText) // استخدام اللون المخصص
                    .textCase(.uppercase)
            }
        }
        .padding(.vertical, 25)
        .frame(maxWidth: .infinity)
        .background(theme.surface) // لون الكروت
        .cornerRadius(24)
        .shadow(color: color.opacity(0.1), radius: 10, x: 0, y: 5)
    }
    
    // الكرت الصغير للمعلومات الجانبية
    private func secondaryCard(title: String, value: Decimal, icon: String, color: Color) -> some View {
        VStack(spacing: 10) {
            HStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.caption)
                    .foregroundStyle(color)
                
                Text(title)
                    .font(.caption)
                    .fontWeight(.medium)
                    .foregroundStyle(theme.secondaryText) // استخدام اللون المخصص
            }
            
            // تم ربط العملة هنا 👇
            Text(value.formatted(currency: selectedCurrency))
                .font(.system(.title2, design: .rounded))
                .fontWeight(.bold)
                .foregroundStyle(color)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 18)
        .background(theme.surface) // لون الكروت
        .cornerRadius(16)
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(color.opacity(0.15), lineWidth: 1)
        )
    }
    
    private func hourStatBox(title: String, hours: Double, icon: String, color: Color) -> some View {
        HStack(spacing: 8) {
            Image(systemName: icon)
                .font(.caption)
                .foregroundStyle(color)
                .frame(width: 20)
            
            Text(title)
                .font(.caption)
                .fontWeight(.medium)
                .foregroundStyle(theme.secondaryText) // استخدام اللون المخصص
            
            Spacer()
            
            HStack(alignment: .lastTextBaseline, spacing: 2) {
                Text("\(hours.formatted())")
                    .font(.subheadline)
                    .fontWeight(.bold)
                    .foregroundStyle(color)
                
                Text("hrs")
                    .font(.caption2)
                    .foregroundStyle(theme.secondaryText) // استخدام اللون المخصص
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 14)
        .frame(maxWidth: .infinity)
        .background(theme.surface) // التعديل الصح: خلفية مش نص
        .cornerRadius(12)
    }
    
    private func statRow(title: String, value: String, icon: String) -> some View {
        HStack {
            Image(systemName: icon)
                .frame(width: 24)
                .foregroundStyle(theme.secondaryText) // استخدام اللون المخصص
            Text(title)
            Spacer()
            Text(value)
                .bold()
        }
        .padding()
    }
}
