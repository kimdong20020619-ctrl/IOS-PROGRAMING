# SubTrack 구독 정리함

> iOS 모바일 프로그래밍 최종 프로젝트  
> 학번: 2022261009 | 이름: 김동우

---

## 앱 개요

**SubTrack**은 넷플릭스, 유튜브 프리미엄 등 반복 결제 구독 서비스를 한눈에 관리할 수 있는 iOS 앱입니다.  
결제일이 임박한 항목을 색상으로 강조하고, 월간과 주간 캘린더로 일정을 시각화하며, 카테고리별 구독료 현황을 제공합니다.

계약서 콘셉트에 적었던 결제 전 미리 알림, 무료체험 종료일 관리, 결제 경로 차액 비교, 중복 구독 정리는 이번 구현에 포함하지 못했습니다.

---

## 시연 영상

- LMS 제출 파일: `SubTrack_시연영상_2022261009_김동우.mp4` (31초)

---

## 개발 환경

| 항목 | 내용 |
|------|------|
| IDE | Xcode 26.6 |
| 언어 | Swift (언어 모드 5, `SWIFT_VERSION = 5.0`) |
| UI 프레임워크 | SwiftUI |
| 데이터 저장 | SwiftData |
| 최소 배포 타겟 | iOS 17.0 |

---

## 주요 기능

### 구독 탭
- 구독이 없을 때는 '첫 구독 추가' 버튼, 구독이 있으면 툴바의 + 버튼으로 추가, 항목을 눌러 수정, 밀어서 삭제 (SwiftData CRUD)
- 등록된 구독 목록을 **다음 결제일순**으로 정렬
- 결제일 임박도를 **색상 도트**로 표시 (주황: 3일 이내, 없음: 여유)
- 카테고리별 **필터** 메뉴
- 26개 실제 요금제 프리셋 선택 (넷플릭스, 유튜브 프리미엄, 티빙 등)
- 서비스명 입력 시 **자동 카테고리 분류**

### 일정 탭
- **월간 캘린더**: 연도와 월 탐색, 결제일에 색상 도트 표시
- **주간 캘린더**: 주 단위 탐색, 해당 주 결제 항목 목록
- 결제일이 없는 날은 목록에서 숨김

### 구독료 탭
- 월 구독료 합계 및 연간 예상액
- **카테고리별** 구독 개수 및 월 금액 현황

---

## 도전 과제 구현

### C1 (난이도 1) 색상으로 긴급도 표시
구독 목록 각 항목 앞에 8pt 원형 도트를 배치합니다.

| 상태 | 색상 |
|------|------|
| 오늘 ~ 3일 이내 | 주황 |
| 여유 있음 | 없음 (투명) |

`urgencyColor(for:)`에는 남은 날이 0보다 작으면 빨강을 반환하는 분기도 있습니다. 하지만 목록은 `nextPaymentDate()`로 오늘 이후의 다음 결제일만 넘기기 때문에 현재 빨간 점은 나오지 않습니다. 지난 예정일 표시는 발표자료에 개선할 점으로 정리했습니다.

목록의 점은 오늘과 1~3일 남은 날을 같은 주황으로 표시하므로, 오늘과 내일을 색으로 나누지는 않습니다. 일정 탭의 결제 목록은 `paymentStatus(for:)`로 '예정일 지남'(빨강), '오늘 예정', 'N일 남음'(1~3일 남았을 때) 문구를 따로 표시합니다.

구현 위치: `ContentView.swift`의 `urgencyColor(for:)`, `paymentStatus(for:)`

---

### C2 (난이도 2) 결제일순 정렬과 필터, 주간 캘린더 보기
- 구독 탭 목록을 다음 결제일순으로 정렬하고, 필터를 걸어도 정렬 순서를 유지
- 구독 탭 툴바에 `Menu`로 카테고리 필터 제공 (전체, 영상, 음악 등)
- 일정 탭 상단 세그먼트 Picker로 월간과 주간 전환

구현 위치: `ContentView.swift`의 `subscriptionTab`(정렬과 필터 150~151행, 툴바 `Menu`)과 `scheduleTab` Picker

---

### E2 (난이도 2) 도메인별 구독료 계산
- 월 결제는 그대로, 연 결제(`isYearly`)는 ÷12 환산하여 `monthlyFee` 산출
- 카테고리 모델과 `@Relationship`을 통해 카테고리별로 `cat.subscriptions.reduce(0.0) { $0 + $1.monthlyFee }` 집계

구현 위치: `Subscription.swift`의 `var monthlyFee: Double`  
`ContentView.swift`의 `costTab`

---

### E3 (난이도 3) @Relationship 명시적 선언
Category 쪽에 SwiftData `@Relationship`을 선언하고 `inverse`로 Subscription의 `category`를 지정해 두 모델을 양방향으로 연결합니다.

```swift
// Subscription.swift의 Category 모델
@Relationship(deleteRule: .nullify, inverse: \Subscription.category)
var subscriptions: [Subscription] = []
```

Category 삭제 시 연결된 Subscription의 `category`는 nil로 설정(`nullify`)됩니다. 현재 화면에는 카테고리를 삭제하는 기능이 없어 이 규칙은 모델 수준에서 정해 둔 것입니다.

요약 대시보드: 구독료 탭(`costTab`)이 관계로 연결된 `cat.subscriptions`를 이용해 카테고리별 구독 개수와 월 금액을 집계합니다.

구현 위치: `Subscription.swift`의 `Category` 모델

---

## 파일 구조

```
StudyBuddyMini/
├── README.md
├── StudyBuddyMini.xcodeproj/
└── StudyBuddyMini/
    ├── StudyBuddyMiniApp.swift   # 앱 진입점, modelContainer 설정
    ├── Subscription.swift        # Category, Subscription 모델 + Plan 프리셋
    └── ContentView.swift         # 전체 UI (TabView, 3개 탭, Form, Sheet)
```

---

## 실행 방법

1. `StudyBuddyMini.xcodeproj`를 Xcode로 열기
2. 시뮬레이터를 선택 후 실행(Run)
3. 외부 라이브러리 의존성이 없어 시뮬레이터에서는 별도 설정 없이 실행 가능 (실기기는 Signing & Capabilities에서 본인 개발팀 지정 필요)

---

## 주요 구현 포인트

- **반복 결제일 계산**: `Subscription.paymentDate(from:isYearly:onOrAfter:includeFirst:)` 정적 함수.  
  `Calendar.date(byAdding:)` 로 첫 결제일 기준 N회차를 계산해 2월 말일 문제 없이 원래 결제일을 유지합니다.
- **자동 카테고리**: 서비스명 키워드 매칭으로 영상, 음악, 클라우드, AI, 쇼핑, 기타로 자동 분류.  
  음악, 영상, 클라우드, AI, 쇼핑 순서로 검사해 처음 맞는 카테고리를 쓰고, 맞는 키워드가 없으면 '기타'로 분류합니다.
- **코드 재사용**: 월간과 주간 캘린더의 요일 헤더, 날짜 셀, 결제 섹션 목록을 공통 헬퍼(`weekdayHeader`, `calendarCell`, `paymentSections`)로 추출했습니다.

---

## AI 어시스턴트 사용 기록

- 사용 도구: Claude (Sonnet 4.6, 앱 구현과 README 작성), Claude Code (제출 준비)
- 사용 방식: 주제와 기능은 직접 정했고, 수업에서 배운 내용을 바탕으로 어떤 코드를 쓸지 AI와 대화하며 구현했습니다. 이후 AI로 코드를 최적화했고, 수정이 필요한 부분은 제가 의견을 내서 고쳤습니다.

| 단계 | 질문 | 받은 코드 | 직접 수정한 부분 |
|---|---|---|---|
| 주제와 기능 선정 | AI 사용 안 함 | 없음 | 구독 정리함 주제, 탭 3개(구독, 일정, 구독료), 도전과제 C1, C2, E2, E3를 직접 선정 |
| 구현 방법 | 수업에서 배운 SwiftUI와 SwiftData로 각 기능을 어떻게 구현할지 | `@Model`, `@Query`, `TabView`, `@Relationship` 등을 쓰는 방법과 예시 코드 | 수업 내용에 맞춰 사용할 코드를 골라 기능별로 적용 |
| 코드 최적화 | 작성한 코드를 정리하고 개선하는 방법 | 중복을 줄이고 정리한 코드 | 결과를 확인하고 반영할 부분을 직접 선택 |
| 수정 | 의도와 다르게 동작하는 부분 | 수정 코드 | 문제와 원하는 동작을 제가 설명해 수정 방향을 정함 |
| 제출 준비 | README 작성과 점검, 녹화 영상의 구간 자르기와 자막 편집, 발표자료 초안 제작 | 코드 변경 없음 | 시뮬레이터 시연 영상 직접 녹화와 편집 방향 결정, 발표자료 디자인 템플릿 선택과 디자인 기준 결정, 초안 반려와 재작성 지시, 계약서 기준 오류 직접 발견, 다른 AI 2개로 교차 검증을 지시하고 지적마다 반영 여부 결정, PowerPoint에서 7장과 12장 직접 수정, 영상 재생 방식 결정과 실제 쇼 확인, 최종본 확정 |
