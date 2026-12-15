import SwiftUI
import UserNotifications

private extension AppModel {
    var notificationsOn: Bool { authStatus == .authorized || authStatus == .provisional }
}

/// "Today at 12:00 PM", "Tomorrow at 5:00 PM", or "Dec 12, 2026 at 12:00 PM".
private func shortDate(_ date: Date) -> String {
    let cal = Calendar.current
    let time = date.formatted(date: .omitted, time: .shortened)
    if cal.isDateInToday(date) { return "Today at \(time)" }
    if cal.isDateInTomorrow(date) { return "Tomorrow at \(time)" }
    if cal.isDateInYesterday(date) { return "Yesterday at \(time)" }
    return date.formatted(date: .abbreviated, time: .shortened)
}

// MARK: - Root

struct RootView: View {
    @ObservedObject var model = AppModel.shared

    var body: some View {
        HStack(spacing: 0) {
            Sidebar()
            Rectangle().fill(Theme.goldGradient).frame(width: 1.5).accessibilityHidden(true)
            Group {
                switch model.page {
                case .hadiths: HadithListView()
                case .settings: SettingsView()
                case .notifications: NotificationsView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Theme.page)
        }
        .ignoresSafeArea()
        .tint(Theme.green)
        .frame(minWidth: 820, minHeight: 560)
    }
}

// MARK: - Sidebar

struct Sidebar: View {
    @ObservedObject var model = AppModel.shared

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            brand
                .padding(.top, 44)
                .padding(.bottom, 22)

            ForEach(Page.allCases) { page in
                SidebarItem(page: page,
                            selected: model.page == page,
                            needsAttention: page == .notifications && !model.notificationsOn) {
                    model.page = page
                }
            }

            Spacer()

            if model.notificationsOn, let next = model.nextEntry {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Next hadith")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(Color(hex: 0xCFC7B2))
                    Text(shortDate(next.date))
                        .font(.callout.weight(.semibold))
                        .foregroundStyle(Theme.goldBright)
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 10).fill(Theme.green.opacity(0.35)))
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(Theme.gold.opacity(0.35)))
                .accessibilityElement(children: .combine)
                .padding(.bottom, 16)
            }
        }
        .padding(.horizontal, 14)
        .frame(width: 256)
        .background(KiswaPattern())
    }

    private var brand: some View {
        HStack(spacing: 10) {
            Emblem(size: 34)
            VStack(alignment: .leading, spacing: 0) {
                Text("DailyHadith")
                    .font(Fonts.display(23))
                    .foregroundStyle(Theme.goldGradient)
                Text("حديث كل يوم")
                    .font(Fonts.diwani(19))
                    .foregroundStyle(Color(hex: 0xE9DDB4))
                    .accessibilityHidden(true)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("DailyHadith")
    }
}

private struct SidebarItem: View {
    let page: Page
    let selected: Bool
    let needsAttention: Bool
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 11) {
                Image(systemName: page.icon)
                    .font(.system(size: 14, weight: .medium))
                    .frame(width: 20)
                    .foregroundStyle(selected ? Theme.goldBright : Theme.gold)
                Text(page.title)
                    .font(.system(size: 14, weight: selected ? .semibold : .regular))
                    .foregroundStyle(.white.opacity(selected ? 1 : 0.88))
                    .lineLimit(1)
                Spacer(minLength: 4)
                if needsAttention {
                    Circle().fill(Theme.goldBright).frame(width: 8, height: 8)
                }
            }
            .padding(.horizontal, 11)
            .padding(.vertical, 9)
            .background(
                RoundedRectangle(cornerRadius: 9)
                    .fill(selected ? AnyShapeStyle(Theme.green.opacity(0.55)) : AnyShapeStyle(Color.white.opacity(hovering ? 0.07 : 0)))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 9)
                    .stroke(selected ? AnyShapeStyle(Theme.goldGradient) : AnyShapeStyle(Color.clear), lineWidth: 1)
            )
            .contentShape(RoundedRectangle(cornerRadius: 9))
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .keyboardShortcut(KeyEquivalent(page.shortcut), modifiers: .command)
        .help("\(page.title) (⌘\(String(page.shortcut)))")
        .accessibilityLabel(needsAttention ? "\(page.title), notifications are off" : page.title)
        .accessibilityAddTraits(selected ? [.isSelected] : [])
    }
}

/// Faint repeating eight-pointed stars, like a girih tile.
struct StarPattern: View {
    var body: some View {
        Canvas { ctx, size in
            let step: CGFloat = 44
            var y: CGFloat = 0
            var row = 0
            while y < size.height + step {
                var x: CGFloat = row.isMultiple(of: 2) ? 0 : step / 2
                while x < size.width + step {
                    let rect = CGRect(x: x - 9, y: y - 9, width: 18, height: 18)
                    ctx.stroke(EightPointStar().path(in: rect), with: .color(Theme.goldBright), lineWidth: 1)
                    x += step
                }
                y += step * 0.8
                row += 1
            }
        }
        .accessibilityHidden(true)
    }
}

// MARK: - Hadith list

struct HadithListView: View {
    @ObservedObject var model = AppModel.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: 0) {
            PageHeader(title: "Hadiths", subtitle: subtitle)
            if model.delivered.isEmpty {
                emptyState
            } else {
                // Stays in place while the list below scrolls.
                DateFilterBar(day: dayBinding, count: shown.count,
                              marked: Set(model.delivered.map { Calendar.current.startOfDay(for: $0.date) }))
                if shown.isEmpty {
                    emptyDay
                } else {
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(spacing: 20) {
                            ForEach(shown) { entry in
                                if let hadith = HadithStore.all[entry.n] {
                                    HadithCard(entry: entry, hadith: hadith, language: model.language,
                                               scale: model.textScale,
                                               highlighted: model.focusedHadith == entry.n)
                                        .id(entry.n)
                                }
                            }
                        }
                        .frame(maxWidth: 860)
                        .padding(.horizontal, 28)
                        .padding(.vertical, 24)
                        .frame(maxWidth: .infinity)
                    }
                    .onAppear { scroll(proxy) }
                    .onChange(of: model.focusedHadith) { _ in scroll(proxy) }
                }
                }
            }
        }
        .onAppear(perform: showFocusedDay)
        .onChange(of: model.focusedHadith) { _ in showFocusedDay() }
    }

    /// The day being shown, at midnight local time.
    private var selectedDay: Date {
        Calendar.current.startOfDay(for: model.filterDay ?? Date())
    }

    private var dayBinding: Binding<Date> {
        Binding(get: { selectedDay }, set: { newValue in
            let cal = Calendar.current
            model.filterDay = cal.isDateInToday(newValue) ? nil : cal.startOfDay(for: newValue)
        })
    }

    /// Hadiths received on the selected day, newest first.
    private var shown: [PlanEntry] {
        let cal = Calendar.current
        return model.delivered.reversed().filter { cal.isDate($0.date, inSameDayAs: selectedDay) }
    }

    /// Clicking a notification opens the day that hadith arrived.
    private func showFocusedDay() {
        guard let n = model.focusedHadith,
              let entry = model.delivered.last(where: { $0.n == n }) else { return }
        dayBinding.wrappedValue = entry.date
    }

    /// A day with no hadiths (owner-approved text, 2026-12-14).
    private var emptyDay: some View {
        VStack(spacing: 14) {
            Emblem(size: 56)
            Text("No hadith on this day")
                .font(Fonts.display(22))
                .foregroundStyle(Theme.accentText)
            if Calendar.current.isDateInToday(selectedDay), model.notificationsOn,
               let next = model.nextEntry, Calendar.current.isDateInToday(next.date) {
                Text("Next hadith arrives today at \(next.date.formatted(date: .omitted, time: .shortened)).")
                    .foregroundStyle(Theme.textSecondary)
            }
        }
        .multilineTextAlignment(.center)
        .padding(40)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var subtitle: String {
        let count = model.delivered.count
        let received = count == 1 ? "1 hadith received" : "\(count) hadiths received"
        guard model.notificationsOn, let next = model.nextEntry else { return received }
        return "\(received)  ·  Next: \(shortDate(next.date))"
    }

    private func scroll(_ proxy: ScrollViewProxy) {
        guard let n = model.focusedHadith else { return }
        if reduceMotion {
            proxy.scrollTo(n, anchor: .top)
        } else {
            withAnimation(.easeInOut(duration: 0.35)) { proxy.scrollTo(n, anchor: .top) }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 14) {
            Emblem(size: 64)
            Text("No hadith yet")
                .font(Fonts.display(24))
                .foregroundStyle(Theme.accentText)
            if model.notificationsOn, let next = model.nextEntry {
                Text("Your first hadith arrives \(shortDate(next.date)).")
                    .foregroundStyle(Theme.textSecondary)
            } else {
                Button("Enable Notifications") { model.page = .notifications }
                    .buttonStyle(GreenButtonStyle())
                    .padding(.top, 4)
            }
        }
        .multilineTextAlignment(.center)
        .padding(40)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// Sticky bar under the page header: pick a day with the arrows, the calendar or Today.
struct DateFilterBar: View {
    @Binding var day: Date
    let count: Int
    /// Days (at midnight) that have hadiths, marked with a dot in the calendar.
    var marked: Set<Date> = []
    @State private var showCalendar = false
    private let cal = Calendar.current

    private var isToday: Bool { cal.isDateInToday(day) }

    var body: some View {
        HStack(spacing: 10) {
            arrow("chevron.left", by: -1, label: "Previous day", disabled: false)
            calendarButton
            arrow("chevron.right", by: 1, label: "Next day", disabled: isToday)
            Button { day = Date() } label: {
                Text("Today").font(.system(size: 14, weight: .semibold)).padding(.horizontal, 6)
            }
            .buttonStyle(.bordered)
            .controlSize(.large)
            .disabled(isToday)
            .keyboardShortcut("t", modifiers: .command)
            .help("Show today's hadiths (⌘T)")
            Spacer(minLength: 12)
            Text(count == 1 ? "1 hadith" : "\(count) hadiths")
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(Theme.textSecondary)
                .accessibilityLabel(count == 1 ? "1 hadith on this day" : "\(count) hadiths on this day")
        }
        .frame(maxWidth: 860)
        .padding(.horizontal, 28)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity)
        .background(Theme.card)
        .overlay(alignment: .bottom) { Rectangle().fill(Theme.cardBorder).frame(height: 1) }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Date filter")
    }

    /// Shows the selected day in full; clicking opens a large calendar.
    private var calendarButton: some View {
        Button { showCalendar.toggle() } label: {
            HStack(spacing: 10) {
                Image(systemName: "calendar")
                    .font(.system(size: 17, weight: .medium))
                    .foregroundStyle(Theme.goldText)
                Text(day.formatted(.dateTime.weekday(.wide).day().month(.wide).year()))
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Theme.text)
                Image(systemName: "chevron.down")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(Theme.textSecondary)
            }
            .padding(.horizontal, 14)
            .frame(height: 36)
            .background(RoundedRectangle(cornerRadius: 9).fill(Theme.page))
            .overlay(RoundedRectangle(cornerRadius: 9).stroke(Theme.cardBorder, lineWidth: 1))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help("Choose a date")
        .accessibilityLabel("Date: \(day.formatted(date: .complete, time: .omitted)). Choose a date")
        .popover(isPresented: $showCalendar, arrowEdge: .bottom) {
            CalendarPopover(day: $day, marked: marked) { showCalendar = false }
        }
    }

    private func arrow(_ icon: String, by days: Int, label: String, disabled: Bool) -> some View {
        Button {
            if let d = cal.date(byAdding: .day, value: days, to: day) { day = min(d, Date()) }
        } label: {
            Image(systemName: icon).font(.system(size: 14, weight: .semibold)).frame(width: 18, height: 18)
        }
        .buttonStyle(.bordered)
        .controlSize(.large)
        .disabled(disabled)
        .help(label)
        .accessibilityLabel(label)
    }
}

/// Month calendar in the app's own style, drawn at full resolution (no scaling).
/// Today has a gold ring, the selected day is filled green, days with hadiths have a gold dot,
/// and future days cannot be picked.
struct CalendarPopover: View {
    @Binding var day: Date
    var marked: Set<Date> = []
    let done: () -> Void
    @State private var month: Date = Date()
    private let cal = Calendar.current
    private let cell: CGFloat = 40

    var body: some View {
        VStack(spacing: 12) {
            header
            HStack(spacing: 4) {
                ForEach(Array(weekdaySymbols.enumerated()), id: \.offset) { _, sym in
                    Text(sym)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Theme.textSecondary)
                        .frame(width: cell)
                }
            }
            LazyVGrid(columns: Array(repeating: GridItem(.fixed(cell), spacing: 4), count: 7), spacing: 4) {
                ForEach(Array(cells.enumerated()), id: \.offset) { _, date in
                    if let date { dayCell(date) } else { Color.clear.frame(width: cell, height: cell) }
                }
            }
        }
        .padding(18)
        .background(Theme.card)
        .onAppear { month = startOfMonth(day) }
    }

    private var header: some View {
        HStack {
            Text(month.formatted(.dateTime.month(.wide).year()))
                .font(Fonts.display(20))
                .foregroundStyle(Theme.accentText)
            Spacer()
            monthButton("chevron.left", by: -1, label: "Previous month", disabled: false)
            monthButton("chevron.right", by: 1, label: "Next month",
                        disabled: cal.isDate(month, equalTo: Date(), toGranularity: .month))
        }
    }

    private func monthButton(_ icon: String, by n: Int, label: String, disabled: Bool) -> some View {
        Button {
            if let m = cal.date(byAdding: .month, value: n, to: month) { month = m }
        } label: {
            Image(systemName: icon)
                .font(.system(size: 13, weight: .bold))
                .frame(width: 30, height: 30)
                .foregroundStyle(disabled ? Theme.textSecondary.opacity(0.4) : Theme.goldText)
                .background(Circle().fill(Theme.page))
                .overlay(Circle().stroke(Theme.cardBorder, lineWidth: 1))
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .disabled(disabled)
        .help(label)
        .accessibilityLabel(label)
    }

    private func dayCell(_ date: Date) -> some View {
        let selected = cal.isDate(date, inSameDayAs: day)
        let today = cal.isDateInToday(date)
        let future = date > Date()
        let hasHadith = marked.contains(cal.startOfDay(for: date))
        return Button {
            day = date
            done()
        } label: {
            ZStack {
                Circle()
                    .fill(selected ? Theme.green : Color.clear)
                Circle()
                    .stroke(today && !selected ? Theme.gold : Color.clear, lineWidth: 1.5)
                Text("\(cal.component(.day, from: date))")
                    .font(.system(size: 14, weight: selected || today ? .bold : .regular))
                    .foregroundStyle(selected ? Theme.goldBright
                                     : future ? Theme.textSecondary.opacity(0.35) : Theme.text)
                if hasHadith {
                    Circle()
                        .fill(selected ? Theme.goldBright : Theme.gold)
                        .frame(width: 5, height: 5)
                        .offset(y: 12)
                }
            }
            .frame(width: cell, height: cell)
            .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .disabled(future)
        .accessibilityLabel(date.formatted(date: .complete, time: .omitted)
                            + (hasHadith ? ", has hadiths" : "") + (selected ? ", selected" : ""))
    }

    private func startOfMonth(_ d: Date) -> Date {
        cal.date(from: cal.dateComponents([.year, .month], from: d)) ?? d
    }

    /// Short weekday names starting on the user's first weekday.
    private var weekdaySymbols: [String] {
        let syms = cal.shortWeekdaySymbols
        let first = cal.firstWeekday - 1
        return Array(syms[first...] + syms[..<first])
    }

    /// Days of the shown month, padded with nils so the 1st sits under its weekday.
    private var cells: [Date?] {
        guard let range = cal.range(of: .day, in: .month, for: month) else { return [] }
        let lead = (cal.component(.weekday, from: month) - cal.firstWeekday + 7) % 7
        let days = range.compactMap { cal.date(byAdding: .day, value: $0 - 1, to: month) }
        return Array(repeating: nil, count: lead) + days
    }
}

struct HadithCard: View {
    let entry: PlanEntry
    let hadith: Hadith
    let language: HadithLanguage
    let scale: Double
    let highlighted: Bool
    @State private var copied = false

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            header

            Text(hadith.ara)
                .font(Fonts.arabic(23 * scale))
                .foregroundStyle(Theme.text)
                .lineSpacing(10 * scale)
                .multilineTextAlignment(.trailing)
                .frame(maxWidth: .infinity, alignment: .trailing)
                .environment(\.layoutDirection, .rightToLeft)
                .textSelection(.enabled)
                .accessibilityLabel(Text(hadith.ara))
                .environment(\.locale, Locale(identifier: "ar"))

            GoldDivider()

            Text(hadith.translation(language))
                .font(Fonts.translation(language, 16 * scale))
                .foregroundStyle(Theme.text)
                .lineSpacing(6 * scale)
                .multilineTextAlignment(language.isRightToLeft ? .trailing : .leading)
                .frame(maxWidth: .infinity, alignment: language.isRightToLeft ? .trailing : .leading)
                .textSelection(.enabled)

            footer
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 20)
        .background(
            RoundedRectangle(cornerRadius: 14)
                .fill(Theme.card)
                .shadow(color: .black.opacity(0.08), radius: 8, x: 0, y: 3)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14)
                .stroke(highlighted ? AnyShapeStyle(Theme.goldGradient) : AnyShapeStyle(Theme.cardBorder),
                        lineWidth: highlighted ? 2.5 : 1)
        )
        .overlay(alignment: .top) {
            // Thin gold crown at the top edge of the card.
            Capsule().fill(Theme.goldGradient).frame(width: 64, height: 3).offset(y: -1.5)
                .accessibilityHidden(true)
        }
        .accessibilityElement(children: .contain)
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 10) {
            Text(hadith.reference(language))
                .font(Fonts.display(20 * scale))
                .foregroundStyle(Theme.accentText)
                .accessibilityAddTraits(.isHeader)
            Text("Sahih")
                .font(.system(size: 12 * scale, weight: .bold))
                .foregroundStyle(Theme.goldBright)
                .padding(.horizontal, 8).padding(.vertical, 3)
                .background(Capsule().fill(Theme.green))
                .overlay(Capsule().stroke(Theme.gold.opacity(0.7), lineWidth: 0.75))
                .help("Agreed upon: recorded by both al-Bukhari and Muslim")
                .accessibilityLabel("Grade: Sahih, agreed upon by Bukhari and Muslim")
            Spacer(minLength: 8)
            Text(shortDate(entry.date))
                .font(.system(size: 13 * scale))
                .foregroundStyle(Theme.textSecondary)
                .accessibilityLabel("Received \(shortDate(entry.date))")
        }
    }

    private var footer: some View {
        HStack(spacing: 16) {
            if !hadith.bookName.isEmpty {
                Text(verbatim: "Book \(hadith.book): \(hadith.bookName)" + (hadith.bookHadith > 0 ? "  ·  Hadith \(hadith.bookHadith)" : ""))
                    .font(.system(size: 13 * scale))
                    .foregroundStyle(Theme.textSecondary)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 8)
            Link(destination: hadith.sourceURL) {
                Label { Text(verbatim: "sunnah.com/bukhari:\(hadith.n)") } icon: { Image(systemName: "arrow.up.right.square") }
            }
            .font(.system(size: 13 * scale, weight: .medium))
            .foregroundStyle(Theme.goldText)
            .help("Open this hadith on sunnah.com")
            .accessibilityLabel("Open Sahih al-Bukhari \(hadith.n) on sunnah.com")
            Button(action: copy) {
                Label(copied ? "Copied" : "Copy", systemImage: copied ? "checkmark" : "doc.on.doc")
            }
            .buttonStyle(.borderless)
            .font(.system(size: 13 * scale, weight: .medium))
            .foregroundStyle(Theme.goldText)
            .help("Copy the Arabic, translation and reference")
        }
    }

    private func copy() {
        let text = "\(hadith.ara)\n\n\(hadith.translation(language))\n\n\(hadith.reference(language))\n\(hadith.sourceURL.absoluteString)"
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
        copied = true
        NSAccessibility.post(element: NSApp as Any, notification: .announcementRequested,
                             userInfo: [.announcement: "Copied", .priority: NSAccessibilityPriorityLevel.medium.rawValue])
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { copied = false }
    }
}

// MARK: - Settings

struct SettingsView: View {
    @ObservedObject var model = AppModel.shared

    private let sizes: [(String, Double)] = [("Small", 0.9), ("Default", 1.0), ("Large", 1.15), ("Extra large", 1.3)]

    var body: some View {
        VStack(spacing: 0) {
            PageHeader(title: "Settings", subtitle: "When hadiths arrive, and how they are shown")
            Form {
                Section {
                    Stepper(value: Binding(get: { model.times.count }, set: { model.setTimesPerDay($0) }),
                            in: 1...AppModel.maxTimesPerDay) {
                        LabeledContent("Times per day") {
                            Text("\(model.times.count)").monospacedDigit().foregroundStyle(Theme.text)
                        }
                    }
                    ForEach(model.times.indices, id: \.self) { i in
                        DatePicker("Time \(i + 1)", selection: timeBinding(i), displayedComponents: .hourAndMinute)
                    }
                } header: {
                    sectionHeader("Daily hadith times", icon: "clock")
                }

                Section {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 255), spacing: 10)], spacing: 10) {
                        ForEach(Topic.allCases) { topic in
                            TopicChip(topic: topic, count: Self.topicCounts[topic, default: 0],
                                      selected: model.topics.contains(topic),
                                      locked: model.topics == [topic]) {
                                if model.topics.contains(topic) { model.topics.remove(topic) }
                                else { model.topics.insert(topic) }
                            }
                        }
                    }
                    .padding(.vertical, 4)
                } header: {
                    HStack {
                        sectionHeader("Topics", icon: "square.grid.2x2")
                        Spacer()
                        Button("Select all") { model.topics = Set(Topic.allCases) }
                            .buttonStyle(.borderless)
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(Theme.goldText)
                            .disabled(model.topics.count == Topic.allCases.count)
                    }
                }

                Section {
                    Picker("Translation", selection: $model.languageChoice) {
                        Text("System default (\(HadithLanguage.system.displayName))").tag("system")
                        Divider()
                        ForEach(HadithLanguage.allCases) { lang in
                            Text(lang.displayName).tag(lang.rawValue)
                        }
                    }
                    Picker("Text size", selection: $model.textScale) {
                        ForEach(sizes, id: \.1) { name, value in
                            Text(name).tag(value)
                        }
                    }
                } header: {
                    sectionHeader("Reading", icon: "textformat.size")
                }

                Section {
                    Toggle("Open DailyHadith at login", isOn: $model.launchAtLogin)
                } header: {
                    sectionHeader("General", icon: "gearshape")
                }
            }
            .formStyle(.grouped)
            .scrollContentBackground(.hidden)
        }
    }

    /// How many of the bundled hadiths each topic has.
    static let topicCounts: [Topic: Int] =
        Dictionary(grouping: HadithStore.all.values, by: \.topic).mapValues(\.count)

    private func sectionHeader(_ title: String, icon: String) -> some View {
        Label {
            Text(title).font(Fonts.display(17)).foregroundStyle(Theme.accentText)
        } icon: {
            Image(systemName: icon).foregroundStyle(Theme.goldText)
        }
        .accessibilityAddTraits(.isHeader)
    }

    private func timeBinding(_ i: Int) -> Binding<Date> {
        Binding {
            let m = model.times.indices.contains(i) ? model.times[i] : 12 * 60
            return Calendar.current.date(bySettingHour: m / 60, minute: m % 60, second: 0, of: Date()) ?? Date()
        } set: { date in
            let c = Calendar.current.dateComponents([.hour, .minute], from: date)
            guard model.times.indices.contains(i) else { return }
            model.times[i] = (c.hour ?? 0) * 60 + (c.minute ?? 0)
        }
    }
}

/// One selectable topic in Settings: icon, name and number of hadiths. The last selected
/// topic cannot be turned off, so there is always something to receive.
struct TopicChip: View {
    let topic: Topic
    let count: Int
    let selected: Bool
    let locked: Bool
    let toggle: () -> Void
    @State private var hover = false

    var body: some View {
        Button(action: toggle) {
            HStack(spacing: 10) {
                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 17, weight: .medium))
                    .foregroundStyle(selected ? Theme.goldBright : Theme.textSecondary)
                Image(systemName: topic.icon)
                    .font(.system(size: 14, weight: .medium))
                    .frame(width: 18)
                    .foregroundStyle(selected ? Theme.goldBright : Theme.goldText)
                Text(topic.title)
                    .font(.system(size: 14, weight: selected ? .semibold : .regular))
                    .foregroundStyle(selected ? Color(hex: 0xFBF6E6) : Theme.text)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
                Spacer(minLength: 4)
                Text("\(count)")
                    .font(.system(size: 12, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(selected ? Theme.goldBright : Theme.textSecondary)
            }
            .padding(.horizontal, 12)
            .frame(height: 40)
            .background(RoundedRectangle(cornerRadius: 10)
                .fill(selected ? Theme.green : (hover ? Theme.page.opacity(0.9) : Theme.page)))
            .overlay(RoundedRectangle(cornerRadius: 10)
                .stroke(selected ? Theme.gold.opacity(0.8) : Theme.cardBorder, lineWidth: 1))
            .contentShape(RoundedRectangle(cornerRadius: 10))
        }
        .buttonStyle(.plain)
        .onHover { hover = $0 }
        .disabled(locked)
        .accessibilityLabel("\(topic.title), \(count) hadiths")
        .accessibilityValue(selected ? "selected" : "not selected")
        .accessibilityAddTraits(selected ? [.isSelected] : [])
    }
}

// MARK: - Enable notifications

struct NotificationsView: View {
    @ObservedObject var model = AppModel.shared

    var body: some View {
        VStack(spacing: 0) {
            PageHeader(title: "Enable Notifications", subtitle: "DailyHadith needs your permission to show hadiths")
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    statusCard
                    switch model.authStatus {
                    case .notDetermined:
                        steps(title: "Turn on notifications", items: [
                            "Click **Allow Notifications** above.",
                            "Choose **Allow** in the message from macOS.",
                        ])
                    case .authorized, .provisional:
                        steps(title: "Keep each hadith on screen until you close it", items: [
                            "Click **Open Notification Settings** above.",
                            "Click **DailyHadith**.",
                            "Set the style to **Persistent** (called **Alerts** on older macOS).",
                        ])
                    default:
                        steps(title: "Notifications are turned off. To turn them on:", items: [
                            "Click **Open Notification Settings** above.",
                            "Find **DailyHadith** in the list and click it.",
                            "Turn on **Allow notifications**.",
                            "Choose **Persistent** or **Temporary** as the style.",
                            "Come back here. This page updates by itself.",
                        ])
                    }
                }
                .frame(maxWidth: 760, alignment: .leading)
                .padding(28)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .onAppear { model.refreshAuthorization() }
    }

    private var statusCard: some View {
        let on = model.notificationsOn
        return HStack(alignment: .center, spacing: 18) {
            ZStack {
                Circle().fill(on ? Theme.green : Theme.kiswa)
                Circle().stroke(Theme.goldGradient, lineWidth: 1.5)
                Image(systemName: on ? "bell.fill" : "bell.slash.fill")
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(Theme.goldBright)
            }
            .frame(width: 56, height: 56)
            .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 4) {
                Text(on ? "Notifications are on" : "Notifications are off")
                    .font(Fonts.display(21))
                    .foregroundStyle(Theme.accentText)
                if on, let next = model.nextEntry {
                    Text("Next hadith: \(shortDate(next.date))")
                        .foregroundStyle(Theme.textSecondary)
                }
            }
            .accessibilityElement(children: .combine)

            Spacer(minLength: 12)

            VStack(alignment: .trailing, spacing: 8) {
                switch model.authStatus {
                case .notDetermined:
                    Button("Allow Notifications") { model.requestAuthorization() }
                        .buttonStyle(GreenButtonStyle())
                case .authorized, .provisional:
                    Button("Send a test notification") { model.sendTestNotification() }
                        .buttonStyle(GreenButtonStyle())
                        .help("A random hadith arrives in about 3 seconds")
                default:
                    EmptyView()
                }
                Button("Open Notification Settings") { model.openNotificationSettings() }
                    .buttonStyle(.link)
                    .foregroundStyle(Theme.goldText)
            }
        }
        .padding(20)
        .background(RoundedRectangle(cornerRadius: 14).fill(Theme.card))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Theme.cardBorder))
    }

    private func steps(title: String, items: [String]) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title)
                .font(Fonts.display(17))
                .foregroundStyle(Theme.accentText)
                .accessibilityAddTraits(.isHeader)
            ForEach(items.indices, id: \.self) { i in
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    Text("\(i + 1)")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(Theme.goldBright)
                        .frame(width: 24, height: 24)
                        .background(Circle().fill(Theme.green))
                        .overlay(Circle().stroke(Theme.gold.opacity(0.7), lineWidth: 0.75))
                        .accessibilityHidden(true)
                    Text(.init(items[i]))
                        .foregroundStyle(Theme.text)
                        .accessibilityLabel(Text("Step \(i + 1): ") + Text(.init(items[i])))
                }
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 14).fill(Theme.card))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Theme.cardBorder))
    }
}
