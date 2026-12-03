import Foundation
import SwiftData

@Model
final class Category {
    var name: String

    @Relationship(deleteRule: .nullify, inverse: \Subscription.category)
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
    let service: String
    let planName: String
    let fee: Int
    var isYearly = false
    var category: String = "영상"

    var name: String { "\(service) · \(planName)" }

    static let presets: [Plan] = [
        // 영상
        Plan(service: "넷플릭스",       planName: "광고형 스탠다드",  fee: 5_500),
        Plan(service: "넷플릭스",       planName: "스탠다드",        fee: 13_500),
        Plan(service: "넷플릭스",       planName: "프리미엄",        fee: 17_000),
        Plan(service: "유튜브 프리미엄", planName: "라이트 · 웹",    fee: 8_500),
        Plan(service: "유튜브 프리미엄", planName: "라이트 · 앱",    fee: 10_900),
        Plan(service: "유튜브 프리미엄", planName: "개인 · 웹",      fee: 14_900),
        Plan(service: "유튜브 프리미엄", planName: "개인 · 앱",      fee: 19_500),
        Plan(service: "티빙",           planName: "광고형",          fee: 5_500),
        Plan(service: "티빙",           planName: "베이직",          fee: 9_900),
        Plan(service: "티빙",           planName: "스탠다드",        fee: 13_900),
        Plan(service: "티빙",           planName: "프리미엄",        fee: 17_900),
        Plan(service: "왓챠",           planName: "베이직",          fee: 7_900),
        Plan(service: "왓챠",           planName: "스탠다드",        fee: 12_900),
        // 음악
        Plan(service: "멜론",           planName: "스트리밍 클럽",   fee: 10_900,  category: "음악"),
        Plan(service: "스포티파이",      planName: "개인",            fee: 10_900,  category: "음악"),
        Plan(service: "플로",           planName: "스트리밍",         fee: 10_900,  category: "음악"),
        // 클라우드
        Plan(service: "iCloud+",        planName: "50GB",            fee: 1_100,   category: "클라우드"),
        Plan(service: "iCloud+",        planName: "200GB",           fee: 3_300,   category: "클라우드"),
        Plan(service: "iCloud+",        planName: "2TB",             fee: 11_100,  category: "클라우드"),
        Plan(service: "Google One",     planName: "100GB",           fee: 2_900,   category: "클라우드"),
        Plan(service: "Google One",     planName: "200GB",           fee: 4_300,   category: "클라우드"),
        // AI
        Plan(service: "ChatGPT",        planName: "Plus",            fee: 25_000,  category: "AI"),
        Plan(service: "Claude",         planName: "Pro",             fee: 25_000,  category: "AI"),
        Plan(service: "Cursor",         planName: "Pro",             fee: 27_000,  category: "AI"),
        // 쇼핑
        Plan(service: "쿠팡 로켓와우",   planName: "월간",            fee: 7_890,   category: "쇼핑"),
        Plan(service: "네이버 플러스",   planName: "멤버십",           fee: 4_900,   category: "쇼핑"),
    ]

    private static let serviceOrder = [
        "넷플릭스", "유튜브 프리미엄", "티빙", "왓챠",
        "멜론", "스포티파이", "플로",
        "iCloud+", "Google One",
        "ChatGPT", "Claude", "Cursor",
        "쿠팡 로켓와우", "네이버 플러스",
    ]

    static var groupedByService: [(service: String, indices: [Int])] {
        serviceOrder.compactMap { service in
            let indices = presets.indices.filter { presets[$0].service == service }
            return indices.isEmpty ? nil : (service: service, indices: indices)
        }
    }

    static func autoCategory(for name: String) -> String {
        let lower = name.lowercased()
        let rules: [(keywords: [String], category: String)] = [
            (["멜론", "melon", "스포티파이", "spotify", "벅스", "bugs", "플로", "flo",
              "지니", "genie", "유튜브 뮤직"], "음악"),
            (["넷플", "netflix", "티빙", "tving", "왓챠", "watcha", "웨이브", "wavve",
              "디즈니", "쿠팡플레이", "애플tv", "apple tv", "유튜브 프리미엄"], "영상"),
            (["icloud", "구글 원", "google one", "드롭박스", "dropbox",
              "원드라이브", "onedrive"], "클라우드"),
            (["claude", "chatgpt", "챗gpt", "gpt", "copilot", "gemini",
              "cursor", "perplexity", "노션 ai"], "AI"),
            (["쿠팡", "네이버 플러스", "11번가", "아마존", "amazon"], "쇼핑"),
        ]
        return rules.first { $0.keywords.contains(where: { lower.contains($0) }) }?.category ?? "기타"
    }
}
