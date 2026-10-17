import SwiftUI

/// شاشة «إضافة أشخاص للمشاركة»: البحث أو الاختيار من جهات الاتصال، تحديد صلة القرابة
/// والصلاحية والتنبيهات المتبادلة، واقتراحات سريعة، ثم إرسال دعوة المشاركة.
struct AddPartnerView: View {
    let model: CaregiverModel
    /// معرّف الحساب السحابي واسم المريض؛ لازمان لتسجيل الدعوة سحابياً ليصل القريب إشعار بها.
    var cloudUID: String? = nil
    var patientName: String = ""

    @Environment(\.dismiss) private var dismiss
    @Environment(LocationShareService.self) private var locationShare: LocationShareService?

    @State private var query = ""
    @State private var selectedName = ""
    @State private var selectedContact = ""
    @State private var relation: CaregiverRelation = .son
    @State private var role: CaregiverRole = .viewOnly
    @State private var mutualAlerts = true
    @State private var isPickingContact = false
    /// الشريك الذي أُضيف للتو، لعرض نافذة التأكيد قبل العودة.
    @State private var addedCaregiver: Caregiver?
    /// رمز الربط المُنشأ مع الدعوة، لإرساله للقريب برسالة أو مشاركته.
    @State private var addedInvite: InviteCode?
    @State private var isSending = false
    @State private var sendError: String?
    @FocusState private var focusedField: Field?

    enum Field { case search, name }

    private var hasSelection: Bool { !selectedName.isEmpty || !selectedContact.isEmpty }
    private var canSend: Bool { !selectedName.trimmingCharacters(in: .whitespaces).isEmpty }

    /// لا توجد جهات اتصال مقترحة مسبقاً؛ يختار المستخدم من جهات اتصاله أو يدعو برقم/بريد مباشرة.
    private var filteredSuggestions: [SuggestedContact] { [] }

    /// هل تبدو قيمة البحث رقم جوال أو بريداً إلكترونياً يمكن دعوته مباشرة؟
    private var queryLooksLikeContact: Bool {
        let trimmed = query.trimmingCharacters(in: .whitespaces)
        let digits = trimmed.filter(\.isNumber).count
        return trimmed.contains("@") || digits >= 7
    }

    var body: some View {
        ZStack {
            AmbientBackground()

            ScrollView {
                VStack(spacing: JorahMetrics.cardSpacing) {
                    SearchInviteField(
                        query: $query,
                        isFocused: $focusedField,
                        onPickFromContacts: { isPickingContact = true }
                    )

                    if hasSelection {
                        SelectedPersonCard(
                            name: $selectedName,
                            contact: selectedContact,
                            relation: relation,
                            nameFocus: $focusedField,
                            onClear: clearSelection
                        )
                        .transition(.opacity.combined(with: .move(edge: .top)))
                    }

                    FormCard(title: "صلة القرابة", symbolName: "heart.circle.fill", tint: JorahColor.alert) {
                        RelationChips(selection: $relation)
                    }

                    PermissionsCard(role: $role, mutualAlerts: $mutualAlerts)

                    SuggestionsCard(
                        suggestions: filteredSuggestions,
                        directInvite: queryLooksLikeContact ? query.trimmingCharacters(in: .whitespaces) : nil,
                        isInvited: model.isInvited,
                        onSelect: select,
                        onInviteDirectly: inviteDirectly
                    )
                }
                .padding(.horizontal, JorahMetrics.screenMargin)
                .padding(.vertical, 8)
                .frame(maxWidth: 560)
                .frame(maxWidth: .infinity)
                .animation(.spring(duration: 0.3), value: hasSelection)
            }
            .scrollDismissesKeyboard(.interactively)
            .scrollIndicators(.hidden)
            .safeAreaInset(edge: .bottom) {
                VStack(spacing: 4) {
                    PrimaryButton(
                        title: isSending ? "جارٍ تجهيز رابط الدعوة…" : "إرسال دعوة المشاركة",
                        symbolName: "paperplane.fill",
                        tint: JorahColor.success,
                        height: 54,
                        cornerRadius: 16
                    ) {
                        Task { await send() }
                    }
                    .disabled(!canSend || isSending)

                    Button("إلغاء") { dismiss() }
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(JorahColor.textSecondary)
                        .frame(minHeight: JorahMetrics.minTouchTarget)
                }
                .padding(.horizontal, JorahMetrics.screenMargin)
                .padding(.top, 8)
                .background(.ultraThinMaterial)
            }
        }
        .navigationTitle("إضافة شريك رعاية")
        .toolbarTitleDisplayMode(.inline)
        // تأكيد الإضافة والخطوة التالية (إرسال رمز الربط)، ثم العودة إلى قائمة الشركاء.
        .centeredModal(item: $addedCaregiver) { caregiver in
            PartnerAddedWindow(caregiver: caregiver, invite: addedInvite, patientName: patientName) {
                addedCaregiver = nil
                dismiss()
            }
        }
        .alert("تعذّر إنشاء رابط الدعوة", isPresented: Binding(
            get: { sendError != nil },
            set: { if !$0 { sendError = nil } }
        )) {
            Button("حسناً", role: .cancel) { sendError = nil }
        } message: {
            Text(sendError ?? "")
        }
        #if os(iOS)
        .sheet(isPresented: $isPickingContact) {
            ContactPickerView { name, contact in
                selectedName = name
                selectedContact = contact
                query = ""
            }
            .ignoresSafeArea()
        }
        #endif
        .tint(JorahColor.tint)
    }

    private func select(_ suggestion: SuggestedContact) {
        focusedField = nil
        withAnimation(.spring(duration: 0.3)) {
            selectedName = suggestion.name
            selectedContact = suggestion.contact
            relation = suggestion.relation
            query = ""
        }
    }

    private func inviteDirectly(_ contact: String) {
        withAnimation(.spring(duration: 0.3)) {
            selectedName = ""
            selectedContact = contact
            query = ""
        }
        focusedField = .name
    }

    private func clearSelection() {
        withAnimation(.spring(duration: 0.3)) {
            selectedName = ""
            selectedContact = ""
        }
    }

    @MainActor
    private func send() async {
        focusedField = nil
        guard canSend, !isSending else { return }
        isSending = true
        defer { isSending = false }

        let caregiver = Caregiver(
            name: selectedName.trimmingCharacters(in: .whitespaces),
            relation: relation,
            phone: selectedContact,
            role: role,
            notifications: CaregiverNotifications(
                doseTaken: mutualAlerts,
                doseLate: mutualAlerts,
                appointments: mutualAlerts,
                safeZoneExit: true
            ),
            status: .pending
        )
        // مع حساب سحابي: يُنشأ رمز ربط ويُسجَّل سحابياً، وإن كان المدخل بريداً تُسجَّل دعوة موجّهة
        // تظهر للقريب داخل التطبيق فور دخوله بذلك البريد.
        if let cloudUID, let locationShare, locationShare.isAvailable {
            let invite = InviteCode.generate(role: role)
            do {
                try await locationShare.registerInvite(invite, patientUID: cloudUID, patientName: patientName)
                try await locationShare.registerPartnerInvite(
                    contact: selectedContact,
                    patientUID: cloudUID,
                    patientName: patientName,
                    relation: relation.title,
                    invite: invite
                )
                addedInvite = invite
            } catch {
                sendError = error.localizedDescription
                return
            }
        }
        model.add(caregiver)
        addedCaregiver = caregiver
    }
}

// MARK: - البحث

/// حقل البحث بالاسم أو البريد أو الجوال، مع زر الاختيار السريع من جهات الاتصال.
private struct SearchInviteField: View {
    @Binding var query: String
    var isFocused: FocusState<AddPartnerView.Field?>.Binding
    let onPickFromContacts: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .font(.body)
                .foregroundStyle(JorahColor.textSecondary)
                .frame(width: 24)
            TextField("ابحث بالاسم، البريد الإلكتروني، أو رقم الجوال", text: $query)
                .font(.body)
                .foregroundStyle(JorahColor.textPrimary)
                .focused(isFocused, equals: .search)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .adaptiveTextDirection(for: query)
            if !query.isEmpty {
                IconButton(symbolName: "xmark.circle.fill", label: "مسح البحث", tint: JorahColor.textSecondary) {
                    query = ""
                }
                .padding(.trailing, -10)
            }
            #if os(iOS)
            IconButton(symbolName: "person.crop.circle.badge.plus", label: "اختيار من جهات الاتصال", tint: JorahColor.tint) {
                onPickFromContacts()
            }
            .padding(.trailing, -10)
            #endif
        }
        .padding(.horizontal, 14)
        .frame(height: 50)
        .glassCard(cornerRadius: JorahMetrics.innerCornerRadius)
    }
}

/// بطاقة الشخص المختار، مع حقل اسم عند الدعوة برقم أو بريد مباشرة.
private struct SelectedPersonCard: View {
    @Binding var name: String
    let contact: String
    let relation: CaregiverRelation
    var nameFocus: FocusState<AddPartnerView.Field?>.Binding
    let onClear: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            CaregiverAvatar(initial: name.isEmpty ? "؟" : String(name.prefix(1)), isActive: false, size: 48)

            VStack(alignment: .leading, spacing: 4) {
                if name.isEmpty {
                    TextField("اكتب اسم الشخص", text: $name)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(JorahColor.textPrimary)
                        .focused(nameFocus, equals: .name)
                        .adaptiveTextDirection(for: name)
                } else {
                    Text(name)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(JorahColor.textPrimary)
                }
                HStack(spacing: 4) {
                    if !contact.isEmpty {
                        Text(contact)
                            .monospacedDigit()
                        Text("•")
                    }
                    Text(relation.title)
                }
                .font(.caption)
                .foregroundStyle(JorahColor.textSecondary)
                .lineLimit(1)
            }

            Spacer()

            IconButton(symbolName: "xmark.circle.fill", label: "إلغاء الاختيار", tint: JorahColor.textSecondary, action: onClear)
        }
        .padding(12)
        .glassCard(cornerRadius: 16)
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(JorahColor.success.opacity(0.5), lineWidth: 1.5)
        )
    }
}

// MARK: - القرابة والصلاحيات

/// رقائق أفقية لاختيار صلة القرابة بسرعة.
private struct RelationChips: View {
    @Binding var selection: CaregiverRelation

    var body: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 8) {
                ForEach(CaregiverRelation.allCases) { option in
                    let isSelected = option == selection
                    Button {
                        withAnimation(.spring(duration: 0.25)) { selection = option }
                    } label: {
                        Label(option.title, systemImage: option.symbolName)
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(isSelected ? .white : JorahColor.textPrimary)
                            .lineLimit(1)
                            .padding(.horizontal, 14)
                            .frame(height: JorahMetrics.minTouchTarget)
                            .background(
                                isSelected ? AnyShapeStyle(JorahColor.alert) : AnyShapeStyle(Color.primary.opacity(0.06)),
                                in: Capsule()
                            )
                    }
                    .buttonStyle(.pressable)
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                }
            }
            .padding(.vertical, 4)
        }
        .scrollIndicators(.hidden)
        .contentMargins(.horizontal, JorahMetrics.cardPadding, for: .scrollContent)
        .padding(.horizontal, -JorahMetrics.cardPadding)
    }
}

/// صلاحيات الوصول والتحكم بأزرار اختيار، ومفتاح التنبيهات المتبادلة.
private struct PermissionsCard: View {
    @Binding var role: CaregiverRole
    @Binding var mutualAlerts: Bool

    var body: some View {
        FormCard(title: "صلاحيات الوصول والتحكم", symbolName: "lock.shield.fill", tint: JorahColor.appointment) {
            RoleOption(
                title: "متابعة فقط",
                subtitle: "رؤية المواعيد وتناول الأدوية دون تعديل",
                symbolName: "eye",
                isSelected: role == .viewOnly
            ) { role = .viewOnly }
            FormDivider()
            RoleOption(
                title: "مشاركة موسعة (قيد التطوير)",
                subtitle: "التعديل من حساب الشريك غير متاح بعد؛ المشاركة الحالية للقراءة",
                symbolName: "gearshape",
                isSelected: role == .editor
            ) { role = .editor }
            FormDivider()
            Toggle(isOn: $mutualAlerts) {
                HStack(alignment: .top, spacing: 10) {
                    Image(systemName: "alarm")
                        .font(.body)
                        .foregroundStyle(JorahColor.warning)
                        .frame(width: 24)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("تنبيهات متبادلة")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(JorahColor.textPrimary)
                        Text("أرسل له تنبيهاً عندما أتناول جرعتي أو أفوّت موعداً")
                            .font(.caption)
                            .foregroundStyle(JorahColor.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .tint(JorahColor.success)
            .frame(minHeight: JorahMetrics.minTouchTarget)
        }
    }
}

/// خيار صلاحية بزر اختيار دائري.
private struct RoleOption: View {
    let title: LocalizedStringKey
    let subtitle: LocalizedStringKey
    let symbolName: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button {
            withAnimation(.spring(duration: 0.25)) { action() }
        } label: {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: isSelected ? "largecircle.fill.circle" : "circle")
                    .font(.title3)
                    .foregroundStyle(isSelected ? JorahColor.success : JorahColor.textSecondary)
                    .frame(width: 24)
                VStack(alignment: .leading, spacing: 2) {
                    Label(title, systemImage: symbolName)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(JorahColor.textPrimary)
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(JorahColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
            .padding(.vertical, 6)
            .frame(minHeight: JorahMetrics.minTouchTarget)
            .contentShape(Rectangle())
        }
        .buttonStyle(.pressable)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

// MARK: - الاقتراحات

/// جهات الاتصال المقترحة وخيار الدعوة المباشرة برقم أو بريد مكتوب.
private struct SuggestionsCard: View {
    let suggestions: [SuggestedContact]
    let directInvite: String?
    let isInvited: (SuggestedContact) -> Bool
    let onSelect: (SuggestedContact) -> Void
    let onInviteDirectly: (String) -> Void

    var body: some View {
        FormCard(title: "دعوة مباشرة", symbolName: "paperplane.fill", tint: JorahColor.success) {
            if let directInvite {
                Button {
                    onInviteDirectly(directInvite)
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: "paperplane.circle.fill")
                            .font(.title2)
                            .foregroundStyle(JorahColor.success)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("دعوة \(directInvite)")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(JorahColor.textPrimary)
                                .lineLimit(1)
                            Text("إرسال دعوة مباشرة إلى هذا الرقم أو البريد")
                                .font(.caption)
                                .foregroundStyle(JorahColor.textSecondary)
                        }
                        Spacer()
                        Image(systemName: "chevron.left")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(JorahColor.textSecondary)
                    }
                    .frame(minHeight: 56)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.pressable)
                if !suggestions.isEmpty { FormDivider() }
            }

            if suggestions.isEmpty && directInvite == nil {
                Text("اكتب رقم جوال أو بريداً إلكترونياً لإرسال دعوة مباشرة، أو اختر الشخص من جهات الاتصال.")
                    .font(.footnote)
                    .foregroundStyle(JorahColor.textSecondary)
                    .frame(maxWidth: .infinity, minHeight: 56)
                    .multilineTextAlignment(.center)
            }

            ForEach(Array(suggestions.enumerated()), id: \.element.id) { index, suggestion in
                SuggestionRow(suggestion: suggestion, isInvited: isInvited(suggestion)) {
                    onSelect(suggestion)
                }
                if index < suggestions.count - 1 { FormDivider() }
            }
        }
    }
}

/// صف جهة اتصال مقترحة بزر «إضافة» أو حالة «تمت الدعوة».
private struct SuggestionRow: View {
    let suggestion: SuggestedContact
    let isInvited: Bool
    let onAdd: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            CaregiverAvatar(initial: String(suggestion.name.prefix(1)), isActive: !isInvited, size: 40)
            VStack(alignment: .leading, spacing: 2) {
                Text(suggestion.name)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(JorahColor.textPrimary)
                Text("\(suggestion.relation.title) • \(suggestion.contact)")
                    .font(.caption)
                    .foregroundStyle(JorahColor.textSecondary)
                    .lineLimit(1)
            }
            Spacer()
            if isInvited {
                Label("تمت الدعوة", systemImage: "hourglass")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(JorahColor.warning)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(JorahColor.warning.opacity(0.14), in: Capsule())
            } else {
                Button {
                    onAdd()
                } label: {
                    Label("إضافة", systemImage: "plus")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 12)
                        .frame(height: 32)
                        .background(JorahColor.success, in: Capsule())
                }
                .buttonStyle(.pressable)
            }
        }
        .frame(minHeight: 56)
    }
}

#Preview {
    NavigationStack {
        AddPartnerView(model: CaregiverModel(defaults: UserDefaults(suiteName: "preview") ?? .standard))
    }
    .environment(\.layoutDirection, .rightToLeft)
    .environment(\.locale, Locale(identifier: "ar"))
    .preferredColorScheme(.dark)
}
