import Foundation
import SwiftData

@Model
final class Category {
    var name: String

    // E ★3의 명시적 관계 선언 사용이 허용되면 다음 줄의 주석을 해제.
    // @Relationship(deleteRule: .nullify, inverse: \Subscription.category)
    var subscriptions: [Subscription] = []

    init(name: String) {
        self.name = name
    }
}

@Model
final class Subscription {
    var name: String
    var fee: Int
    var isYearly: Bool
    var firstPayment: Date
    var category: Category?

    init(
        name: String,
        fee: Int,
        isYearly: Bool,
        firstPayment: Date,
        category: Category? = nil
    ) {
        self.name = name
        self.fee = fee
        self.isYearly = isYearly
        self.firstPayment = firstPayment
        self.category = category
    }

    var monthlyFee: Double {
        isYearly ? Double(fee) / 12 : Double(fee)
    }

    func nextPaymentDate() -> Date {
        Self.paymentDate(from: firstPayment, isYearly: isYearly) ?? firstPayment
    }

    static func paymentDate(
        from firstPayment: Date,
        isYearly: Bool,
        onOrAfter date: Date = .now,
        includeFirst: Bool = false
    ) -> Date? {
        let calendar = Calendar.current
        let firstDay = calendar.startOfDay(for: firstPayment)
        let targetDay = calendar.startOfDay(for: date)
        let unit: Calendar.Component = isYearly ? .year : .month
        var count = includeFirst ? 0 : 1

        // 각 회차를 최초 결제일에서 계산해 2월을 지나도 원래 결제일을 유지한다.
        while let payment = calendar.date(byAdding: unit, value: count, to: firstDay) {
            if payment >= targetDay {
                return payment
            }
            count += 1
        }

        return nil
    }
}

struct Plan {
    let name: String
    let fee: Int
    var isYearly = false

    // 기존 프로젝트의 참고 가격
    static let presets = [
        Plan(name: "넷플릭스 · 광고형 스탠다드", fee: 7_000),
        Plan(name: "넷플릭스 · 스탠다드", fee: 13_500),
        Plan(name: "넷플릭스 · 프리미엄", fee: 17_000),
        Plan(name: "유튜브 프리미엄 라이트 · 웹", fee: 8_500),
        Plan(name: "유튜브 프리미엄 라이트 · 아이폰", fee: 10_900),
        Plan(name: "유튜브 프리미엄 · 웹", fee: 14_900),
        Plan(name: "유튜브 프리미엄 · 아이폰", fee: 19_500)
    ]
}
