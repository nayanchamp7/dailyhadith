import SwiftUI

/// About: what the app is and its version, then a note from the maker asking for a dua.
struct AboutView: View {
    @ObservedObject var model = AppModel.shared
    @ObservedObject var updater = Updater.shared

    private var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0.0"
    }

    var body: some View {
        VStack(spacing: 0) {
            PageHeader(title: tr("পরিচিতি", "About"),
                       subtitle: tr("অ্যাপ ও নির্মাতা সম্পর্কে", "About the app and its maker"))
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    appCard
                    makerCard
                }
                .frame(maxWidth: 760, alignment: .leading)
                .padding(28)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    private var appCard: some View {
        HStack(alignment: .top, spacing: 20) {
            AppIconView()
                .frame(width: 84, height: 84)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text(verbatim: "DailyHadith")
                        .font(Fonts.display(26))
                        .foregroundStyle(Theme.accentText)
                    Text(tr("ভার্সন ", "Version ") + Words.digits(version))
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Theme.goldText)
                        .padding(.horizontal, 9).padding(.vertical, 3)
                        .background(Capsule().fill(Theme.gold.opacity(0.14)))
                        .overlay(Capsule().stroke(Theme.gold.opacity(0.5), lineWidth: 0.75))
                }
                Text(tr("আপনার বেছে নেওয়া সময়ে প্রতিদিন সহীহ বুখারী থেকে একটি করে হাদিস নোটিফিকেশনে আসে, আরবি মূল পাঠ ও অনুবাদসহ। আপনি চাইলে নির্দিষ্ট বিষয়ের হাদিস বেছে নিতে পারেন।",
                        "Every day, at the times you choose, a hadith from Sahih al-Bukhari arrives as a notification, with the Arabic text and a translation. You can pick the topics you want."))
                    .font(.system(size: 15))
                    .foregroundStyle(Theme.text)
                    .lineSpacing(4)
                    .fixedSize(horizontal: false, vertical: true)
                Text(tr("উৎস: সহীহ আল-বুখারী (\(Words.number(HadithStore.all.count))টি হাদিস) · sunnah.com",
                        "Source: Sahih al-Bukhari (\(HadithStore.all.count) hadiths) · sunnah.com"))
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.textSecondary)
                Divider().padding(.vertical, 4)
                updateSection
            }
        }
        .padding(22)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 14).fill(Theme.card))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Theme.cardBorder))
    }

    /// "আপডেট দেখুন", what the last check found, and the automatic-update switch.
    private var updateSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                Button {
                    updater.check()
                } label: {
                    Label(tr("আপডেট দেখুন", "Check for Updates"), systemImage: "arrow.triangle.2.circlepath")
                }
                .buttonStyle(OutlineButtonStyle())
                .font(.system(size: 14, weight: .semibold))
                .fixedSize()
                .disabled(busy)
                if case .installed = updater.state {
                    Button {
                        updater.restart()
                    } label: {
                        Label(tr("এখনই রিস্টার্ট করুন", "Restart Now"), systemImage: "arrow.clockwise")
                    }
                    .buttonStyle(GreenButtonStyle())
                }
                if busy { ProgressView().controlSize(.small) }
            }
            if let status {
                Text(status)
                    .font(.system(size: 14))
                    .foregroundStyle(isError ? Color.red : Theme.accentText)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Toggle(tr("নতুন ভার্সন এলে নিজে থেকে আপডেট হবে", "Update automatically when a new version is out"),
                   isOn: $updater.automatic)
                .toggleStyle(.checkbox)
                .font(.system(size: 13))
                .foregroundStyle(Theme.textSecondary)
        }
    }

    private var busy: Bool {
        switch updater.state {
        case .checking, .downloading: return true
        default: return false
        }
    }

    private var isError: Bool {
        if case .failed = updater.state { return true }
        return false
    }

    private var status: String? {
        switch updater.state {
        case .idle: return nil
        case .checking: return tr("আপডেট খোঁজা হচ্ছে…", "Checking for updates…")
        case .upToDate: return tr("আপনি সর্বশেষ ভার্সন (\(Words.digits(version))) ব্যবহার করছেন।",
                                  "You have the latest version (\(version)).")
        case .downloading(let v): return tr("নতুন ভার্সন \(Words.digits(v)) নামানো হচ্ছে…", "Downloading version \(v)…")
        case .installed(let v): return tr("ভার্সন \(Words.digits(v)) ইনস্টল হয়েছে। রিস্টার্ট করলে চালু হবে।",
                                          "Version \(v) is installed. It starts after a restart.")
        case .failed(let why): return tr("আপডেট করা যায়নি: ", "Could not update: ") + why
        }
    }

    private var makerCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                Image(systemName: "hands.and.sparkles")
                    .font(.system(size: 18))
                    .foregroundStyle(Theme.goldText)
                    .accessibilityHidden(true)
                Text(tr("নির্মাতার পক্ষ থেকে", "From the maker"))
                    .font(Fonts.heading(19))
                    .foregroundStyle(Theme.accentText)
                    .accessibilityAddTraits(.isHeader)
            }
            Text(tr("এই অ্যাপটি যিনি বানিয়েছেন, তিনি আল্লাহর একজন বান্দা। তাঁর জন্য অন্তর থেকে একটি দোয়া করে দিন, এই দোয়াই তাঁর জন্য যথেষ্ট হবে (ইনশাআল্লাহ)।",
                    "The one who made this app is a servant of Allah. Please make a dua for them from your heart; that dua will be enough for them (Insha'Allah)."))
                .font(.system(size: 17))
                .foregroundStyle(Theme.text)
                .lineSpacing(6)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(22)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 14).fill(Theme.card))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Theme.gold.opacity(0.8), lineWidth: 1.2))
    }
}
