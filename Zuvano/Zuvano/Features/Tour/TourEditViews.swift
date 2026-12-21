import SwiftUI

/// Edit example (Figma `31:3547` event, `31:3612` reminder): pick a title and time from fixed choices.
/// Changes apply only to the practice item.
struct TourEditView: View {
    @Binding var item: TourItem
    let onCancel: () -> Void
    let onEditTitle: () -> Void
    let onApply: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                Button(action: onEditTitle) {
                    HStack(spacing: 14) {
                        ZuvanoKindBadge(kind: item.kind)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(item.title)
                                .zuvanoTextStyle(.lead)
                                .foregroundStyle(ZuvanoColors.ink)
                            Text(item.time)
                                .zuvanoTextStyle(.detail)
                                .foregroundStyle(ZuvanoColors.body)
                        }
                        .multilineTextAlignment(.leading)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .padding(.horizontal, 17)
                    .padding(.vertical, 26)
                    .background(ZuvanoColors.card, in: RoundedRectangle(cornerRadius: ZuvanoRadius.card, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: ZuvanoRadius.card, style: .continuous)
                            .strokeBorder(ZuvanoColors.line, lineWidth: 0.8)
                    }
                    .zuvanoShadow(.card)
                }
                .buttonStyle(ZuvanoCardButtonStyle())
                .accessibilityLabel("\(item.title), \(item.time)")
                .accessibilityHint("Type a different title.")
                .padding(.top, 25)

                section("Choose a title", options: item.titleOptions, selection: $item.title)
                    .padding(.top, 40)
                section(item.isEvent ? "Choose a start time" : "Remind me", options: item.timeOptions, selection: $item.time)
                    .padding(.top, 31)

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
            TourEditTopBar(onCancel: onCancel)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if !typeSize.isAccessibilitySize {
                footer
                    .padding(.horizontal, 24)
                    .padding(.top, 8)
                    .background(ZuvanoColors.paper)
            }
        }
    }

    private var footer: some View {
        VStack(spacing: 10) {
            Button("Apply to example", action: onApply)
                .buttonStyle(ZuvanoPrimaryButtonStyle())
            Text("These changes only affect the example.")
                .zuvanoTextStyle(.meta)
                .foregroundStyle(ZuvanoColors.body)
                .multilineTextAlignment(.center)
        }
    }

    private func section(_ title: String, options: [String], selection: Binding<String>) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .zuvanoTextStyle(.section)
                .foregroundStyle(ZuvanoColors.ink)
                .accessibilityAddTraits(.isHeader)
            ZuvanoGroupedCard {
                ForEach(options, id: \.self) { option in
                    Button { selection.wrappedValue = option } label: {
                        Text(option)
                            .zuvanoTextStyle(.medium)
                            .foregroundStyle(ZuvanoColors.link)
                            .multilineTextAlignment(.leading)
                            .frame(maxWidth: .infinity, minHeight: 48, alignment: .leading)
                            .padding(.leading, 18)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(ZuvanoCardButtonStyle())
                    .accessibilityAddTraits(selection.wrappedValue == option ? .isSelected : [])
                }
            }
            .zuvanoFeedback(.selection, trigger: selection.wrappedValue)
        }
    }
}

/// Practice title (Figma `67:8923`, discard `67:9163`).
struct TourTitleView: View {
    let item: TourItem
    @Binding var title: String
    let onCancel: () -> Void
    let onTime: (String) -> Void
    let onSave: (String) -> Void

    @State private var showDiscard = false
    @FocusState private var focused: Bool

    private var trimmed: String { title.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var canSave: Bool { !trimmed.isEmpty && trimmed != item.title }

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("Title")
                            .zuvanoTextStyle(.caption)
                            .foregroundStyle(ZuvanoColors.body)
                        Spacer()
                        Text("\(title.count) / \(TourItem.titleLimit)")
                            .zuvanoTextStyle(.meta)
                            .foregroundStyle(ZuvanoColors.body)
                            .monospacedDigit()
                    }
                    .accessibilityHidden(true)
                    TextField("Enter a title", text: $title)
                        .zuvanoTextStyle(.medium)
                        .foregroundStyle(ZuvanoColors.ink)
                        .focused($focused)
                        .submitLabel(.done)
                        .onSubmit { if canSave { onSave(trimmed) } }
                        .onChange(of: title) { _, new in
                            if new.count > TourItem.titleLimit { title = String(new.prefix(TourItem.titleLimit)) }
                        }
                        .accessibilityLabel("Title")
                        .accessibilityHint("Up to \(TourItem.titleLimit) characters.")
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 20)
                .background(ZuvanoColors.card, in: RoundedRectangle(cornerRadius: ZuvanoRadius.button, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: ZuvanoRadius.button, style: .continuous)
                        .strokeBorder(focused ? ZuvanoColors.primary : ZuvanoColors.line, lineWidth: focused ? 1.5 : 0.8)
                }
                .contentShape(Rectangle())
                .onTapGesture { focused = true }

                ZuvanoGroupedCard {
                    Button { onTime(trimmed.isEmpty ? item.title : trimmed) } label: {
                        ZuvanoRow(systemImage: "clock", title: "Time", value: item.time, showsChevron: true, minHeight: 58)
                    }
                    .buttonStyle(ZuvanoCardButtonStyle())
                    .accessibilityHint("Choose a different time.")
                }
                .padding(.top, 21)

                ZuvanoNoticeCard(text: "Only this example changes. Nothing will be added to \(item.destination).")
                    .padding(.top, 28)

                Button("Save changes") { onSave(trimmed) }
                    .buttonStyle(ZuvanoPrimaryButtonStyle(isEnabled: canSave))
                    .disabled(!canSave)
                    .padding(.top, 46)
            }
            .padding(.horizontal, 24)
            .padding(.top, 25)
            .padding(.bottom, 24)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(ZuvanoColors.paper)
        .toolbar(.hidden, for: .navigationBar)
        .safeAreaInset(edge: .top, spacing: 0) {
            TourEditTopBar(onCancel: { if trimmed == item.title || trimmed.isEmpty { onCancel() } else { showDiscard = true } })
        }
        .onAppear { focused = true }
        .discardConversationConfirmation(
            isPresented: $showDiscard,
            title: "Discard changes?",
            message: "Your practice item will stay as it was.",
            confirmTitle: "Discard",
            cancelTitle: "Keep editing",
            onDiscard: onCancel
        )
    }
}

/// Cancel and a centered "Edit example" title (Figma `31:3567`, `31:3569`).
private struct TourEditTopBar: View {
    let onCancel: () -> Void

    var body: some View {
        ZStack {
            Text("Edit example")
                .zuvanoTextStyle(.button)
                .foregroundStyle(ZuvanoColors.ink)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 92)
                .accessibilityAddTraits(.isHeader)
            HStack {
                Button("Cancel", action: onCancel)
                    .buttonStyle(ZuvanoTextButtonStyle())
                    .frame(minWidth: 82)
                Spacer()
            }
        }
        .padding(.leading, 10)
        .padding(.top, 6)
        .padding(.bottom, 4)
        .background(ZuvanoColors.paper)
    }
}
