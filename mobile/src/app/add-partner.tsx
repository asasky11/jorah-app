import * as Contacts from 'expo-contacts';
import * as Linking from 'expo-linking';
import { router, useLocalSearchParams } from 'expo-router';
import { useMemo, useState } from 'react';
import { Alert, KeyboardAvoidingView, Platform, Pressable, ScrollView, Share, View } from 'react-native';

import { InviteShareTabs } from '@/components/caregivers/InviteShareTabs';
import { CaregiverAvatar, CaregiverStatusChip, ToggleRow, relationIcons } from '@/components/caregivers/shared';
import { ScreenHeader } from '@/components/ScreenHeader';
import { Card, CardHeader, Chip, Divider, Field, Ionicons, PrimaryButton, SecondaryButton, T } from '@/components/ui';
import { errorMessage, generateInviteCode, inviteLink, isCareShareAvailable, partnerInviteKey, registerInvite, registerPartnerInvite, removeFollower, type InviteCode } from '@/lib/careShare';
import { smsURL } from '@/lib/maps';
import { isoDate, newID, relationTitles, roleShortTitles, type Caregiver, type CaregiverNotifications, type CaregiverRelation, type CaregiverRole } from '@/lib/model';
import { useStore } from '@/lib/store';
import { metrics, useColors } from '@/theme';

const relations: CaregiverRelation[] = ['parent', 'son', 'daughter', 'spouse', 'brother', 'sister', 'professional', 'relative'];

/** بلا `id`: شاشة «إضافة شريك رعاية» (AddPartnerView.swift). مع `id`: تعديل صلاحيات شريك (CaregiverEditorWindow.swift). */
export default function AddPartnerScreen() {
  const { id } = useLocalSearchParams<{ id?: string }>();
  const { snapshot } = useStore();
  const existing = id ? snapshot.caregivers.find((c) => c.id === id) : undefined;
  return existing ? <CaregiverEditor existing={existing} /> : <AddPartner />;
}

// MARK: - إضافة شخص

function AddPartner() {
  const colors = useColors();
  const { snapshot, account, addCaregiver } = useStore();
  const uid = account?.uid ?? null;
  const patientName = snapshot.profile?.name || account?.displayName || '';
  const [query, setQuery] = useState('');
  const [selectedName, setSelectedName] = useState('');
  const [selectedContact, setSelectedContact] = useState('');
  const [relation, setRelation] = useState<CaregiverRelation>('son');
  const [role, setRole] = useState<CaregiverRole>('viewOnly');
  const [mutualAlerts, setMutualAlerts] = useState(true);
  const [isSending, setSending] = useState(false);
  const [added, setAdded] = useState<{ caregiver: Caregiver; invite: InviteCode | null } | null>(null);

  const hasSelection = Boolean(selectedName || selectedContact);
  const canSend = selectedName.trim().length > 0;
  const trimmedQuery = query.trim();
  const queryLooksLikeContact = trimmedQuery.includes('@') || trimmedQuery.replace(/\D/g, '').length >= 7;

  const pickContact = async () => {
    try {
      const contact = await Contacts.Contact.presentPicker();
      if (!contact) return;
      const [name, phones, emails] = await Promise.all([contact.getFullName().catch(() => ''), contact.getPhones().catch(() => []), contact.getEmails().catch(() => [])]);
      setSelectedName(name || '');
      setSelectedContact(phones[0]?.number ?? emails[0]?.address ?? '');
      setQuery('');
    } catch (error) {
      Alert.alert('تعذّر فتح جهات الاتصال', errorMessage(error));
    }
  };

  const send = async () => {
    if (!canSend || isSending) return;
    setSending(true);
    const caregiver: Caregiver = {
      id: newID(),
      name: selectedName.trim(),
      relation,
      phone: selectedContact.trim(),
      role,
      notifications: { doseTaken: mutualAlerts, doseLate: mutualAlerts, appointments: mutualAlerts, safeZoneExit: true },
      status: 'pending',
      addedAt: isoDate(new Date()),
    };
    let invite: InviteCode | null = null;
    // مع حساب سحابي: يُنشأ رمز ربط ويُسجَّل، وإن كان المدخل بريداً تُسجَّل دعوة موجّهة تظهر للقريب داخل التطبيق.
    if (uid && isCareShareAvailable) {
      invite = generateInviteCode(role);
      try {
        await registerInvite(invite, uid, patientName);
        await registerPartnerInvite({ contact: selectedContact, patientUID: uid, patientName, relation: relationTitles[relation], invite });
      } catch (error) {
        setSending(false);
        Alert.alert('تعذّر إنشاء رابط الدعوة', errorMessage(error));
        return;
      }
    }
    addCaregiver(caregiver);
    setSending(false);
    setAdded({ caregiver, invite });
  };

  if (added) return <PartnerAdded caregiver={added.caregiver} invite={added.invite} patientName={patientName} onDone={() => router.back()} />;

  return (
    <KeyboardAvoidingView style={{ flex: 1, backgroundColor: colors.background }} behavior={Platform.OS === 'ios' ? 'padding' : undefined}>
      <ScreenHeader title="إضافة شريك رعاية" />
      <ScrollView keyboardShouldPersistTaps="handled" contentContainerStyle={{ padding: metrics.screenMargin, gap: metrics.cardSpacing, paddingBottom: 24 }}>
        <View style={{ flexDirection: 'row', alignItems: 'center', gap: 8 }}>
          <View style={{ flex: 1 }}>
            <Field icon="search-outline" placeholder="ابحث بالاسم، البريد الإلكتروني، أو رقم الجوال" value={query} onChangeText={setQuery} autoCapitalize="none" autoCorrect={false} />
          </View>
          <Pressable accessibilityLabel="اختيار من جهات الاتصال" onPress={pickContact} style={{ width: 50, height: 50, borderRadius: metrics.innerRadius, backgroundColor: colors.field, alignItems: 'center', justifyContent: 'center' }}>
            <Ionicons name="person-add-outline" size={22} color={colors.tint} />
          </Pressable>
        </View>

        {hasSelection && (
          <View style={{ flexDirection: 'row', alignItems: 'center', gap: 12, padding: 12, borderRadius: 16, backgroundColor: colors.card, borderWidth: 1.5, borderColor: colors.success + '80' }}>
            <CaregiverAvatar initial={selectedName ? selectedName.slice(0, 1) : '؟'} isActive={false} size={48} />
            <View style={{ flex: 1, gap: 4 }}>
              {selectedName ? (
                <T weight="semibold" size={14}>
                  {selectedName}
                </T>
              ) : (
                <Field icon="text-outline" placeholder="اكتب اسم الشخص" value={selectedName} onChangeText={setSelectedName} autoFocus />
              )}
              <T size={12} color={colors.textSecondary} numberOfLines={1}>
                {selectedContact ? `${selectedContact} • ` : ''}
                {relationTitles[relation]}
              </T>
            </View>
            <Pressable
              accessibilityLabel="إلغاء الاختيار"
              onPress={() => {
                setSelectedName('');
                setSelectedContact('');
              }}
            >
              <Ionicons name="close-circle" size={22} color={colors.textSecondary} />
            </Pressable>
          </View>
        )}

        <Card>
          <CardHeader title="صلة القرابة" icon="heart-circle-outline" tint={colors.alert} />
          <ScrollView horizontal showsHorizontalScrollIndicator={false} contentContainerStyle={{ gap: 8, paddingVertical: 4 }}>
            {relations.map((option) => (
              <Chip key={option} title={relationTitles[option]} icon={relationIcons[option]} selected={relation === option} tint={colors.alert} onPress={() => setRelation(option)} />
            ))}
          </ScrollView>
        </Card>

        <Card>
          <CardHeader title="صلاحيات الوصول والتحكم" icon="shield-checkmark-outline" tint={colors.appointment} />
          <RoleOption title="متابعة فقط" subtitle="رؤية المواعيد وتناول الأدوية دون تعديل" icon="eye-outline" selected={role === 'viewOnly'} onPress={() => setRole('viewOnly')} />
          <Divider />
          <RoleOption title="مشاركة موسعة (قيد التطوير)" subtitle="التعديل من حساب الشريك غير متاح بعد؛ المشاركة الحالية للقراءة" icon="settings-outline" selected={role === 'editor'} onPress={() => setRole('editor')} />
          <Divider />
          <ToggleRow title="تنبيهات متبادلة" detail="أرسل له تنبيهاً عندما أتناول جرعتي أو أفوّت موعداً" icon="alarm-outline" tint={colors.warning} value={mutualAlerts} onChange={setMutualAlerts} />
        </Card>

        <Card>
          <CardHeader title="دعوة مباشرة" icon="paper-plane-outline" tint={colors.success} />
          {queryLooksLikeContact ? (
            <Pressable
              accessibilityRole="button"
              onPress={() => {
                setSelectedName('');
                setSelectedContact(trimmedQuery);
                setQuery('');
              }}
              style={{ flexDirection: 'row', alignItems: 'center', gap: 12, minHeight: 56 }}
            >
              <Ionicons name="paper-plane" size={26} color={colors.success} />
              <View style={{ flex: 1, gap: 2 }}>
                <T weight="semibold" size={14} numberOfLines={1}>
                  دعوة {trimmedQuery}
                </T>
                <T size={12} color={colors.textSecondary}>
                  إرسال دعوة مباشرة إلى هذا الرقم أو البريد
                </T>
              </View>
              <Ionicons name="chevron-back" size={14} color={colors.textSecondary} />
            </Pressable>
          ) : (
            <T size={13} color={colors.textSecondary} center style={{ minHeight: 56, paddingTop: 8 }}>
              اكتب رقم جوال أو بريداً إلكترونياً لإرسال دعوة مباشرة، أو اختر الشخص من جهات الاتصال.
            </T>
          )}
        </Card>
      </ScrollView>

      <View style={{ paddingHorizontal: metrics.screenMargin, paddingTop: 8, paddingBottom: 16, gap: 4, backgroundColor: colors.background }}>
        <PrimaryButton title={isSending ? 'جارٍ تجهيز رابط الدعوة…' : 'إرسال دعوة المشاركة'} icon="paper-plane" height={54} loading={isSending} disabled={!canSend} onPress={send} />
        <Pressable onPress={() => router.back()} style={{ minHeight: metrics.minTouch, alignItems: 'center', justifyContent: 'center' }}>
          <T size={14} color={colors.textSecondary}>
            إلغاء
          </T>
        </Pressable>
      </View>
    </KeyboardAvoidingView>
  );
}

function RoleOption({ title, subtitle, icon, selected, onPress }: { title: string; subtitle: string; icon: 'eye-outline' | 'settings-outline'; selected: boolean; onPress: () => void }) {
  const colors = useColors();
  return (
    <Pressable accessibilityRole="radio" accessibilityState={{ selected }} onPress={onPress} style={{ flexDirection: 'row', alignItems: 'flex-start', gap: 10, paddingVertical: 6, minHeight: metrics.minTouch }}>
      <Ionicons name={selected ? 'radio-button-on' : 'radio-button-off'} size={22} color={selected ? colors.success : colors.textSecondary} />
      <View style={{ flex: 1, gap: 2 }}>
        <View style={{ flexDirection: 'row', alignItems: 'center', gap: 6 }}>
          <Ionicons name={icon} size={15} color={colors.textPrimary} />
          <T weight="semibold" size={14}>
            {title}
          </T>
        </View>
        <T size={12} color={colors.textSecondary}>
          {subtitle}
        </T>
      </View>
    </Pressable>
  );
}

/** تأكيد الإضافة والخطوة التالية: إرسال رمز الربط (PartnerAddedWindow في FeedbackWindows.swift). */
function PartnerAdded({ caregiver, invite, patientName, onDone }: { caregiver: Caregiver; invite: InviteCode | null; patientName: string; onDone: () => void }) {
  const colors = useColors();
  const contactIsEmail = partnerInviteKey(caregiver.phone) !== null;
  const sms = !contactIsEmail && invite ? smsURL(caregiver.phone, message()) : null;

  function message() {
    if (!invite) return '';
    return `${patientName || 'قريبك'} يدعوك لمشاركة رعايته في تطبيق جرعة.\nرمز الربط: ${invite.code}\nافتح جرعة ← ملفي ← شركاء الرعاية ← الانضمام برمز الربط، أو امسح الرابط: ${inviteLink(invite.code)}`;
  }

  const explanation = !invite
    ? `لتصل الدعوة فعلاً إلى ${caregiver.name}، سجّل الدخول بحساب سحابي ثم أرسل له رمز الربط من زر «رمز الربط». سيصلك إشعار فور قبوله.`
    : contactIsEmail
      ? `سيرى ${caregiver.name} دعوتك داخل تطبيق جرعة فور دخوله بالبريد ${caregiver.phone}، ثم يراجع بيانات المشاركة ويوافق قبل الربط. ويمكنك أيضاً إرسال الرابط له الآن.`
      : `أرسل رمز الربط إلى ${caregiver.name} برسالة نصية أو شاركه، وسيصلك إشعار فور قبوله الدعوة.`;

  return (
    <View style={{ flex: 1, backgroundColor: colors.background }}>
      <ScreenHeader title="تمت الإضافة" backIcon="close" onBack={onDone} />
      <ScrollView contentContainerStyle={{ padding: metrics.screenMargin, gap: 14, alignItems: 'center', paddingBottom: 32 }}>
        <CaregiverAvatar initial={caregiver.name.slice(0, 1)} isActive={false} size={64} />
        <T weight="bold" size={18} center>
          أُضيف {caregiver.name} كشريك رعاية
        </T>
        <CaregiverStatusChip status={caregiver.status} />
        {invite && <InviteShareTabs invite={invite} />}
        <T size={14} color={colors.textSecondary} center>
          {explanation}
        </T>
        {invite && (
          <View style={{ flexDirection: 'row', gap: 10, width: '100%' }}>
            {sms && <PrimaryButton title="إرسال برسالة" icon="chatbubble-ellipses" height={48} style={{ flex: 1 }} onPress={() => Linking.openURL(sms)} />}
            <SecondaryButton title="مشاركة" icon="share-social-outline" style={{ flex: 1 }} onPress={() => Share.share({ message: message() })} />
          </View>
        )}
        <PrimaryButton title="تم" icon="checkmark" tint={colors.primary} height={48} style={{ width: '100%' }} onPress={onDone} />
      </ScrollView>
    </View>
  );
}

// MARK: - تعديل شريك موجود

function CaregiverEditor({ existing }: { existing: Caregiver }) {
  const colors = useColors();
  const { account, updateCaregiver, removeCaregiver } = useStore();
  const [name, setName] = useState(existing.name);
  const [relation, setRelation] = useState<CaregiverRelation>(existing.relation);
  const [phone, setPhone] = useState(existing.phone);
  const [role, setRole] = useState<CaregiverRole>(existing.role);
  const [notifications, setNotifications] = useState<CaregiverNotifications>({ ...existing.notifications });
  const canSave = name.trim().length > 0;
  const set = (key: keyof CaregiverNotifications) => (value: boolean) => setNotifications((n) => ({ ...n, [key]: value }));

  const roles = useMemo(() => (['viewOnly', 'editor'] as CaregiverRole[]), []);

  const save = () => {
    updateCaregiver({ ...existing, name: name.trim(), relation, phone: phone.trim(), role, notifications });
    router.back();
  };

  const remove = () => {
    Alert.alert('إزالة الشريك؟', 'لن يتمكن من متابعة جدولك أو تلقي تنبيهاتك بعد الآن.', [
      { text: 'تراجع', style: 'cancel' },
      {
        text: 'إزالة',
        style: 'destructive',
        onPress: () => {
          removeCaregiver(existing.id);
          if (account?.uid && existing.followerUID) removeFollower(account.uid, existing.followerUID);
          router.back();
        },
      },
    ]);
  };

  return (
    <KeyboardAvoidingView style={{ flex: 1, backgroundColor: colors.background }} behavior={Platform.OS === 'ios' ? 'padding' : undefined}>
      <ScreenHeader title="صلاحيات الشريك" backIcon="close" />
      <ScrollView keyboardShouldPersistTaps="handled" contentContainerStyle={{ padding: metrics.screenMargin, gap: metrics.cardSpacing, paddingBottom: 24 }}>
        <View style={{ flexDirection: 'row', alignItems: 'center', gap: 12, paddingHorizontal: 4 }}>
          <CaregiverAvatar initial={existing.name.trim().slice(0, 1)} isActive={existing.status === 'active'} size={52} />
          <View style={{ gap: 4, alignItems: 'flex-start' }}>
            <T weight="bold" size={16}>
              {existing.name}
            </T>
            <CaregiverStatusChip status={existing.status} />
          </View>
        </View>

        <Card>
          <CardHeader title="بيانات الشريك" icon="person" tint={colors.tint} />
          <Field icon="text-outline" placeholder="الاسم" value={name} onChangeText={setName} />
          <Divider />
          <T size={13} color={colors.textSecondary} style={{ marginBottom: 8 }}>
            صلة القرابة
          </T>
          <ScrollView horizontal showsHorizontalScrollIndicator={false} contentContainerStyle={{ gap: 8, paddingVertical: 4 }}>
            {relations.map((option) => (
              <Chip key={option} title={relationTitles[option]} icon={relationIcons[option]} selected={relation === option} tint={colors.alert} onPress={() => setRelation(option)} />
            ))}
          </ScrollView>
          <Divider />
          <Field icon="call-outline" placeholder="رقم الجوال (للاتصال السريع)" value={phone} onChangeText={setPhone} keyboardType="phone-pad" />
        </Card>

        <Card>
          <CardHeader title="الصلاحية" icon="lock-closed" tint={colors.appointment} />
          <View style={{ flexDirection: 'row', gap: 8, paddingVertical: 6 }}>
            {roles.map((option) => (
              <Chip key={option} title={roleShortTitles[option]} selected={role === option} tint={colors.appointment} onPress={() => setRole(option)} />
            ))}
          </View>
          <T size={13} color={colors.textSecondary}>
            {role === 'viewOnly' ? 'يرى الجدول وحالة الجرعات دون أي تعديل.' : 'صلاحية التعديل عن بُعد قيد التطوير؛ لا يمكن للشريك حالياً تعديل الأدوية أو المواعيد.'}
          </T>
        </Card>

        <Card>
          <CardHeader title="التنبيهات التي تصله" icon="notifications" tint={colors.warning} />
          <ToggleRow title="تأخر الجرعة ٣٠ دقيقة دون تأكيد" icon="warning-outline" tint={colors.alert} value={notifications.doseLate} onChange={set('doseLate')} />
          <Divider />
          <ToggleRow title="تأكيد تناول كل جرعة" icon="checkmark-circle-outline" tint={colors.success} value={notifications.doseTaken} onChange={set('doseTaken')} />
          <Divider />
          <ToggleRow title="المواعيد الطبية القادمة" icon="calendar-outline" tint={colors.appointment} value={notifications.appointments} onChange={set('appointments')} />
          <Divider />
          <ToggleRow title="الخروج من النطاق الآمن (الزهايمر)" icon="location-outline" tint={colors.warning} value={notifications.safeZoneExit} onChange={set('safeZoneExit')} />
        </Card>

        <Pressable accessibilityRole="button" onPress={remove} style={{ minHeight: metrics.minTouch, flexDirection: 'row', alignItems: 'center', justifyContent: 'center', gap: 6 }}>
          <Ionicons name="person-remove-outline" size={16} color={colors.alert} />
          <T weight="semibold" size={14} color={colors.alert}>
            إزالة الشريك
          </T>
        </Pressable>
      </ScrollView>
      <View style={{ paddingHorizontal: metrics.screenMargin, paddingBottom: 16 }}>
        <PrimaryButton title="حفظ الصلاحيات" icon="checkmark" disabled={!canSave} onPress={save} />
      </View>
    </KeyboardAvoidingView>
  );
}
