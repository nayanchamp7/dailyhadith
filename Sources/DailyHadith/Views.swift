import SwiftUI
import UserNotifications

struct RootView: View {
    @ObservedObject var model = AppModel.shared

    var body: some View {
        HStack(spacing: 0) {
            Sidebar()
            Rectangle().fill(Theme.gold).frame(width: 1)
            Group {
                switch model.page {
                case .hadiths: HadithListView()
                case .settings: SettingsView()
                case .notifications: NotificationsView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color(nsColor: .windowBackgroundColor))
        }
        .ignoresSafeArea()
        .tint(Theme.green)
        .frame(minWidth: 760, minHeight: 520)
    }
}

/// Dark green sidebar with the three pages.
struct Sidebar: View {
    @ObservedObject var model = AppModel.shared

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Image(systemName: "moon.stars.fill").foregroundStyle(Theme.gold)
                Text("DailyHadith")
                    .font(.system(size: 18, weight: .semibold, design: .serif))
                    .foregroundStyle(Theme.goldLight)
            }
            .padding(.top, 40)
            .padding(.bottom, 18)
            .padding(.horizontal, 10)

            ForEach(Page.allCases) { page in
                Button {
                    model.page = page
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: page.icon)
                            .frame(width: 20)
                            .foregroundStyle(Theme.gold)
                        Text(page.title)
                            .foregroundStyle(.white.opacity(model.page == page ? 1 : 0.8))
                        Spacer()
                        if page == .notifications && model.authStatus != .authorized && model.authStatus != .provisional {
                            Circle().fill(Theme.gold).frame(width: 8, height: 8)
                        }
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 8)
                    .background(
                        RoundedRectangle(cornerRadius: 8)
                            .fill(model.page == page ? Color.white.opacity(0.12) : .clear)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 8)
                            .stroke(model.page == page ? Theme.gold.opacity(0.6) : .clear, lineWidth: 1)
                    )
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            Spacer()
        }
        .padding(.horizontal, 12)
        .frame(width: 240)
        .background(LinearGradient(colors: [Theme.greenDark, Theme.green], startPoint: .top, endPoint: .bottom))
    }
}

// MARK: - Hadith list

struct HadithListView: View {
    @ObservedObject var model = AppModel.shared

    var body: some View {
        VStack(spacing: 0) {
            PageHeader(title: "Hadiths", subtitle: subtitle)
            if model.delivered.isEmpty {
                emptyState
            } else {
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(spacing: 16) {
                            ForEach(model.delivered.reversed()) { entry in
                                if let hadith = HadithStore.all[entry.n] {
                                    HadithCard(entry: entry, hadith: hadith, language: model.language,
                                               highlighted: model.focusedHadith == entry.n)
                                        .id(entry.n)
                                }
                            }
                        }
                        .padding(24)
                    }
                    .onAppear { scroll(proxy) }
                    .onChange(of: model.focusedHadith) { _ in scroll(proxy) }
                }
            }
        }
    }

    private var subtitle: String {
        "\(model.delivered.count) received · Sahih al-Bukhari"
    }

    private func scroll(_ proxy: ScrollViewProxy) {
        guard let n = model.focusedHadith else { return }
        withAnimation { proxy.scrollTo(n, anchor: .top) }
    }

    private var emptyState: some View {
        VStack(spacing: 12) {
            Image(systemName: "book.closed").font(.system(size: 40)).foregroundStyle(Theme.gold)
            Text("No hadith yet").font(.title3.weight(.semibold)).foregroundStyle(Theme.green)
            if let next = model.nextEntry {
                Text("Your first hadith arrives \(next.date.formatted(date: .abbreviated, time: .shortened)).")
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

struct HadithCard: View {
    let entry: PlanEntry
    let hadith: Hadith
    let language: HadithLanguage
    let highlighted: Bool
    @State private var copied = false

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                Text(hadith.reference(language))
                    .font(.headline)
                    .foregroundStyle(Theme.green)
                Text("Sahih")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Theme.greenDark)
                    .padding(.horizontal, 6).padding(.vertical, 2)
                    .background(Capsule().fill(Theme.goldLight))
                Spacer()
                Text(entry.date.formatted(date: .abbreviated, time: .shortened))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Text(hadith.ara)
                .font(.system(size: 20))
                .lineSpacing(8)
                .multilineTextAlignment(.trailing)
                .frame(maxWidth: .infinity, alignment: .trailing)
                .environment(\.layoutDirection, .rightToLeft)
                .textSelection(.enabled)

            GoldDivider()

            Text(hadith.translation(language))
                .font(.system(size: 15))
                .lineSpacing(5)
                .multilineTextAlignment(language.isRightToLeft ? .trailing : .leading)
                .frame(maxWidth: .infinity, alignment: language.isRightToLeft ? .trailing : .leading)
                .textSelection(.enabled)

            HStack(spacing: 14) {
                if !hadith.bookName.isEmpty {
                    Text(verbatim: "Book \(hadith.book): \(hadith.bookName) · Hadith \(hadith.bookHadith)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Link(destination: hadith.sourceURL) {
                    Label { Text(verbatim: "sunnah.com/bukhari:\(hadith.n)") } icon: { Image(systemName: "link") }
                }
                .font(.caption)
                .foregroundStyle(Theme.green)
                Button {
                    copy()
                } label: {
                    Label(copied ? "Copied" : "Copy", systemImage: copied ? "checkmark" : "doc.on.doc")
                }
                .buttonStyle(.borderless)
                .font(.caption)
                .foregroundStyle(Theme.green)
            }
        }
        .padding(20)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(Theme.cardFill)
                .overlay(RoundedRectangle(cornerRadius: 12).fill(Theme.cardTint))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(highlighted ? Theme.gold : Theme.gold.opacity(0.35), lineWidth: highlighted ? 2 : 1)
        )
        .overlay(alignment: .leading) {
            Rectangle().fill(Theme.green).frame(width: 4)
                .clipShape(RoundedRectangle(cornerRadius: 2))
                .padding(.vertical, 12)
        }
    }

    private func copy() {
        let text = "\(hadith.ara)\n\n\(hadith.translation(language))\n\n\(hadith.reference(language))\n\(hadith.sourceURL.absoluteString)"
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
        copied = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { copied = false }
    }
}

// MARK: - Settings

struct SettingsView: View {
    @ObservedObject var model = AppModel.shared

    var body: some View {
        VStack(spacing: 0) {
            PageHeader(title: "Settings", subtitle: "When hadiths arrive and in which language")
            Form {
                Section("Daily hadith times") {
                    Stepper(value: Binding(get: { model.times.count }, set: { model.setTimesPerDay($0) }),
                            in: 1...AppModel.maxTimesPerDay) {
                        Text("Times per day: \(model.times.count)")
                    }
                    ForEach(model.times.indices, id: \.self) { i in
                        DatePicker("Time \(i + 1)", selection: timeBinding(i), displayedComponents: .hourAndMinute)
                    }
                }
                Section("Translation language") {
                    Picker("Language", selection: $model.languageChoice) {
                        Text("System default: \(HadithLanguage.system.displayName)").tag("system")
                        Divider()
                        ForEach(HadithLanguage.allCases) { lang in
                            Text(lang.displayName).tag(lang.rawValue)
                        }
                    }
                }
                Section("General") {
                    Toggle("Open DailyHadith at login", isOn: $model.launchAtLogin)
                }
            }
            .formStyle(.grouped)
        }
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

// MARK: - Enable notifications

struct NotificationsView: View {
    @ObservedObject var model = AppModel.shared

    var body: some View {
        VStack(spacing: 0) {
            PageHeader(title: "Enable Notifications", subtitle: "DailyHadith needs permission to show hadiths")
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    statusRow
                    switch model.authStatus {
                    case .notDetermined:
                        Text("Click the button, then choose **Allow** in the message that appears.")
                        Button("Allow Notifications") { model.requestAuthorization() }
                            .buttonStyle(GreenButtonStyle())
                    case .authorized, .provisional:
                        if let next = model.nextEntry {
                            Text("Next hadith: **\(next.date.formatted(date: .abbreviated, time: .shortened))**")
                        }
                        Button("Send a test notification") { model.sendTestNotification() }
                            .buttonStyle(GreenButtonStyle())
                        steps(title: "To keep each hadith on screen until you close it:", items: [
                            "Open **System Settings › Notifications**.",
                            "Click **DailyHadith**.",
                            "Set the style to **Persistent** (or **Alerts** on older macOS).",
                        ])
                    default:
                        steps(title: "Notifications are turned off. To turn them on:", items: [
                            "Click **Open Notification Settings** below.",
                            "Find **DailyHadith** in the list and click it.",
                            "Turn on **Allow notifications**.",
                            "Choose **Persistent** or **Temporary** as the style.",
                            "Come back here; the status above updates.",
                        ])
                    }
                    Button("Open Notification Settings") { model.openNotificationSettings() }
                        .buttonStyle(.link)
                        .foregroundStyle(Theme.green)
                }
                .padding(24)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .onAppear { model.refreshAuthorization() }
    }

    private var statusRow: some View {
        let on = model.authStatus == .authorized || model.authStatus == .provisional
        return HStack(spacing: 10) {
            Image(systemName: on ? "checkmark.seal.fill" : "bell.slash.fill")
                .font(.title)
                .foregroundStyle(on ? Theme.green : Theme.gold)
            Text(on ? "Notifications are on" : "Notifications are off")
                .font(.title3.weight(.semibold))
        }
    }

    private func steps(title: String, items: [String]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).font(.headline)
            ForEach(items.indices, id: \.self) { i in
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text("\(i + 1)")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(Theme.goldLight)
                        .frame(width: 22, height: 22)
                        .background(Circle().fill(Theme.green))
                    Text(.init(items[i]))
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 10).fill(Theme.cardTint))
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(Theme.gold.opacity(0.35)))
    }
}
