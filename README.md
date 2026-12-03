# SubTrack — 구독 정리함

> iOS 모바일 프로그래밍 최종 프로젝트  
> 학번: 2022261009 | 이름: 김동우

---

## 앱 개요

**SubTrack**은 넷플릭스, 유튜브 프리미엄 등 반복 결제 구독 서비스를 한눈에 관리할 수 있는 iOS 앱입니다.  
결제일이 임박한 항목을 색상으로 강조하고, 월간·주간 캘린더로 일정을 시각화하며, 카테고리별 구독료 현황을 제공합니다.

---

## 시연 영상

- 링크: (업로드 후 추가)

---

## 개발 환경

| 항목 | 내용 |
|------|------|
| IDE | Xcode 16 |
| 언어 | Swift 5.10 |
| UI 프레임워크 | SwiftUI |
| 데이터 저장 | SwiftData |
| 최소 배포 타겟 | iOS 17.0 |

---

## 주요 기능

### 구독 탭
- 등록된 구독 목록을 **다음 결제일 순**으로 정렬
- 결제일 임박도를 **색상 도트**로 표시 (빨강: 지남, 주황: 3일 이내, 없음: 여유)
- 카테고리별 **필터** 메뉴
- 27개 실제 요금제 프리셋 선택 (넷플릭스, 유튜브 프리미엄, 티빙 등)
- 서비스명 입력 시 **자동 카테고리 분류**

### 일정 탭
- **월간 캘린더**: 연·월 탐색, 결제일에 색상 도트 표시
- **주간 캘린더**: 주 단위 탐색, 해당 주 결제 항목 목록
- 결제일이 없는 날은 목록에서 숨김

### 구독료 탭
- 월 구독료 합계 및 연간 예상액
- **카테고리별** 구독 개수 및 월 금액 현황

---

## 도전 과제 구현

### C1 ★1 — 색상으로 긴급도 표시
구독 목록 각 항목 앞에 8pt 원형 도트를 배치합니다.

| 상태 | 색상 |
|------|------|
| 결제일 지남 | 빨강 |
| 오늘 ~ 3일 이내 | 주황 |
| 여유 있음 | 없음 (투명) |

구현 위치: `ContentView.swift` — `urgencyColor(for:)`

---

### C2 ★2 — 카테고리 필터 + 주간 캘린더 토글
- 구독 탭 툴바에 `Menu`로 카테고리 필터 제공 (전체 / 영상 / 음악 / …)
- 일정 탭 상단 세그먼트 Picker로 월간 ↔ 주간 전환

구현 위치: `ContentView.swift` — `subscriptionTab` 툴바, `scheduleTab` Picker

---

### E2 ★2 — 도메인별 구독료 계산
- 월 결제는 그대로, 연 결제(`isYearly`)는 ÷12 환산하여 `monthlyFee` 산출
- 카테고리 모델과 `@Relationship`을 통해 `cat.subscriptions.reduce(monthlyFee)` 집계

구현 위치: `Subscription.swift` — `var monthlyFee: Double`  
`ContentView.swift` — `costTab`

---

### E3 ★3 — @Relationship 명시적 선언
Category ↔ Subscription 사이에 SwiftData `@Relationship`을 양방향으로 선언합니다.

```swift
// Subscription.swift — Category 모델
@Relationship(deleteRule: .nullify, inverse: \Subscription.category)
var subscriptions: [Subscription] = []
```

Category 삭제 시 연결된 Subscription의 `category`는 nil로 설정(`nullify`)됩니다.

구현 위치: `Subscription.swift` — `Category` 모델

---

## 파일 구조

```
StudyBuddyMini/
├── StudyBuddyMini.xcodeproj/
└── StudyBuddyMini/
    ├── StudyBuddyMiniApp.swift   # 앱 진입점, modelContainer 설정
    ├── Subscription.swift        # Category, Subscription 모델 + Plan 프리셋
    └── ContentView.swift         # 전체 UI (TabView, 3개 탭, Form, Sheet)
```

---

## 실행 방법

1. `StudyBuddyMini.xcodeproj`를 Xcode로 열기
2. 시뮬레이터 또는 실기기를 선택 후 ▶ 실행
3. 별도 설정 없이 바로 실행 가능 (외부 의존성 없음)

---

## 주요 구현 포인트

- **반복 결제일 계산**: `Subscription.paymentDate(from:isYearly:onOrAfter:)` 정적 함수.  
  `Calendar.date(byAdding:)` 로 첫 결제일 기준 N회차를 계산해 2월 말일 문제 없이 원래 결제일을 유지합니다.
- **자동 카테고리**: 서비스명 키워드 매칭으로 영상·음악·클라우드·AI·쇼핑·기타 자동 분류.  
  "유튜브 뮤직" 오분류 방지를 위해 음악 키워드를 영상보다 먼저 검사합니다.
- **코드 재사용**: 월간·주간 캘린더의 요일 헤더, 날짜 셀, 결제 섹션 목록을 공통 헬퍼(`weekdayHeader`, `calendarCell`, `paymentSections`)로 추출했습니다.
