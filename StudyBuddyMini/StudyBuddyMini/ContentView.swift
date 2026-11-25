import Foundation
import SwiftUI
import SwiftData

struct ContentView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.colorScheme) private var colorScheme
    @Query(sort: \Subscription.name) private var subscriptions: [Subscription]

    @State private var adding = false
    @State private var editing: Subscription?
    @State private var weekOffset = 0
    @State private var selectedDay: Date?

    private let calendar = Calendar.current
    private let slateBlue = Color(red: 41 / 255.0, green: 68 / 255.0, blue: 95 / 255.0)
    private let lightBlue = Color(red: 223 / 255.0, green: 234 / 255.0, blue: 243 / 255.0)

    private var accent: Color {
        colorScheme == .dark ? lightBlue : slateBlue
    }

    private var monthlyTotal: Double {
        subscriptions.reduce(0) { $0 + $1.monthlyFee }
    }

    private var weekDays: [Date] {
        let today = calendar.startOfDay(for: .now)
        let weekday = calendar.component(.weekday, from: today)
        let daysSinceMonday = (weekday + 5) % 7
        let offset = weekOffset * 7 - daysSinceMonday

        return (0..<7).compactMap { day in
            calendar.date(byAdding: .day, value: offset + day, to: today)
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
        let sorted = subscriptions.sorted {
            $0.nextPaymentDate() < $1.nextPaymentDate()
        }
        let nearestDate = sorted.first?.nextPaymentDate()

        return NavigationStack {
            List {
                if sorted.isEmpty {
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
                        ForEach(sorted) { subscription in
                            let nextDate = subscription.nextPaymentDate()

                            Button {
                                editing = subscription
                            } label: {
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
                        .onDelete { offsets in
                            for index in offsets {
                                context.delete(sorted[index])
                            }
                        }
                    }
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("SubTrack")
            .toolbar {
                if !sorted.isEmpty {
                    Button {
                        adding = true
                    } label: {
                        Label("구독 추가", systemImage: "plus")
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
        let days = weekDays
        let visibleDays = days.filter { selectedDay == nil || $0 == selectedDay }

        return NavigationStack {
            List {
                Section {
                    HStack {
                        Button {
                            moveWeek(by: -1)
                        } label: {
                            Label("이전 주", systemImage: "chevron.left")
                                .labelStyle(.iconOnly)
                        }

                        Spacer()

                        Button("이번 주") {
                            weekOffset = 0
                            selectedDay = nil
                        }

                        Spacer()

                        Button {
                            moveWeek(by: 1)
                        } label: {
                            Label("다음 주", systemImage: "chevron.right")
                                .labelStyle(.iconOnly)
                        }
                    }
                    .buttonStyle(.borderless)

                    HStack(spacing: 4) {
                        ForEach(days, id: \.self) { day in
                            Button {
                                selectedDay = selectedDay == day ? nil : day
                            } label: {
                                VStack(spacing: 4) {
                                    Text(day, format: .dateTime.weekday(.narrow))
                                        .font(.caption)

                                    Text(day, format: .dateTime.day())
                                        .font(.subheadline.weight(.semibold))
                                }
                                .frame(maxWidth: .infinity, minHeight: 44)
                                .foregroundStyle(selectedDay == day ? accent : Color.primary)
                                .background(
                                    selectedDay == day ? accent.opacity(0.14) : Color.clear,
                                    in: RoundedRectangle(cornerRadius: 8)
                                )
                            }
                        }
                    }
                    .buttonStyle(.borderless)

                    if selectedDay != nil {
                        Button("주 전체 보기") { selectedDay = nil }
                    }
                }

                ForEach(visibleDays, id: \.self) { day in
                    let payments = subscriptions.filter { subscription in
                        Subscription.paymentDate(
                            from: subscription.firstPayment,
                            isYearly: subscription.isYearly,
                            onOrAfter: day,
                            includeFirst: true
                        ) == day
                    }

                    Section {
                        if payments.isEmpty {
                            Text("결제 일정 없음")
                                .foregroundStyle(.secondary)
                        }

                        ForEach(payments) { subscription in
                            HStack {
                                Text(subscription.name)
                                Spacer()
                                paymentStatus(for: day)
                            }
                        }
                    } header: {
                        Text(day, format: .dateTime.month().day().weekday())
                    }
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("주간 결제 일정")
        }
    }

    private func moveWeek(by amount: Int) {
        weekOffset += amount
        selectedDay = nil
    }

    @ViewBuilder
    private func paymentStatus(for day: Date) -> some View {
        let today = calendar.startOfDay(for: .now)
        let difference = calendar.dateComponents([.day], from: today, to: day).day ?? 0

        if difference < 0 {
            Text("예정일 지남").foregroundStyle(.red)
        } else if difference == 0 {
            Text("오늘 예정").foregroundStyle(.orange)
        } else if difference <= 3 {
            Text("\(difference)일 남음").foregroundStyle(.orange)
        }
    }

    private var costTab: some View {
        let grouped = Dictionary(grouping: subscriptions) {
            $0.category?.name ?? "미분류"
        }

        return NavigationStack {
            List {
                Section {
                    VStack(spacing: 8) {
                        Text("월평균 구독료")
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

                Section("분류별 월평균") {
                    if grouped.isEmpty {
                        Text("구독을 추가하면 여기에 표시돼요.")
                            .foregroundStyle(.secondary)
                    }

                    ForEach(grouped.keys.sorted(), id: \.self) { name in
                        let total = (grouped[name] ?? []).reduce(0) { $0 + $1.monthlyFee }
                        costRow(name, amount: total)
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
    private let categoryNames = ["기타", "영상", "음악", "쇼핑", "클라우드", "AI"]

    @State private var selectedPlan = -1
    @State private var name: String
    @State private var feeText: String
    @State private var isYearly: Bool
    @State private var firstPayment: Date
    @State private var categoryName: String

    init(subscription: Subscription? = nil) {
        self.subscription = subscription
        _name = State(initialValue: subscription?.name ?? "")
        _feeText = State(initialValue: subscription.map { String($0.fee) } ?? "")
        _isYearly = State(initialValue: subscription?.isYearly ?? false)
        _firstPayment = State(initialValue: subscription?.firstPayment ?? .now)
        _categoryName = State(initialValue: subscription?.category?.name ?? "기타")
    }

    private var cleanName: String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var body: some View {
        NavigationStack {
            Form {
                if subscription == nil {
                    Picker("서비스 · 요금제", selection: $selectedPlan) {
                        Text("직접 입력").tag(-1)

                        ForEach(Plan.presets.indices, id: \.self) { index in
                            Text(Plan.presets[index].name).tag(index)
                        }
                    }
                    .onChange(of: selectedPlan) { _, index in
                        if index == -1 {
                            name = ""
                            feeText = ""
                            isYearly = false
                            categoryName = "기타"
                        } else {
                            let plan = Plan.presets[index]
                            name = plan.name
                            feeText = String(plan.fee)
                            isYearly = plan.isYearly
                            categoryName = "영상"
                        }
                    }
                }

                if selectedPlan == -1 {
                    TextField("서비스명", text: $name)

                    Picker("결제 주기", selection: $isYearly) {
                        Text("매월").tag(false)
                        Text("매년").tag(true)
                    }

                    Picker("분류", selection: $categoryName) {
                        ForEach(categoryNames, id: \.self) { category in
                            Text(category).tag(category)
                        }
                    }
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
        }
    }

    private func save() {
        guard !cleanName.isEmpty, let fee = Int(feeText), fee >= 0 else { return }

        let category: Category
        if let existing = categories.first(where: { $0.name == categoryName }) {
            category = existing
        } else {
            category = Category(name: categoryName)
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

#Preview {
    ContentView()
        .modelContainer(for: [Subscription.self, Category.self], inMemory: true)
}
