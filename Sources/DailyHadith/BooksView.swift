import SwiftUI

/// Subject books from hadithbd.com: pick a subject and a daily reminder time; the reminder names
/// the next unread book. Read it in the browser, then mark it read here to move to the next one.
struct BooksView: View {
    @ObservedObject var model = AppModel.shared

    var body: some View {
        VStack(spacing: 0) {
            PageHeader(title: tr("বই", "Books"),
                       subtitle: tr("বিষয়ভিত্তিক বই পড়ার দৈনিক রিমাইন্ডার", "A daily reminder to read books by subject"))
            Form {
                Section {
                    Picker(tr("বিষয়", "Subject"), selection: $model.bookCategory) {
                        ForEach(BookStore.categories) { cat in
                            Text(cat.title + " (" + Words.number(BookStore.books(in: cat.id).count) + ")").tag(cat.id)
                        }
                    }
                    Picker(tr("কোন বইয়ের রিমাইন্ডার", "Book to be reminded of"), selection: bookBinding) {
                        ForEach(model.unreadSubjectBooks) { book in
                            Text(book.title).tag(book.slug)
                        }
                    }
                    .disabled(model.currentBook == nil)
                    .help(tr("এই বিষয়ের যে বইটির রিমাইন্ডার চান সেটি বেছে নিন", "Pick the book of this subject the reminder names"))
                    Toggle(tr("প্রতিদিন বই পড়ার রিমাইন্ডার", "Daily book reminder"), isOn: $model.bookReminderOn)
                    DatePicker(tr("রিমাইন্ডারের সময়", "Reminder time"), selection: timeBinding, displayedComponents: .hourAndMinute)
                        .disabled(!model.bookReminderOn)
                } header: {
                    header(tr("রিমাইন্ডার", "Reminder"), icon: "bell")
                }

                Section {
                    currentBookRow
                } header: {
                    header(tr("এখন যে বইটি পড়বেন", "Book to read now"), icon: "book.pages")
                }

                Section {
                    ForEach(model.subjectBooks) { book in
                        BookRow(book: book, read: model.isRead(book), current: book == model.currentBook)
                    }
                } header: {
                    HStack {
                        header(BookStore.category(model.bookCategory)?.title ?? "", icon: "books.vertical")
                        Spacer()
                        Text(progress)
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(Theme.goldText)
                    }
                }
            }
            .formStyle(.grouped)
            .font(.system(size: 14))
            .tint(Theme.accentText)
            .scrollContentBackground(.hidden)
        }
    }

    private var progress: String {
        let read = model.subjectBooks.filter(model.isRead).count
        return tr("\(Words.number(read))/\(Words.number(model.subjectBooks.count))টি পড়া হয়েছে",
                  "\(read) of \(model.subjectBooks.count) read")
    }

    @ViewBuilder private var currentBookRow: some View {
        if let book = model.currentBook {
            VStack(alignment: .leading, spacing: 12) {
                Text(book.title)
                    .font(Fonts.heading(20))
                    .foregroundStyle(Theme.accentText)
                    .fixedSize(horizontal: false, vertical: true)
                Text(book.author)
                    .font(.system(size: 14))
                    .foregroundStyle(Theme.textSecondary)
                HStack(spacing: 12) {
                    Button {
                        model.openBook(book)
                    } label: {
                        Label(tr("বইটি পড়ুন", "Read the book"), systemImage: "arrow.up.right.square")
                    }
                    .buttonStyle(GreenButtonStyle())
                    .help(book.url.absoluteString)
                    Button {
                        model.markRead(book)
                    } label: {
                        Label(tr("পড়া শেষ", "Mark as read"), systemImage: "checkmark")
                    }
                    .buttonStyle(OutlineButtonStyle())
                    .font(.system(size: 14, weight: .semibold))
                    .fixedSize()
                    .help(tr("পড়া শেষ হলে চাপুন, পরের রিমাইন্ডারে পরের বই আসবে", "Mark it read; the next reminder brings the next book"))
                }
                .padding(.top, 2)
            }
            .padding(.vertical, 6)
        } else {
            Label(tr("এই বিষয়ের সব বই পড়া হয়ে গেছে।", "You have read every book in this subject."), systemImage: "checkmark.seal")
                .foregroundStyle(Theme.accentText)
                .padding(.vertical, 6)
        }
    }

    private func header(_ title: String, icon: String) -> some View {
        Label {
            Text(title).font(Fonts.heading(17)).foregroundStyle(Theme.accentText)
        } icon: {
            Image(systemName: icon).foregroundStyle(Theme.goldText)
        }
        .accessibilityAddTraits(.isHeader)
    }

    private var bookBinding: Binding<String> {
        Binding {
            model.currentBook?.slug ?? ""
        } set: { slug in
            if let book = BookStore.book(slug) { model.chooseBook(book) }
        }
    }

    private var timeBinding: Binding<Date> {
        Binding {
            let m = model.bookReminderTime
            return Calendar.current.date(bySettingHour: m / 60, minute: m % 60, second: 0, of: Date()) ?? Date()
        } set: { date in
            let c = Calendar.current.dateComponents([.hour, .minute], from: date)
            model.bookReminderTime = (c.hour ?? 0) * 60 + (c.minute ?? 0)
        }
    }
}

/// One book in the subject list: a read circle (click to mark read or unread), the title and
/// author, and a link that opens the book on hadithbd.com.
private struct BookRow: View {
    @ObservedObject var model = AppModel.shared
    let book: Book
    let read: Bool
    let current: Bool

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            Button {
                read ? model.markUnread(book) : model.markRead(book)
            } label: {
                Image(systemName: read ? "checkmark.circle.fill" : current ? "book.circle" : "circle")
                    .font(.system(size: 19))
                    .foregroundStyle(read ? Theme.accentText : current ? Theme.goldText : Theme.textSecondary)
            }
            .buttonStyle(.plain)
            .help(read ? tr("পড়া হয়নি হিসেবে চিহ্নিত করুন", "Mark as unread") : tr("পড়া হয়েছে হিসেবে চিহ্নিত করুন", "Mark as read"))
            .accessibilityLabel(read ? tr("পড়া হয়েছে", "Read") : tr("পড়া হয়নি", "Not read"))

            VStack(alignment: .leading, spacing: 2) {
                Text(book.title)
                    .font(.system(size: 14, weight: current ? .semibold : .regular))
                    .foregroundStyle(read ? Theme.textSecondary : Theme.text)
                Text(book.author)
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.textSecondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 8)
            if !read {
                Button {
                    model.chooseBook(book)
                } label: {
                    Image(systemName: current ? "bell.fill" : "bell")
                        .font(.system(size: 15))
                        .foregroundStyle(current ? Theme.goldText : Theme.textSecondary)
                }
                .buttonStyle(.plain)
                .help(current ? tr("এই বইটির রিমাইন্ডার আসবে", "The reminder names this book")
                              : tr("এই বইটির রিমাইন্ডার নিন", "Get the reminder for this book"))
                .accessibilityLabel(current ? tr("রিমাইন্ডার এই বইয়ের", "Reminder book") : tr("এই বইটির রিমাইন্ডার নিন", "Get the reminder for this book"))
            }
            Button {
                model.openBook(book)
            } label: {
                Image(systemName: "arrow.up.right.square")
                    .font(.system(size: 15))
                    .foregroundStyle(Theme.goldText)
            }
            .buttonStyle(.plain)
            .help(tr("ব্রাউজারে খুলুন", "Open in browser") + ": " + book.url.absoluteString)
            .accessibilityLabel(tr("\(book.title) ব্রাউজারে খুলুন", "Open \(book.title) in browser"))
        }
        .padding(.vertical, 3)
    }
}
