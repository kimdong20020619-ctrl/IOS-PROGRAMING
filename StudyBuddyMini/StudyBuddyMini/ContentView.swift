import Foundation
import SwiftUI
import SwiftData

struct ContentView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.colorScheme) private var colorScheme
    @Query(sort: \Subscription.name) private var subscriptions: [Subscription]
    @Query(sort: \Category.name) private var categories: [Category]

    @State private var adding = false
    @State private var editing: Subscription?
    @State private var filterCategory: String? = nil
    @State private var showWeekly = false
    @State private var weekOffset = 0
    @State private var selectedYear = Calendar.current.component(.year, from: .now)
    @State private var selectedMonth = Calendar.current.component(.month, from: .now)

    private let calendar = Calendar.current
    private let slateBlue = Color(red: 41 / 255.0, green: 68 / 255.0, blue: 95 / 255.0)
    private let lightBlue = Color(red: 223 / 255.0, green: 234 / 255.0, blue: 243 / 255.0)

    private var accent: Color {
        colorScheme == .dark ? lightBlue : slateBlue
    }

    private var monthlyTotal: Double {
        subscriptions.reduce(0) { $0 + $1.monthlyFee }
    }

    private var selectedMonthStart: Date {
        calendar.date(from: DateComponents(year: selectedYear, month: selectedMonth, day: 1)) ?? .now
    }

    private var paymentDaysInMonth: [Date] {
        let start = selectedMonthStart
        guard let end = calendar.date(byAdding: DateComponents(month: 1, day: -1), to: start) else { return [] }
        var days = Set<Date>()
        for subscription in subscriptions {
            if let payDate = Subscription.paymentDate(
                from: subscription.firstPayment,
                isYearly: subscription.isYearly,
                onOrAfter: start,
                includeFirst: true
            ), payDate <= end {
                days.insert(payDate)
            }
        }
        return days.sorted()
    }

    private var calendarDays: [Date?] {
        let start = selectedMonthStart
        let weekday = calendar.component(.weekday, from: start)
        let leadingBlanks = (weekday + 5) % 7
        let daysInMonth = calendar.range(of: .day, in: .month, for: start)?.count ?? 30
        var days: [Date?] = Array(repeating: nil, count: leadingBlanks)
        for i in 0..<daysInMonth {
            days.append(calendar.date(byAdding: .day, value: i, to: start))
        }
        while days.count % 7 != 0 { days.append(nil) }
        return days
    }

    private var weekDays: [Date] {
        let today = calendar.startOfDay(for: .now)
        let weekday = calendar.component(.weekday, from: today)
        let daysSinceMonday = (weekday + 5) % 7
        let offset = weekOffset * 7 - daysSinceMonday
        return (0..<7).compactMap { calendar.date(byAdding: .day, value: offset + $0, to: today) }
    }

    private var paymentDaysInWeek: [Date] {
        weekDays.filter { day in
            subscriptions.contains { sub in
                Subscription.paymentDate(from: sub.firstPayment, isYearly: sub.isYearly,
                                         onOrAfter: day, includeFirst: true) == day
            }
        }
    }

    private func daysUntil(_ date: Date) -> Int {
        calendar.dateComponents([.day], from: calendar.startOfDay(for: .now), to: date).day ?? 0
    }

    private func urgencyColor(for date: Date) -> Color {
        let days = daysUntil(date)
        if days < 0 { return .red }
        if days <= 3 { return .orange }
        return .clear
    }

    private var weekdayHeader: some View {
        HStack(spacing: 0) {
            ForEach(["월","화","수","목","금","토","일"], id: \.self) { s in
                Text(s).font(.caption.weight(.semibold)).foregroundStyle(.secondary).frame(maxWidth: .infinity)
            }
        }
        .padding(.vertical, 6)
    }

    private func calendarCell(day: Date, hasPayment: Bool) -> some View {
        VStack(spacing: 2) {
            Text(day, format: .dateTime.day())
                .font(.subheadline)
                .fontWeight(calendar.isDateInToday(day) ? .bold : .regular)
                .foregroundStyle(calendar.isDateInToday(day) ? accent : .primary)
            Circle()
                .fill(hasPayment ? accent : Color.clear)
                .frame(width: 5, height: 5)
        }
        .frame(maxWidth: .infinity, minHeight: 40)
    }

    @ViewBuilder
    private func paymentSections(for days: [Date]) -> some View {
        ForEach(days, id: \.self) { day in
            Section {
                ForEach(subscriptions.filter {
                    Subscription.paymentDate(from: $0.firstPayment, isYearly: $0.isYearly,
                                             onOrAfter: day, includeFirst: true) == day
                }) { sub in
                    HStack {
                        Text(sub.name)
                        Spacer()
                        paymentStatus(for: day)
                    }
                }
            } header: {
                Text(day, format: .dateTime.month().day().weekday())
            }
        }
    }

    var body: some View {
        TabView {
            subscriptionTab
                .tabItem { Label("구독", systemImage: "list.bullet") }

            scheduleTab
                .tabItem { Label("일정", systemImage: "calendar") }

            costTab
                .tabItem { Label("구독료", systemImage: "chart.bar") }
        }
        .tint(accent)
    }

    private var subscriptionTab: some View {
        let sorted = subscriptions.sorted { $0.nextPaymentDate() < $1.nextPaymentDate() }
        let displayed = filterCategory == nil ? sorted : sorted.filter { $0.category?.name == filterCategory }
        let nearestDate = displayed.first?.nextPaymentDate()
        let availableCategories = Array(Set(subscriptions.compactMap { $0.category?.name })).sorted()

        return NavigationStack {
            List {
                if subscriptions.isEmpty {
                    VStack(spacing: 12) {
                        Image(systemName: "list.bullet")
                            .font(.largeTitle)
                            .foregroundStyle(accent)

                        Text("등록된 구독이 없어요")
                            .font(.headline)

                        Button("첫 구독 추가") { adding = true }
                            .buttonStyle(.borderedProminent)
                    }
                    .frame(maxWidth: .infinity)
                    .multilineTextAlignment(.center)
                    .padding(.vertical, 24)
                } else {
                    Section("결제 예정순") {
                        if displayed.isEmpty {
                            Text("해당 카테고리의 구독이 없어요")
                                .foregroundStyle(.secondary)
                        }
                        ForEach(displayed) { subscription in
                            let nextDate = subscription.nextPaymentDate()

                            Button {
                                editing = subscription
                            } label: {
                                HStack(alignment: .center, spacing: 10) {
                                    Circle()
                                        .fill(urgencyColor(for: nextDate))
                                        .frame(width: 8, height: 8)

                                    VStack(alignment: .leading, spacing: 4) {
                                        if nextDate == nearestDate {
                                            Text("가장 가까운 결제")
                                                .font(.caption.bold())
                                                .foregroundStyle(accent)
                                        }

                                        Text(subscription.name)
                                            .font(.headline)

                                        Text("\(subscription.isYearly ? "매년" : "매월") \(subscription.fee.formatted())원")
                                            .monospacedDigit()

                                        Text(nextDate, style: .date)
                                            .font(.footnote)
                                            .foregroundStyle(.secondary)
                                    }
                                    .foregroundStyle(.primary)
                                    .padding(.vertical, 4)
                                }
                            }
                        }
                        .onDelete { offsets in
                            for index in offsets {
                                context.delete(displayed[index])
                            }
                        }
                    }
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("SubTrack")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    HStack {
                        if !availableCategories.isEmpty {
                            Menu {
                                Button {
                                    filterCategory = nil
                                } label: {
                                    Label("전체", systemImage: filterCategory == nil ? "checkmark" : "")
                                }
                                ForEach(availableCategories, id: \.self) { cat in
                                    Button {
                                        filterCategory = cat
                                    } label: {
                                        Label(cat, systemImage: filterCategory == cat ? "checkmark" : "")
                                    }
                                }
                            } label: {
                                Image(systemName: filterCategory == nil
                                      ? "line.3.horizontal.decrease"
                                      : "line.3.horizontal.decrease.circle.fill")
                            }
                        }
                        if !subscriptions.isEmpty {
                            Button { adding = true } label: {
                                Label("구독 추가", systemImage: "plus")
                            }
                        }
                    }
                }
            }
            .sheet(isPresented: $adding) {
                SubscriptionForm()
            }
            .sheet(item: $editing) { subscription in
                SubscriptionForm(subscription: subscription)
            }
        }
    }

    private var scheduleTab: some View {
        let payDays = paymentDaysInMonth
        let calDays = calendarDays
        let weeks = stride(from: 0, to: calDays.count, by: 7).map {
            Array(calDays[$0..<min($0 + 7, calDays.count)])
        }
        let wDays = weekDays
        let wPayDays = paymentDaysInWeek

        return NavigationStack {
            List {
                Section {
                    Picker("보기", selection: $showWeekly) {
                        Text("월간").tag(false)
                        Text("주간").tag(true)
                    }
                    .pickerStyle(.segmented)
                }

                if showWeekly {
                    Section {
                        HStack {
                            Button { weekOffset -= 1 } label: { Image(systemName: "chevron.left") }
                            Spacer()
                            Button("이번 주") { weekOffset = 0 }
                            Spacer()
                            Button { weekOffset += 1 } label: { Image(systemName: "chevron.right") }
                        }
                        .buttonStyle(.borderless)
                    }

                    Section {
                        VStack(spacing: 0) {
                            weekdayHeader
                            HStack(spacing: 0) {
                                ForEach(wDays, id: \.self) { day in
                                    calendarCell(day: day, hasPayment: wPayDays.contains(day))
                                }
                            }
                        }
                    }

                    if wPayDays.isEmpty {
                        Section {
                            Text("이번 주 결제 일정이 없어요").foregroundStyle(.secondary)
                        }
                    } else {
                        paymentSections(for: wPayDays)
                    }
                } else {
                    Section {
                        HStack {
                            Button { moveMonth(by: -1) } label: { Image(systemName: "chevron.left") }
                            Spacer()
                            Text(String(format: "%d. %02d", selectedYear, selectedMonth)).font(.headline)
                            Spacer()
                            Button { moveMonth(by: 1) } label: { Image(systemName: "chevron.right") }
                        }
                        .buttonStyle(.borderless)
                    }

                    Section {
                        VStack(spacing: 0) {
                            weekdayHeader
                            ForEach(weeks.indices, id: \.self) { wi in
                                HStack(spacing: 0) {
                                    ForEach(0..<7, id: \.self) { di in
                                        if let day = weeks[wi][di] {
                                            calendarCell(day: day, hasPayment: payDays.contains(day))
                                        } else {
                                            Color.clear.frame(maxWidth: .infinity, minHeight: 40)
                                        }
                                    }
                                }
                            }
                        }
                    }

                    if payDays.isEmpty {
                        Section {
                            Text("\(selectedMonth)월 결제 일정이 없어요").foregroundStyle(.secondary)
                        }
                    } else {
                        paymentSections(for: payDays)
                    }
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("결제 일정")
        }
    }

    private func moveMonth(by amount: Int) {
        var m = selectedMonth + amount
        var y = selectedYear
        if m < 1 { m = 12; y -= 1 }
        else if m > 12 { m = 1; y += 1 }
        selectedMonth = m
        selectedYear = y
    }

    @ViewBuilder
    private func paymentStatus(for day: Date) -> some View {
        let difference = daysUntil(day)

        if difference < 0 {
            Text("예정일 지남").foregroundStyle(.red)
        } else if difference == 0 {
            Text("오늘 예정").foregroundStyle(.orange)
        } else if difference <= 3 {
            Text("\(difference)일 남음").foregroundStyle(.orange)
        }
    }

    private var costTab: some View {
        let activeCategories = categories.filter { !$0.subscriptions.isEmpty }

        return NavigationStack {
            List {
                Section {
                    VStack(spacing: 8) {
                        Text("월 구독료 합계")
                            .font(.subheadline.weight(.semibold))

                        Text("\(monthlyTotal, format: .number.precision(.fractionLength(0)))원")
                            .font(.largeTitle.bold())
                            .monospacedDigit()

                        Text("등록된 구독 \(subscriptions.count)개")
                            .font(.footnote)
                    }
                    .foregroundStyle(slateBlue)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 24)
                    .listRowBackground(lightBlue)
                }

                Section {
                    costRow("연간 예상액", amount: monthlyTotal * 12)
                }

                Section("분류별 현황") {
                    if activeCategories.isEmpty {
                        Text("구독을 추가하면 여기에 표시돼요.")
                            .foregroundStyle(.secondary)
                    }
                    ForEach(activeCategories) { cat in
                        let monthlySum = cat.subscriptions.reduce(0.0) { $0 + $1.monthlyFee }
                        LabeledContent(cat.name) {
                            VStack(alignment: .trailing, spacing: 2) {
                                Text("\(Int(monthlySum.rounded()))원/월")
                                    .monospacedDigit()
                                Text("\(cat.subscriptions.count)개")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("구독료")
        }
    }

    private func costRow(_ title: String, amount: Double) -> some View {
        LabeledContent(title) {
            Text("\(amount, format: .number.precision(.fractionLength(0)))원")
                .monospacedDigit()
        }
    }
}

private struct SubscriptionForm: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query private var categories: [Category]

    private let subscription: Subscription?

    @State private var selectedPlan = -1
    @State private var showingPlanPicker = false
    @State private var name: String
    @State private var feeText: String
    @State private var isYearly: Bool
    @State private var firstPayment: Date

    init(subscription: Subscription? = nil) {
        self.subscription = subscription
        _name = State(initialValue: subscription?.name ?? "")
        _feeText = State(initialValue: subscription.map { String($0.fee) } ?? "")
        _isYearly = State(initialValue: subscription?.isYearly ?? false)
        _firstPayment = State(initialValue: subscription?.firstPayment ?? .now)
    }

    private var cleanName: String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var body: some View {
        NavigationStack {
            Form {
                if subscription == nil {
                    Button { showingPlanPicker = true } label: {
                        LabeledContent("서비스 · 요금제") {
                            Text(selectedPlan >= 0 ? Plan.presets[selectedPlan].name : "선택")
                                .foregroundStyle(.secondary)
                        }
                    }
                    .foregroundStyle(.primary)
                }

                if selectedPlan == -1 {
                    TextField("직접 입력", text: $name)
                }

                LabeledContent(isYearly ? "연 결제 금액(원)" : "월 결제 금액(원)") {
                    TextField("금액", text: $feeText)
                        .keyboardType(.numberPad)
                        .multilineTextAlignment(.trailing)
                }

                if selectedPlan != -1 {
                    Text("참고 가격이에요. 실제 결제 금액에 맞게 수정할 수 있어요.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                if selectedPlan == -1 {
                    Picker("결제 주기", selection: $isYearly) {
                        Text("매월").tag(false)
                        Text("매년").tag(true)
                    }
                }

                DatePicker(
                    "최초 결제일",
                    selection: $firstPayment,
                    in: ...Date(),
                    displayedComponents: .date
                )

                if let next = Subscription.paymentDate(from: firstPayment, isYearly: isYearly) {
                    LabeledContent("다음 결제일") {
                        Text(next, style: .date)
                    }
                }
            }
            .navigationTitle(subscription == nil ? "구독 추가" : "구독 수정")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("취소") { dismiss() }
                }

                ToolbarItem(placement: .confirmationAction) {
                    Button("저장") { save() }
                        .disabled(cleanName.isEmpty || (Int(feeText) ?? -1) < 0)
                }
            }
            .sheet(isPresented: $showingPlanPicker) {
                PlanPickerSheet(currentSelection: selectedPlan) { index in
                    selectedPlan = index
                    if index >= 0 {
                        let plan = Plan.presets[index]
                        name = plan.name
                        feeText = String(plan.fee)
                        isYearly = plan.isYearly
                    } else {
                        name = ""
                        feeText = ""
                        isYearly = false
                    }
                }
            }
        }
    }

    private func save() {
        guard !cleanName.isEmpty, let fee = Int(feeText), fee >= 0 else { return }

        let resolvedCategoryName = selectedPlan >= 0
            ? Plan.presets[selectedPlan].category
            : Plan.autoCategory(for: cleanName)

        let category: Category
        if let existing = categories.first(where: { $0.name == resolvedCategoryName }) {
            category = existing
        } else {
            category = Category(name: resolvedCategoryName)
            context.insert(category)
        }

        if let subscription {
            subscription.name = cleanName
            subscription.fee = fee
            subscription.isYearly = isYearly
            subscription.firstPayment = firstPayment
            subscription.category = category
        } else {
            context.insert(Subscription(
                name: cleanName,
                fee: fee,
                isYearly: isYearly,
                firstPayment: firstPayment,
                category: category
            ))
        }

        dismiss()
    }
}

private struct PlanPickerSheet: View {
    let currentSelection: Int
    let onSelect: (Int) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var searchText = ""

    private var filteredGroups: [(service: String, indices: [Int])] {
        guard !searchText.isEmpty else { return Plan.groupedByService }
        let q = searchText.lowercased()
        return Plan.groupedByService.compactMap { group in
            let matched = group.indices.filter {
                group.service.lowercased().contains(q) ||
                Plan.presets[$0].planName.lowercased().contains(q)
            }
            return matched.isEmpty ? nil : (service: group.service, indices: matched)
        }
    }

    var body: some View {
        NavigationStack {
            List {
                Button {
                    onSelect(-1)
                    dismiss()
                } label: {
                    HStack {
                        Text("직접 입력")
                        Spacer()
                        if currentSelection == -1 {
                            Image(systemName: "checkmark").foregroundStyle(.tint)
                        }
                    }
                }
                .foregroundStyle(.primary)

                let groups = filteredGroups
                ForEach(groups.indices, id: \.self) { gi in
                    Section(groups[gi].service) {
                        ForEach(groups[gi].indices, id: \.self) { index in
                            Button {
                                onSelect(index)
                                dismiss()
                            } label: {
                                HStack {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(Plan.presets[index].planName)
                                        Text("\(Plan.presets[index].fee.formatted())원")
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    if currentSelection == index {
                                        Image(systemName: "checkmark").foregroundStyle(.tint)
                                    }
                                }
                            }
                            .foregroundStyle(.primary)
                        }
                    }
                }
            }
            .searchable(text: $searchText, prompt: "서비스 검색")
            .navigationTitle("요금제 선택")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("취소") { dismiss() }
                }
            }
        }
    }
}

#Preview {
    ContentView()
        .modelContainer(for: [Subscription.self, Category.self], inMemory: true)
}
