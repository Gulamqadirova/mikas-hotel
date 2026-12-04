# Hotel booking: barcha UML va arxitektura diagrammalari (Mermaid)

P03 dan P13 gacha va Flutter UI. Har bir diagramma sarlavhasida u qaysi practice ga tegishli ekani yozilgan. Eski diagrammalar (masalan P03-P04 dagi R6 yoki P12b dagi ikki fazali commit) o'sha bosqichdagi holatni ko'rsatadi; loyihaning yakuniy holati oxirgi "Yakuniy arxitektura" bo'limida.

## 1. Use cases (P03)
```mermaid
flowchart LR
    Guest(["Guest"])
    Reception(["Receptionist"])
    subgraph App["Hotel booking app"]
        UC1(["Search free rooms"])
        UC2(["Book a room"])
        UC3(["View a booking"])
        UC4(["Cancel a booking"])
    end
    Guest --- UC1 & UC2 & UC3 & UC4
    Reception --- UC1 & UC2 & UC3 & UC4
```
2 aktor tashqarida, 4 maqsad ichkarida, 8 chiziq.

## 2. Classes (P03)
```mermaid
classDiagram
    class BookingService {
        rooms
        FindFreeRooms(stay)
        Reserve(guest, room, stay)
        Cancel(id)
    }
    class ReservationStore {
        rows
        HasOverlap(room, stay)
        Save(reservation)
        Find(id)
        CountConfirmed(room, stay)
    }
    class EmailSender {
        Sent
        SendConfirmation(reservation)
    }
    class ReservationStatus {
        <<enumeration>>
        Confirmed
        Cancelled
    }
    class Guest {
        Name  Email
    }
    class Reservation {
        Id
        Status
        Blocks(room, stay)
        Cancel()
    }
    class Room {
        Number  Type
    }
    class DateRange {
        CheckIn
        CheckOut
        IsValid()
        Overlaps(other)
    }
    BookingService ..> ReservationStore : uses
    BookingService ..> EmailSender : uses
    Guest "1" --> "0..*" Reservation : makes
    Room "1" <-- "0..*" Reservation : reserves
    ReservationStore "1" o-- "0..*" Reservation : keeps
    Reservation *-- "1" DateRange : owns stay dates
    Reservation --> ReservationStatus
```

## 3. Sequence — book (P03)
```mermaid
sequenceDiagram
    actor Maya
    participant BookingService
    participant ReservationStore
    participant EmailSender
    Maya->>BookingService: 1. Reserve(Maya, R7, 12–14 Nov)
    BookingService->>ReservationStore: 2. HasOverlap(R7, 12–14 Nov)
    ReservationStore-->>BookingService: 3. false (no booking shares a night)
    BookingService->>ReservationStore: 4. Save(R101, Confirmed)
    BookingService->>EmailSender: 5. SendConfirmation(R101)
    BookingService-->>Maya: 6. Accepted R101
```

## 4. Sequence — cancel (P03)
```mermaid
sequenceDiagram
    actor Maya
    participant BookingService
    participant ReservationStore
    participant R101
    Maya->>BookingService: 1. Cancel("R101")
    BookingService->>ReservationStore: 2. Find("R101")
    ReservationStore-->>BookingService: 3. R101
    BookingService->>R101: 4. Cancel()
    R101-->>BookingService: 5. true (now Cancelled)
    BookingService-->>Maya: 6. true
```
R101 o'chirilmaydi: Cancelled holatida qoladi, shuning uchun R7 ni 12–14 uchun endi to'smaydi.

## 5. Activity — book (P03)
```mermaid
flowchart TD
    S((Start)) --> A["Reserve request received"]
    A --> D1{"Check-out after check-in?"}
    D1 -- No --> E1["InvalidDates · save nothing"]
    D1 -- Yes --> D2{"A Confirmed booking shares a night?"}
    D2 -- Yes --> E2["Unavailable · save nothing"]
    D2 -- No --> B["Save the reservation as Confirmed"]
    B --> C["Send the confirmation email"]
    C --> F["Accepted + reservation id"]
    F --> End(((End)))
```

## 6. Poyga (P03, Step 8) — nima noto'g'ri bo'ldi
```mermaid
sequenceDiagram
    actor Maya
    actor Omar
    participant BookingService
    participant ReservationStore
    Maya->>BookingService: 1. Reserve(Maya, R7, 12–14 Nov)
    BookingService->>ReservationStore: 2. HasOverlap → false
    Omar->>BookingService: 3. Reserve(Omar, R7, 12–14 Nov)
    BookingService->>ReservationStore: 4. HasOverlap → false
    BookingService->>ReservationStore: 5. Save(R101, Maya)
    BookingService->>ReservationStore: 6. Save(R102, Omar)
    BookingService-->>Maya: 7. Accepted R101
    BookingService-->>Omar: 8. Accepted R102
```

## 7. Classes - after (P04)
BookingService faqat ikkita interfeysga tayanadi. Guest, Room, DateRange, Reservation o'zgarmagan va bu yerda ko'rsatilmagan.
```mermaid
classDiagram
    class BookingService {
        rooms
        store
        notifications
        FindFreeRooms(stay)
        Reserve(guest, room, stay)
        Cancel(id)
    }
    class ReservationStore {
        <<interface>>
        Count()
        HasOverlap(room, stay)
        Save(reservation)
        Find(id)
        CountConfirmed(room, stay)
    }
    class NotificationSender {
        <<interface>>
        SendConfirmation(reservation)
    }
    class InMemoryReservationStore {
        rows
    }
    class EmailNotificationSender {
        Sent
    }
    class SmsNotificationSender {
        Sent
    }
    class FakeNotificationSender {
        <<tests only>>
        Sent
    }
    BookingService ..> ReservationStore : uses
    BookingService ..> NotificationSender : uses
    ReservationStore <|.. InMemoryReservationStore
    NotificationSender <|.. EmailNotificationSender
    NotificationSender <|.. SmsNotificationSender
    NotificationSender <|.. FakeNotificationSender
```
2 interfeys, 5 klass, 2 "uses" o'qi, 4 "implements" chizig'i.

## 8. Sequence — R6: email xatosi bronni yo'qotmaydi (P04; P12c dan boshlab outbox, #28)
```mermaid
sequenceDiagram
    actor Maya
    participant BookingService
    participant InMemoryReservationStore
    participant FakeNotificationSender
    Maya->>BookingService: 1. Reserve(Maya, R7, 12–14 Nov)
    BookingService->>InMemoryReservationStore: 2. HasOverlap(R7, 12–14 Nov)
    InMemoryReservationStore-->>BookingService: 3. false
    BookingService->>InMemoryReservationStore: 4. Save(R101)
    BookingService->>FakeNotificationSender: 5. SendConfirmation(R101)
    FakeNotificationSender-->>BookingService: 6. error: the mail server is down
    BookingService-->>Maya: 7. Accepted R101 (notificationFailed)
```

## 9. Context map (P05)
Qattiq o'q — savol (javob kutadi); nuqtali o'q — voqea (javob kutmaydi). Barcha o'qlar Reservations dan boshlanadi.
```mermaid
flowchart LR
    Rooms["Rooms (Inventory)<br/>Room: raqam, toifa, tungi narx<br/>In service / out of service<br/>Xonalarni sotish egasi"]
    Payments["Payments<br/>Deposit: summa, Paid / Declined<br/>Faqat pul<br/>Xona bo'shligini hal qilmaydi"]
    Reservations["Reservations<br/>Mehmon, sanalar, R101<br/>Confirmed / Cancelled<br/>Bron qoidasi egasi"]
    Notifications["Notifications<br/>Xabar: email yoki SMS<br/>Sent / Failed<br/>Xabar yetkazish egasi"]
    Reservations -- "Asks: which rooms exist?" --> Rooms
    Reservations -- "Asks: take a deposit (P17)" --> Payments
    Reservations -. "Announces: ReservationConfirmed" .-> Notifications
    style Reservations fill:#c8f0c8,stroke:#2e7d32
```

## 10. Modules (P06)
Reservations (yashil) boshqa modullarning ochiq kontraktlarini ishlatadi. `EmailNotificationSender` — Notifications ning ichki sinfi (binafsha). Qizil o'q arxitektura testi taqiqlaydigan bog'liqlik.
```mermaid
flowchart LR
    Reservations["<b>Reservations</b><br/>BookingService va bron qoidasi<br/>Faqat ochiq kontraktlarni ishlatadi"]
    RoomsC["<b>Rooms contract</b><br/>RoomCatalog, Room"]
    PaymentsC["<b>Payments contract</b><br/>PaymentService"]
    NotifC["<b>Notifications contract</b><br/>NotificationSender, Confirmation"]
    NotifI["<b>Notifications internal</b><br/>EmailNotificationSender"]
    Reservations -- Uses --> RoomsC
    Reservations -- Uses --> PaymentsC
    Reservations -- Uses --> NotifC
    NotifI -. Implements .-> NotifC
    Reservations == "Forbidden: EmailNotificationSender ni to'g'ridan-to'g'ri nomlaydi" ==> NotifI
    style Reservations fill:#bbf7d0,stroke:#16a34a
    style NotifI fill:#e9d5ff,stroke:#9333ea
    linkStyle 4 stroke:#dc2626,stroke-width:3px
```

## 11. Poyga va tuzatish (P09)
Constraint'dan oldin ikkala so'rov ham tekshiruvdan o'tadi va ikkalasi ham saqlanadi. Constraint'dan keyin ikkinchi INSERT ni PostgreSQL rad etadi.
```mermaid
sequenceDiagram
    participant M as Maya (nusxa 1)
    participant O as Omar (nusxa 2)
    participant DB as PostgreSQL
    M->>DB: hasOverlap -> false
    O->>DB: hasOverlap -> false
    M->>DB: INSERT R101 + COMMIT
    DB-->>M: ok, 201 Created
    O->>DB: INSERT R102
    DB-->>O: 23P01 reservations_no_overlap
    Note over O: store OverlapRejected tashlaydi, servis Unavailable qaytaradi
    O-->>O: 409 Conflict
```

## 12. Tuzatish to'rtligi (P09)
```mermaid
flowchart TD
    Race["Tekshirish va saqlash orasida poyga (write skew)"]
    A["Ilova ichidagi qulf<br/>bitta nusxada ishlaydi"]
    B["SELECT FOR UPDATE guard qatorda<br/>yutqazgan kutadi"]
    C["Optimistik versiya<br/>yutqazgan qayta bajaradi"]
    D["Exclusion constraint<br/>qoida bazaning o'zida"]
    Race --> A
    Race --> B
    Race --> C
    Race --> D
    A -. "ikki nusxada ishlamaydi" .-> X[Rad etildi]
    B -. "navbat, guard qator" .-> X
    C -. "har yo'lda kod" .-> X
    D == tanlandi ==> Keep[ADR-003]
    style D fill:#bbf7d0,stroke:#16a34a
```

## 13. Poyga: ikkala tranzaksiya "bo'sh" deb o'qiydi (P09, docs/interleaving.md)
```mermaid
sequenceDiagram
    participant M as Maya so'rovi
    participant DB as PostgreSQL
    participant O as Omar so'rovi
    M->>DB: BEGIN, SELECT count(*) -> 0
    O->>DB: BEGIN, SELECT count(*) -> 0
    M->>DB: nextval -> 101, INSERT R101
    O->>DB: nextval -> 102, INSERT R102
    M->>DB: COMMIT (R101 ko'rinadi)
    O->>DB: COMMIT (R102 ham, hech narsa rad etmaydi)
    Note over DB: R7 da bir xil tunlar uchun ikkita Confirmed bron
```

## 14. Chegaralangan navbat (P10)
So'rov 4-qadamda tugaydi; o'ng tomonda so'rovdan tashqarida nima bo'lishi.
```mermaid
flowchart LR
    subgraph Request["So'rov ichida"]
        A["check, insert, commit"] --> B["sendConfirmation: bir urinish, kutmaydi"]
        B --> C["201 Created, millisekundlarda"]
    end
    subgraph Away["So'rovdan tashqarida"]
        Q[("Navbat, chegara 10")]
        W["Ishchi"]
        M["Pochta serveri (1 s)"]
        Q --> W --> M
    end
    B -- sig'sa --> Q
    B -- to'lgan: rejected + 1 --> R["Rad etildi va sanaldi"]
    W --> D["completed + 1"]
```

## 15. Notifications moduli (P10)
```mermaid
classDiagram
    class NotificationSender {
        <<interface>>
        +sendConfirmation(Confirmation) FutureOr~void~
    }
    class NotificationCounts {
        +accepted
        +rejected
        +completed
        +queued
    }
    class EmailNotificationSender {
        +sendDelay
        +sent
    }
    class QueuedNotificationSender {
        +capacity
        +counts() NotificationCounts
        +close(drain)
    }
    NotificationSender <|.. EmailNotificationSender
    NotificationSender <|.. QueuedNotificationSender
    QueuedNotificationSender o-- NotificationSender : uses
    QueuedNotificationSender ..> NotificationCounts
```

## 16. Bron navbat oldida: javob emailni kutmaydi (P10, docs/queue-trace.md)
```mermaid
sequenceDiagram
    participant G as Mehmon
    participant API as POST /reservations
    participant DB as PostgreSQL
    participant Q as Navbat (chegara 10)
    participant W as Ishchi
    participant M as Pochta serveri (1 s)
    G->>API: bron
    API->>DB: tekshirish, INSERT, COMMIT
    API->>Q: sendConfirmation (kutmaydi)
    API-->>G: 201 Created (millisekundlar)
    W->>Q: bitta ishni oladi
    W->>M: email yuboradi (1 s)
    W->>W: completed + 1
```

## 17. Takror bron: kalit va bron bir tranzaksiyada (P11)
```mermaid
sequenceDiagram
    participant P as Mayaning telefoni
    participant A as Ilova
    participant DB as PostgreSQL
    P->>A: POST, Idempotency-Key k-7f3a
    A->>DB: BEGIN, INSERT idempotency_keys (k-7f3a)
    A->>DB: INSERT reservations R101
    A->>DB: UPDATE idempotency_keys SET reservation_id = R101, COMMIT
    A--xP: 201 (javob yo'qoldi)
    P->>A: POST yana, bir xil kalit
    A->>DB: INSERT idempotency_keys
    DB-->>A: 23505 unique_violation
    A->>DB: ROLLBACK TO SAVEPOINT, SELECT request_hash, reservation_id
    Note over A: hash mos: bron qilmaydi
    A-->>P: 201 {"id":"R101", ...} (xuddi birinchisidek)
```

## 18. Qaror daraxti: kalit bilan POST (P11)
```mermaid
flowchart TD
    S["POST /reservations"] --> H{"Idempotency-Key bormi?"}
    H -- yo'q --> P10["P10 yo'li: bron qilish"]
    H -- bor --> C{"Kalitni egallash"}
    C -- "egallandi" --> B["Bron qilish"]
    B -- Accepted --> Done["complete: kalit reservation id ni eslaydi"]
    B -- "Unavailable / xato" --> Rel["release: kalit qolmaydi"]
    C -- "23505: avval ko'rilgan" --> Q{"Hash mosmi?"}
    Q -- mos --> Same["201, saqlangan bron"]
    Q -- farq --> Err["422 IdempotencyKeyReused"]
```

## 19. Qayta urinish: backoff va jitter (P11)
```mermaid
flowchart LR
    F["muvaffaqiyatsiz urinish"] --> W["kutish = random(0..shift)<br/>shift: 100, 200, 400 ... 3200 ms"]
    W --> D{"o'tgan vaqt + kutish<br/>deadline dan oshadimi?"}
    D -- yo'q --> R["kutib, qayta urinish"] --> F
    D -- ha --> X["oxirgi xatoni qaytarish"]
```

## 20. Yozuv primary ga, o'qish replica dan (P12)
```mermaid
flowchart LR
    Phone["Mayaning telefoni<br/>cookie: hotel-wrote-at"] --> App["Ilova nusxasi<br/>o'qish qayerga ketishini hal qiladi"]
    App -- "har bir yozuv va uning o'qishlari" --> Primary[("Primary<br/>5432")]
    App -- "boshqalarning o'qishlari" --> Replica[("Replica<br/>5433, faqat o'qish")]
    App -- "cookie 5 s dan yosh" --> Primary
    App --> Redis[("Redis<br/>qidiruv javobi, 30 s")]
    Primary -. "WAL oqimi (async)" .-> Replica
    Replica -. "javob bermasa" .-> Primary
```

## 21. Bo'sh yangilash va tuzatish (P12)
```mermaid
sequenceDiagram
    participant M as Maya
    participant A as Ilova
    participant P as Primary
    participant R as Replica (replay to'xtatilgan)
    M->>A: POST bron (R7, 12-14 noyabr)
    A->>P: commit R101
    A-->>M: 201 + Set-Cookie hotel-wrote-at
    M->>A: GET /reservations/R101 (cookie bilan)
    A->>P: o'qish (cookie 5 s dan yosh)
    A-->>M: 200, Hotel-Read-From: primary
    M->>A: GET /reservations/R101 (cookie siz, boshqa qurilma)
    A->>R: o'qish
    R-->>A: topilmadi
    A-->>M: 404, Hotel-Read-From: replica
```

## 22. Read-your-writes qarori (P12)
```mermaid
flowchart TD
    G["GET: bron sahifasi yoki cache miss qidiruvi"] --> C{"hotel-wrote-at cookie<br/>bormi va 5 s dan yoshmi?"}
    C -- ha --> P["primary"]
    C -- "yo'q yoki eski/soxta" --> R["replica"]
    R -- "ulanib bo'lmadi" --> P
    P --> H["javob + Hotel-Read-From"]
    R --> H
```

## 23. Ikki fazali commit: bitta bron, ikki baza (P12b)
```mermaid
sequenceDiagram
    participant A as Ilova (koordinator)
    participant H as Hotel bazasi
    participant P as To'lovlar bazasi
    A->>H: BEGIN, INSERT bron R105
    A->>P: BEGIN, UPDATE hisob, INSERT to'lov
    A->>H: PREPARE TRANSACTION 'booking-R105'
    H-->>A: va'da berdi
    A->>P: PREPARE TRANSACTION 'payment-R105'
    P-->>A: va'da berdi
    A->>H: INSERT decisions (R105, commit), o'z tranzaksiyasida
    Note over A: bu yerda ilova o'lsa ikkalasi va'dada qoladi
    A->>H: COMMIT PREPARED 'booking-R105'
    A->>P: COMMIT PREPARED 'payment-R105'
    A-->>A: 201 Created
```

## 24. Ilova fazalar orasida o'ladi (P12b, Step 5)
```mermaid
stateDiagram-v2
    [*] --> Prepared: ikkalasi PREPARE qildi
    Prepared --> Decided: decisions: commit yozildi
    Decided --> Stuck: ilova o'ldi, hech kimga aytilmadi
    Stuck --> Committed: odam decisions ni o'qib ikkalasida COMMIT PREPARED
    Prepared --> RolledBack: "yo'q" yoki qaror yo'q: ROLLBACK PREPARED
    Decided --> Committed: ilova ikkalasiga aytdi
    Committed --> [*]
    RolledBack --> [*]
```

## 25. Bron javoblari va ularning izi (P12b)
```mermaid
flowchart TD
    B["POST /reservations"] --> Pre{"Tekshiruv: xona bo'shmi?"}
    Pre -- yo'q --> C409["409: hech narsa yozilmadi"]
    Pre -- ha --> Dep{"Depozit"}
    Dep -- "yetarli emas" --> C402["402 DepositDeclined"]
    Dep -- "baza javob bermadi" --> C503a["503 NotBooked"]
    Dep -- olindi --> Save{"INSERT bron"}
    Save -- "constraint rad etdi" --> C409b["409, ikkalasi bekor"]
    Save -- ok --> Two["Ikki fazali commit"]
    Two -- "kimdir yo'q dedi" --> C503b["503 NotBooked, decisions: abort"]
    Two -- "hammasi va'da berdi" --> C201["201, decisions: commit, ikkalasi commit"]
```

## 26. Bron saga sifatida (P12c)
```mermaid
stateDiagram-v2
    [*] --> room_reserved: hold: Pending, xona ushlandi
    room_reserved --> charged: karta olish c-R (bir xil id bilan qayta yuboriladi)
    room_reserved --> compensated: karta rad etdi, xona qo'yib yuborildi
    room_reserved --> compensating: karta javob bermadi (DepositUnconfirmed)
    charged --> done: qabulxona ok: Confirmed + outbox qatori
    charged --> compensating: qabulxona yo'q (RoomWithdrawn), xona qo'yib yuborildi
    compensating --> compensated: qaytarim r-R bajarildi
    compensating --> stuck: karta yopiq, qaytarim rad etildi
    done --> [*]
    compensated --> [*]
    stuck --> [*]: odam in-tray dan hal qiladi
```

## 27. Saga ketma-ketligi: yaxshi yo'l va xona ishdan chiqqan yo'l (P12c)
```mermaid
sequenceDiagram
    participant G as Mehmon
    participant A as Ilova (saga)
    participant H as Hotel bazasi
    participant C as Karta kompaniyasi
    G->>A: POST /reservations
    A->>H: 1) Pending + saga_runs(room_reserved) + kalit (bitta commit)
    A->>C: 2) charge c-R101
    C-->>A: charged
    A->>H: saga_runs: charged (compare-and-set)
    A->>H: 3) can_confirm? -> Confirmed + outbox (bitta commit)
    A-->>G: 201
    Note over A,H: Xona ishdan chiqsa: compensating, xona qo'yib yuboriladi, kalit bo'shaydi
    A->>C: refund r-R101 (charge c-R101)
    C-->>A: refunded / refused
```

## 28. Outbox: tasdiq xati bron bilan birga bardoshli (P12c)
```mermaid
flowchart LR
    B["Bron tranzaksiyasi<br/>Confirmed + outbox qatori"] --> O[("outbox")]
    O -->|"FOR UPDATE SKIP LOCKED,<br/>har 200 ms"| R["Relay: avval publish"]
    R -->|XADD| S[("Redis Streams<br/>notes, appendfsync always")]
    R -.->|"keyin sent = true<br/>(orada o'lsa: ikki marta, yo'qolmaydi)"| O
    S -->|"XREADGROUP email/hotel"| E["Email xizmati"]
    E -->|"INSERT emails ON CONFLICT DO NOTHING"| M[("emails")]
    E -->|"yuborish, COMMIT, keyin XACK"| X["Xat"]
```

## 29. Karta kompaniyasi: so'rov id si va void (P12c)
```mermaid
flowchart TD
    Ch["charge(c-R103)"] --> Seen{"c-R103 ko'rilganmi?"}
    Seen -- "ha: charge" --> R1["charged: pul ikki marta olinmaydi"]
    Seen -- "ha: declined yoki void" --> R2["declined"]
    Seen -- yo'q --> Acc{"Hisob yopiq emas va puli yetarli?"}
    Acc -- ha --> R3["pul olindi, charged"]
    Acc -- yo'q --> R4["kind = declined"]
    Rf["refund(r-R103, c-R103)"] --> V{"c-R103 hech qachon kelmaganmi?"}
    V -- ha --> V1["c-R103 = void: yo'ldagi olish Declined bo'ladi; Refunded"]
    V -- yo'q --> Cl{"Karta yopiqmi?"}
    Cl -- ha --> Rr["refused: tranzaksiya bekor, run stuck"]
    Cl -- yo'q --> Rd["r-R103 yozildi, pul qaytdi: Refunded"]
```

## 30. Versiya vektori: uch tahrir (P12c)
```mermaid
flowchart TD
    E["PUT special-request, basedOn"] --> L["FOR UPDATE: saqlangan versiya"]
    L --> A{"basedOn[A] > saqlangan[A]?"}
    A -- ha --> Bad["400: A hali qilmagan o'zgarish"]
    A -- yo'q --> Cmp{"compare(basedOn, saqlangan)"}
    Cmp -- same --> Ok["200: saqla, A + 1"]
    Cmp -- newer --> Ok2["200: ko'rilgan hisoblagichlar + A + 1"]
    Cmp -- older --> St{"Matn bir xilmi?"}
    St -- ha --> Ok3["200: allaqachon saqlangan"]
    St -- yo'q --> Stale["409 VersionStale"]
    Cmp -- clash --> Cl["clashes ga ikkalasi, 409 EditClash, commit qilinadi"]
```

## 31. Kim nimaga egalik qiladi (P13, "Service boundaries")
```mermaid
flowchart LR
    subgraph booking["Bron jamoasi: hotel ilovasi"]
        direction TB
        S["Har xonani bir marta sotish<br/>Rooms, Reservations"]
        P["Depozit olish va qaytarish<br/>Payments"]
        O["Xat qarz ekanini eslab turish<br/>outbox + relay"]
    end
    H[("hotel bazasi<br/>rooms, reservations, saga_runs,<br/>idempotency_keys, clashes, outbox")]
    C[("Karta kompaniyasi<br/>boshqa kompaniya<br/>accounts, charges")]
    B[("broker<br/>stream notes")]
    subgraph marketing["Marketing jamoasi"]
        N["Mehmonga aytish<br/>Notifications"]
    end
    E[("emails<br/>bugun bron jamoasining bazasida")]
    S --- H
    O --- H
    P -- "call: charge / refund" --> C
    O -. "event: note (reservationId, guestEmail, room, dates)" .-> B
    B -. "event: note" .-> N
    N --- E
    E -. "NOTO'G'RI TOMONDA" .- H
    linkStyle 6 stroke:#d00,stroke-width:3px
```

## 32. ADR-009 chizgan chegara: Notifications alohida xizmat (P13)
```mermaid
flowchart LR
    A["Hotel ilovasi<br/>Rooms, Reservations, Payments, relay"] --> H[("hotel bazasi<br/>emails jadvalisiz")]
    A -- "call" --> C[("Karta kompaniyasi")]
    A -. "event: note" .-> B[("broker")]
    B -. "event: note, shartnoma testi bilan" .-> N["Notification xizmati<br/>alohida dastur"]
    N --- E[("Notification bazasi<br/>emails")]
```

## 33. Flutter ilova: ekranlar oqimi va API chaqiruvlari
Mikas Hotel ilovasi: butun O'zbekiston bo'ylab katalog, 4 til (uz/en/ru/ko) va valyuta (so'm/$/₽/₩), yorug'/tungi/tizim mavzusi (yuqori paneldan almashadi, barcha ekranlarga ta'sir qiladi), OpenStreetMap xaritasi, restoranlar, va mehmonxona ichida band/topshirilgan xonalar ko'rsatkichlari.
```mermaid
flowchart LR
    subgraph app["Mikas Hotel ilovasi (frontend/) — 4 til, so'm, yorug'/tungi mavzu"]
        H["Bosh sahifa<br/>qidiruv, turkumlar, yo'nalishlar,<br/>mehmonxonalar, restoranlar"] --> R["Natijalar<br/>filtr, saralash, xaritaga o'tish"]
        H --> HO["Mehmonxona sahifasi<br/>galereya, qulayliklar, xarita,<br/>band/topshirilgan xonalar"]
        H --> MAP["Xarita<br/>narx belgilari + restoran nuqtalari"]
        H --> RES["Restoranlar<br/>hudud bo'yicha filtr"]
        R --> MAP
        R --> RM["Xona sahifasi<br/>galereya, narx, qoidalar"]
        HO --> RM
        RM --> C["Rasmiylashtirish<br/>mehmon + karta (lokal tekshiruv)"]
        C --> OK["Tasdiq<br/>bron raqami"]
        OK --> D["Bronni boshqarish<br/>maxsus so'rov, bekor qilish"]
        MB["Mening bronlarim<br/>email bo'yicha"] --> D
        MAP --> HO
        RES --> HO
    end
    H -->|"GET /hotels (region, category + activity)"| API["Hotel API :5080"]
    HO -->|"GET /hotels/&lt;id&gt;"| API
    MAP -->|"GET /hotels, GET /restaurants"| API
    RES -->|"GET /restaurants?region="| API
    R -->|"GET /rooms/availability"| API
    RM -->|"GET /rooms/availability"| API
    C -->|"POST /reservations<br/>Idempotency-Key, adults, children, phone"| API
    C -->|"PUT special-request"| API
    MB -->|"GET /reservations?email="| API
    D -->|"GET /reservations/id, PUT, DELETE"| API
    C -. "409 BookingInProgress:<br/>bir xil kalit bilan qayta" .-> API
```

# Yakuniy arxitektura (P13 holati, kod shunday)

## 34. Yakuniy komponentlar va ish vaqti (P13)
Hozirgi kod: bitta Dart jarayon (shelf API, saga, relay, email xizmati) va beshta Docker xizmati; Flutter ilova HTTP orqali.
```mermaid
flowchart LR
    U["Flutter ilova<br/>app/"] -->|HTTP JSON| API
    subgraph proc["bin/main.dart: bitta Dart jarayon"]
        API["lib/api<br/>shelf router, unit of work,<br/>cache-aside, read-your-writes"]
        SAGA["Reservations: BookingSaga<br/>hold, charge, confirm, release"]
        REL["Notifications: OutboxRelay<br/>har 200 ms"]
        EM["Notifications: EmailService<br/>har 200 ms"]
        API --> SAGA
    end
    API -->|"o'qish"| REP[("replica :5433")]
    API -->|"yozish, tranzaksiya"| DB[("hotel db :5432")]
    API <-->|"cache-aside, TTL 30 s"| CA[("cache Redis :6379")]
    SAGA -->|"bir qadam = bir tranzaksiya"| DB
    SAGA -->|"charge / refund, so'rov id"| CC[("karta kompaniyasi :5434")]
    DB -. "oqim replikatsiya" .-> REP
    REL -->|"FOR UPDATE SKIP LOCKED"| DB
    REL -->|XADD| BR[("broker Redis :6380")]
    BR -->|"XREADGROUP, XACK"| EM
    EM -->|"emails, bir marta"| DB
```

## 35. Yakuniy modullar va bog'liqliklar (P13)
Modullar va ular orasidagi ruxsat etilgan bog'liqliklar (test/architecture_test.dart tekshiradi).
```mermaid
flowchart TB
    subgraph rooms["lib/rooms"]
        Room["Room"]; RoomCatalog["RoomCatalog"]
    end
    subgraph payments["lib/payments"]
        CardCompany["CardCompany<br/>charge, refund"]; ChargeStatus; RefundStatus
    end
    subgraph notifications["lib/notifications"]
        NotificationSender; Confirmation; OutboxNotificationSender; OutboxRelay; EmailService; RedisStreamBroker
    end
    subgraph reservations["lib/reservations"]
        BookingService; BookingSaga; ReservationStore; IdempotencyStore; SagaLog; FrontDesk; Version["compare / advance"]
    end
    api["lib/api"] --> reservations
    api --> notifications
    reservations --> rooms
    reservations --> payments
    reservations --> notifications
    main["bin/main.dart (wiring, src/ ni nomlaydigan yagona joy)"] --> api
```

## 36. Yakuniy sinflar diagrammasi (P13)
Yakuniy domen va servis sinflari.
```mermaid
classDiagram
    class DateRange {
        +DateTime checkIn
        +DateTime checkOut
        +isValid() bool
        +overlaps(DateRange) bool
        +nights int
    }
    class Guest {
        +String name
        +String email
    }
    class Room {
        +String number
        +String type
    }
    class ReservationStatus {
        <<enumeration>>
        pending
        confirmed
        cancelled
    }
    class Reservation {
        +String id
        +ReservationStatus status
        +String? specialRequest
        +Map version
        +blocks(Room, DateRange) bool
        +confirm() bool
        +release() bool
        +cancel() bool
    }
    class BookingService {
        +hold() BookingResult
        +canConfirm(id) bool
        +confirm(id)
        +release(id)
        +cancel(id) bool
        +editSpecialRequest() SpecialRequestEdit
        +findFreeRooms()
    }
    class BookingSaga {
        +book() SagaAnswer
        +resumeUnfinished() List
    }
    class SagaRun {
        +String state
        +String chargeRequest
        +String? refundRequest
        +SagaOutcome? outcome
        +String? note
    }
    class ReservationStore {
        <<interface>>
    }
    class IdempotencyStore {
        <<interface>>
    }
    class SagaLog {
        <<interface>>
    }
    class FrontDesk {
        <<interface>>
        +inService(Room) bool
    }
    class CardCompany {
        <<interface>>
        +charge() ChargeStatus
        +refund() RefundStatus
    }
    class NotificationSender {
        <<interface>>
        +sendConfirmation(Confirmation)
    }
    Reservation --> Guest
    Reservation --> Room
    Reservation --> DateRange
    Reservation --> ReservationStatus
    BookingService --> ReservationStore
    BookingService --> FrontDesk
    BookingService --> NotificationSender
    BookingSaga --> BookingService
    BookingSaga --> IdempotencyStore
    BookingSaga --> SagaLog
    BookingSaga --> CardCompany
    SagaLog --> SagaRun
```

## 37. Ma'lumotlar bazasi jadvallari (P13)
Hotel bazasi va karta kompaniyasi bazasi jadvallari (db/init.sql, db/payments.sql). Modullar orasida foreign key yo'q: har modul o'z jadvallariga egalik qiladi (hotels, rooms va restaurants uchalasi Rooms modulida). Katalog butun O'zbekiston bo'ylab: 14 hudud, 23 mehmonxona, 45 xona, 18 restoran. Narx EUR da saqlanadi, ilova tanlangan tilning valyutasiga (so'm, dollar, rubl, von) o'giradi. Tavsiflar jsonb da 4 tilda ({uz,en,ru,ko}). `price_from` saqlanmaydi — mehmonxona xonalaridagi eng arzon narxdan hisoblanadi. `category` xaritada va filtrlarda ishlatiladi (city, heritage, ski — gornolыжniy, beach — plyaj, nature).
```mermaid
erDiagram
    hotels {
        text id PK
        text name
        text region
        text city
        text category
        text address
        smallint stars
        numeric rating
        jsonb description
        text_array amenities
        text_array images
        double latitude
        double longitude
        text check_in_time
    }
    rooms {
        text number PK
        text type
        boolean in_service
        text hotel_id FK
        numeric price_per_night
        smallint capacity
        text beds
        smallint size_m2
        text_array amenities
        text_array images
    }
    restaurants {
        text id PK
        text name
        text region
        text city
        text cuisine
        smallint price_level
        numeric rating
        text hotel_id FK
        text address
        text opening_hours
        double latitude
        double longitude
    }
    reservations {
        text id PK
        text guest_name
        text guest_email
        text guest_phone
        timestamptz created_at
        smallint adults
        smallint children
        text room
        date check_in
        date check_out
        text status
        text special_request
        jsonb version
    }
    idempotency_keys {
        text key PK
        text request_hash
        text reservation_id
        timestamptz created_at
    }
    saga_runs {
        text reservation_id PK
        text state
        text guest_email
        numeric amount
        text charge_request
        text refund_request
        text outcome
        text note
    }
    outbox {
        bigint id PK
        text event
        text reservation_id
        jsonb payload
        boolean sent
    }
    emails {
        bigint note_id PK
        text reservation_id
        timestamptz sent_at
    }
    clashes {
        bigint id PK
        text reservation_id
        text kept_request
        jsonb kept_version
        text other_request
        jsonb other_version
    }
    accounts {
        text guest_email PK
        numeric balance
        boolean closed
    }
    charges {
        text request_id PK
        text reservation_id
        text guest_email
        text kind
        numeric amount
    }
    hotels ||--o{ rooms : "xonalari"
    hotels ||--o{ restaurants : "restoranlari (ba'zisi)"
    reservations ||--o| saga_runs : "bitta run"
    reservations ||--o| outbox : "bitta tasdiq"
    outbox ||--o| emails : "bitta xat"
    reservations ||--o{ clashes : "to'qnashuvlar"
    saga_runs ||--o{ charges : "c-R va r-R so'rovlari"
```
