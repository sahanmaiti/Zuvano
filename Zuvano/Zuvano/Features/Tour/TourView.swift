import SwiftUI

/// The Tour (D3; Figma `8:232` Welcome, `31:3380` Pick what to add, `31:3478` Your picnic): a practice run
/// with Maya's example. Everything stays in this view's memory: nothing reaches EventKit or SwiftData.
struct TourView: View {
    enum Exit { case home, paste(String), photo, typeText }

    /// Set once the Tour is finished or skipped. UI tests pass `-zuvano.tourSeen YES`.
    static let seenKey = "zuvano.tourSeen"

    let onFinish: (Exit) -> Void
    @State private var path: [TourStep]
    @State private var event = TourItem.event
    @State private var reminder = TourItem.reminder
    /// The edit in progress, shared by Edit example and its title field.
    @State private var pending = TourItem.event
    /// The title being typed; set each time the field opens so it never starts from a stale value.
    @State private var typedTitle = ""

    init(startsWithPractice: Bool = false, onFinish: @escaping (Exit) -> Void) {
        self.onFinish = onFinish
        _path = State(initialValue: startsWithPractice ? [.pick] : [])
    }

    var body: some View {
        NavigationStack(path: $path) {
            TourWelcomeView(onTry: { path.append(.pick) }, onSkip: { onFinish(.home) })
                .navigationDestination(for: TourStep.self) { destination($0) }
        }
        .tint(ZuvanoColors.accent)
    }

    @ViewBuilder
    private func destination(_ step: TourStep) -> some View {
        switch step {
        case .pick:
            TourPickView(
                event: $event,
                reminder: $reminder,
                onBack: { path.removeLast() },
                onSkip: { onFinish(.home) },
                onEdit: { kind in
                    pending = item(kind).wrappedValue
                    path.append(.edit(kind))
                },
                onAdd: { path.append(.yourTurn) }
            )
        case .edit:
            TourEditView(
                item: $pending,
                onCancel: { path.removeLast() },
                onEditTitle: {
                    typedTitle = pending.title
                    path.append(.title(pending.kind))
                },
                onApply: {
                    commit()
                    path.removeLast()
                }
            )
        case .title:
            TourTitleView(
                item: pending,
                title: $typedTitle,
                onCancel: { path.removeLast(2) },
                onTime: { title in
                    pending.title = title
                    path.removeLast()
                },
                onSave: { title in
                    pending.title = title
                    commit()
                    path.removeLast(2)
                }
            )
        case .yourTurn:
            TourYourTurnView(
                items: [event, reminder].filter(\.isIncluded),
                onBack: { path.removeLast() },
                onFinish: onFinish
            )
        }
    }

    private func item(_ kind: ActionKind) -> Binding<TourItem> {
        kind == .calendarEvent ? $event : $reminder
    }

    private func commit() {
        item(pending.kind).wrappedValue = pending
    }
}

enum TourStep: Hashable {
    case pick, edit(ActionKind), title(ActionKind), yourTurn
}

/// One practice item. Times are labels only: the Tour never builds dates or drafts.
struct TourItem: Equatable {
    let kind: ActionKind
    var title: String
    var time: String
    var isIncluded = true
    let titleOptions: [String]
    let timeOptions: [String]

    static let titleLimit = 32

    static let event = TourItem(
        kind: .calendarEvent,
        title: "Picnic with Maya",
        time: "Sunday at 12:00 PM",
        titleOptions: ["Picnic with Maya", "Sunday picnic"],
        timeOptions: ["Sunday at 12:00 PM", "Sunday at 12:30 PM", "Sunday at 1:00 PM", "Sunday at 1:30 PM"]
    )

    static let reminder = TourItem(
        kind: .reminder,
        title: "Bring cherries",
        time: "Sunday",
        titleOptions: ["Bring cherries", "Pick up cherries"],
        timeOptions: ["Sunday", "Saturday", "Sunday at 10:00 AM", "Sunday at 11:00 AM"]
    )

    var isEvent: Bool { kind == .calendarEvent }
    var destination: String { isEvent ? "Calendar" : "Reminders" }
}

// MARK: - Welcome

private struct TourWelcomeView: View {
    let onTry: () -> Void
    let onSkip: () -> Void

    var body: some View {
        TourPage(step: 1, onSkip: onSkip) {
            Text("Zuvano")
                .zuvanoTextStyle(.section)
                .foregroundStyle(ZuvanoColors.ink)
                .accessibilityAddTraits(.isHeader)
        } content: {
            VStack(spacing: 0) {
                art
                    .padding(.top, 16)
                TourHeadline(plain: "From chat", italic: "to a plan.")
                    .tourEntrance(delay: 0.05)
                    .padding(.top, 27)
                Text("Turn messages and screenshots into calendar events and reminders.")
                    .zuvanoTextStyle(.copy)
                    .foregroundStyle(ZuvanoColors.body)
                    .multilineTextAlignment(.center)
                    // Figma breaks these lines by hand; this width reproduces the break.
                    .frame(maxWidth: 300)
                    .tourEntrance(delay: 0.09, offset: 0)
                    .padding(.top, 19)
            }
        } footer: {
            VStack(spacing: 11) {
                Button("Try the example", action: onTry)
                    .buttonStyle(ZuvanoPrimaryButtonStyle())
                    .tourEntrance(delay: 0.12)
                ZuvanoPrivacyNote()
                    .tourEntrance(delay: 0.12, offset: 0)
            }
        }
    }

    /// Figma: a photo print tilted 5° left, a cherry sticker on its corner, and Maya's message tilted 3° right.
    private var art: some View {
        ZStack(alignment: .top) {
            TourPhotoPrint()
                .rotationEffect(.degrees(-5))
                .tourEntrance(delay: 0, offset: 8, scale: 0.96, rotation: 4)
                .offset(x: -2)
                .padding(.top, 13)
            TourCherries()
                .tourEntrance(delay: 0.09, offset: 0, scale: 0.9)
                .offset(x: 122, y: 3)
            TourMessageCard(context: "now", highlights: false)
                .frame(width: 320)
                .rotationEffect(.degrees(3))
                .tourEntrance(delay: 0.17, offset: 16, scale: 0.96)
                .padding(.top, 218)
        }
        .padding(.bottom, 8)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Example message from Maya: Picnic on Sunday at noon? Can you bring the cherries?")
    }
}

// MARK: - Pick what to add

private struct TourPickView: View {
    @Binding var event: TourItem
    @Binding var reminder: TourItem
    let onBack: () -> Void
    let onSkip: () -> Void
    let onEdit: (ActionKind) -> Void
    let onAdd: () -> Void

    private var count: Int { [event, reminder].filter(\.isIncluded).count }

    var body: some View {
        TourPage(step: 2, onSkip: onSkip) {
            ZuvanoCircularButton(systemImage: "chevron.left", action: onBack)
                .accessibilityLabel("Back")
        } content: {
            VStack(spacing: 0) {
                TourMessageCard(context: "Example", highlights: true)
                    .padding(.top, 31)
                VStack(spacing: 12) {
                    row($event)
                    row($reminder)
                }
                .padding(.top, 24)
                TourHeadline(plain: "Pick what", italic: "to add.")
                    .padding(.top, 35)
                Text("Tap an item to edit it. Tap a checkmark to leave something out.")
                    .zuvanoTextStyle(.copy)
                    .foregroundStyle(ZuvanoColors.body)
                    .multilineTextAlignment(.center)
                    // Figma breaks these lines by hand; this width reproduces the break.
                    .frame(maxWidth: 300)
                    .padding(.top, 19)
            }
        } footer: {
            VStack(spacing: 16) {
                Button(count == 1 ? "Add 1 item" : "Add \(count) items", action: onAdd)
                    .buttonStyle(ZuvanoPrimaryButtonStyle(isEnabled: count > 0))
                    .disabled(count == 0)
                Text("Example only. Nothing will be saved.")
                    .zuvanoTextStyle(.meta)
                    .foregroundStyle(ZuvanoColors.body)
                    .multilineTextAlignment(.center)
            }
        }
    }

    private func row(_ item: Binding<TourItem>) -> some View {
        let value = item.wrappedValue
        return HStack(spacing: 0) {
            Button { onEdit(value.kind) } label: {
                HStack(spacing: 12) {
                    ZuvanoKindBadge(kind: value.kind)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(value.title)
                            .zuvanoTextStyle(.button)
                            .foregroundStyle(ZuvanoColors.ink)
                        Text(value.time)
                            .zuvanoTextStyle(.caption)
                            .foregroundStyle(ZuvanoColors.body)
                    }
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(.vertical, 11)
                .contentShape(Rectangle())
            }
            .buttonStyle(ZuvanoCardButtonStyle())
            .accessibilityLabel("\(value.title), \(value.time). \(value.isEvent ? "Calendar event" : "Reminder").")
            .accessibilityHint("Edits this example.")

            Button { item.wrappedValue.isIncluded.toggle() } label: {
                ZuvanoSelectionMark(isSelected: value.isIncluded)
                    .frame(width: 56, height: 60)
                    .contentShape(Rectangle())
            }
            .buttonStyle(ZuvanoCardButtonStyle())
            .accessibilityLabel("Include \(value.title)")
            .accessibilityValue(value.isIncluded ? "Included" : "Left out")
            .accessibilityAddTraits(value.isIncluded ? .isSelected : [])
            .zuvanoFeedback(.selection, trigger: value.isIncluded)
        }
        .opacity(value.isIncluded ? 1 : 0.55)
        .padding(.leading, 13)
        .padding(.trailing, 7)
        .padding(.vertical, 7)
        .background(ZuvanoColors.card, in: RoundedRectangle(cornerRadius: ZuvanoRadius.card, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: ZuvanoRadius.card, style: .continuous)
                .strokeBorder(ZuvanoColors.line, lineWidth: 0.8)
        }
        .zuvanoShadow(.card)
        .animation(ZuvanoMotion.selection, value: value.isIncluded)
    }
}

// MARK: - Now it's your turn

private struct TourYourTurnView: View {
    let items: [TourItem]
    let onBack: () -> Void
    let onFinish: (TourView.Exit) -> Void

    var body: some View {
        TourPage(step: 3, onSkip: nil) {
            ZuvanoCircularButton(systemImage: "chevron.left", action: onBack)
                .accessibilityLabel("Back")
        } content: {
            VStack(spacing: 0) {
                card
                    .padding(.top, 22)
                TourHeadline(plain: "Now it’s", italic: "your turn.")
                    .padding(.top, 8)
                Text("That was practice. Nothing was saved.")
                    .zuvanoTextStyle(.meta)
                    .foregroundStyle(ZuvanoColors.body)
                    .multilineTextAlignment(.center)
                    .padding(.top, 10)
            }
        } footer: {
            VStack(spacing: 4) {
                CaptureActions(
                    onPaste: { onFinish(.paste($0)) },
                    onChoosePhoto: { onFinish(.photo) },
                    onEnterText: { onFinish(.typeText) }
                )
                Button("Go to Home") { onFinish(.home) }
                    .buttonStyle(ZuvanoTextButtonStyle())
            }
        }
    }

    /// Figma: the photo print again, tilted 4° left, now listing what the practice "added".
    private var card: some View {
        VStack(alignment: .leading, spacing: 0) {
            Image("PicnicAtTheLake")
                .resizable()
                .scaledToFill()
                .frame(width: 284, height: 146)
                .clipShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
                .overlay(alignment: .bottomTrailing) {
                    TourCherries().offset(x: 24, y: -4)
                }
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(items.enumerated()), id: \.element.kind) { index, item in
                    if index > 0 {
                        Line()
                            .stroke(ZuvanoColors.line, style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
                            .frame(height: 1)
                            .padding(.vertical, 10)
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text(item.destination)
                            .zuvanoTextStyle(.meta)
                            .foregroundStyle(item.isEvent ? ZuvanoColors.event : ZuvanoColors.link)
                        Text(item.title)
                            .zuvanoTextStyle(.lead)
                            .foregroundStyle(ZuvanoColors.ink)
                        Text(item.time)
                            .zuvanoTextStyle(.caption)
                            .foregroundStyle(ZuvanoColors.body)
                    }
                }
            }
            .padding(.horizontal, 12)
            .padding(.top, 13)
            .padding(.bottom, 14)
        }
        .padding(9)
        .frame(width: 302)
        .background(ZuvanoColors.card, in: RoundedRectangle(cornerRadius: ZuvanoRadius.card, style: .continuous))
        .zuvanoShadow(.print)
        .rotationEffect(.degrees(-4))
        .padding(.vertical, 12)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(
            "Practice result. " + items.map { "\($0.destination): \($0.title), \($0.time)." }.joined(separator: " ")
        )
    }

    private nonisolated struct Line: Shape {
        func path(in rect: CGRect) -> Path {
            Path { $0.move(to: CGPoint(x: 0, y: rect.midY)); $0.addLine(to: CGPoint(x: rect.maxX, y: rect.midY)) }
        }
    }
}

// MARK: - Shared pieces

/// Top bar, scrolling content and a pinned footer that joins the scroll at accessibility sizes.
private struct TourPage<Leading: View, Content: View, Footer: View>: View {
    let step: Int
    let onSkip: (() -> Void)?
    @ViewBuilder let leading: Leading
    @ViewBuilder let content: Content
    @ViewBuilder let footer: Footer
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                content
                if typeSize.isAccessibilitySize {
                    footer.padding(.top, 32)
                }
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 16)
        }
        .scrollBounceBehavior(.basedOnSize)
        .background(ZuvanoColors.paper)
        .toolbar(.hidden, for: .navigationBar)
        .safeAreaInset(edge: .top, spacing: 0) {
            topBar.background(ZuvanoColors.paper)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if !typeSize.isAccessibilitySize {
                footer
                    .padding(.horizontal, 24)
                    .padding(.top, 8)
                    .padding(.bottom, 6)
                    .background(ZuvanoColors.paper)
            }
        }
    }

    private var topBar: some View {
        ZStack {
            if !typeSize.isAccessibilitySize {
                TourStepDots(current: step)
            }
            HStack {
                leading
                Spacer()
                if let onSkip {
                    Button(action: onSkip) {
                        Text("Skip").frame(minWidth: 68)
                    }
                    .buttonStyle(ZuvanoTextButtonStyle())
                    .accessibilityHint("Closes the introduction.")
                }
            }
        }
        .padding(.leading, 22)
        .padding(.trailing, 17)
        .padding(.top, 7)
    }
}

/// Step 1 of 3 (Figma "Step N of 3"): the current step is a 24 pt pill, the others 7 pt dots.
private struct TourStepDots: View {
    let current: Int

    var body: some View {
        HStack(spacing: 6) {
            ForEach(1...3, id: \.self) { step in
                Capsule()
                    .fill(step == current ? ZuvanoColors.primary : ZuvanoColors.hint.opacity(0.36))
                    .frame(width: step == current ? 24 : 7, height: 7)
            }
        }
        .frame(width: 100, height: 44)
        .contentShape(Rectangle())
        .accessibilityElement()
        .accessibilityLabel("Step \(current) of 3")
    }
}

private struct TourHeadline: View {
    let plain: String
    let italic: String

    var body: some View {
        VStack(spacing: 0) {
            Text(plain)
                .zuvanoTextStyle(.display)
                .foregroundStyle(ZuvanoColors.ink)
            Text(italic)
                .zuvanoTextStyle(.displayItalic)
                .foregroundStyle(ZuvanoColors.link)
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}

private struct TourPhotoPrint: View {
    var body: some View {
        Image("PicnicAtTheLake")
            .resizable()
            .scaledToFill()
            .frame(width: 284, height: 204)
            .clipShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
            .padding(9)
            .background(ZuvanoColors.card, in: RoundedRectangle(cornerRadius: ZuvanoRadius.card, style: .continuous))
            .zuvanoShadow(.print)
    }
}

private struct TourCherries: View {
    var body: some View {
        Image("Cherries")
            .resizable()
            .scaledToFit()
            .frame(width: 90, height: 84.6)
            .zuvanoShadow(.card)
    }
}

/// Maya's message (Figma "Message from Maya"). On Pick, the plan phrases take their destination colors.
private struct TourMessageCard: View {
    let context: String
    let highlights: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 11) {
            HStack(spacing: 9) {
                Text("M")
                    .zuvanoTextStyle(.button)
                    .foregroundStyle(ZuvanoColors.event)
                    .padding(4)
                    .frame(minWidth: 31, minHeight: 31)
                    .background(Circle().fill(ZuvanoColors.eventSurface))
                Text("Maya")
                    .zuvanoTextStyle(.button)
                    .foregroundStyle(ZuvanoColors.ink)
                Spacer(minLength: 8)
                Text(context)
                    .zuvanoTextStyle(.meta)
                    .foregroundStyle(ZuvanoColors.body)
            }
            VStack(alignment: .leading, spacing: 3) {
                Text("Picnic on \(phrase("Sunday at noon", ZuvanoColors.event))?")
                Text("Can you \(phrase("bring the cherries", ZuvanoColors.link))?")
            }
            .zuvanoTextStyle(.copy)
            .foregroundStyle(ZuvanoColors.ink)
            .padding(.leading, 1)
        }
        .padding(.horizontal, 16)
        .padding(.top, 14)
        .padding(.bottom, 20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(ZuvanoColors.card, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .strokeBorder(ZuvanoColors.line, lineWidth: 0.8)
        }
        .zuvanoShadow(highlights ? .card : .print)
        .accessibilityElement(children: .combine)
    }

    private func phrase(_ text: String, _ color: Color) -> AttributedString {
        var string = AttributedString(text)
        if highlights {
            string.foregroundColor = color
            string.font = ZuvanoTextStyle.button.font
        }
        return string
    }
}

/// Figma Welcome entrance (`8:232` timeline): each group fades in, rises and settles once, staggered.
private struct TourEntrance: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var appeared = false
    let delay: Double
    let offset: CGFloat
    let scale: CGFloat
    let rotation: Double

    func body(content: Content) -> some View {
        let settled = appeared || reduced
        content
            .opacity(appeared ? 1 : 0)
            .scaleEffect(settled ? 1 : scale)
            .rotationEffect(.degrees(settled ? 0 : rotation))
            .offset(y: settled ? 0 : offset)
            .animation((reduced ? ZuvanoMotion.fade : ZuvanoMotion.screen).delay(reduced ? 0 : delay), value: appeared)
            .onAppear { appeared = true }
    }
}

private extension View {
    func tourEntrance(delay: Double, offset: CGFloat = 8, scale: CGFloat = 1, rotation: Double = 0) -> some View {
        modifier(TourEntrance(delay: delay, offset: offset, scale: scale, rotation: rotation))
    }
}
