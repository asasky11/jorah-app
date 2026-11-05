# جرعة — تطبيق أندرويد (React Native / Expo)

نسخة أندرويد من تطبيق «جرعة» بنفس التصميم والألوان والواجهة العربية، وتعمل على **حساب Firebase نفسه** الذي يستخدمه تطبيق iOS: من يسجّل الدخول هنا يرى أدويته المحفوظة من الآيفون، وأي جرعة يؤكدها تظهر هناك تلقائياً.

## الشاشات

النسخة الحالية تطابق تطبيق iOS في خصائصه: الرئيسية (الجرعة التالية، جدول اليوم، شريط الأسبوع، بطاقة الماء، الحملات التوعوية)،
التقويم الشهري، الأدوية (كتالوج الأدوية والتفاعلات، مستشار الجدولة، وصفتي، تفاصيل الدواء والمخزون والالتزام)،
المواعيد (قارئ رسائل موعدي، المرفقات)، التنبيهات، مساعد الرعاية الذكي، ملفي (الملف الطبي، بطاقة التعريف الطبية،
التجمعات الصحية، ملفات المستشفيات)، شركاء الرعاية (الدعوات، QR، موقع المريض)، النطاق الآمن وموقعي، وضع الزهايمر،
التقييمات الصحية، لوحة الصحة (بيانات الساعة عبر **Health Connect** + قياسات يدوية)، والإعدادات (قفل البصمة، النسخ الاحتياطي، تذكيرات الماء).

كل الشاشات في `src/app/`، والمنطق في `src/lib/`، والمكوّنات في `src/components/`.

## التشغيل

```bash
npm install
npx expo start
```

- **على هاتف أندرويد:** ثبّت تطبيق **Expo Go** من Google Play، ثم امسح رمز QR الظاهر في الطرفية.
- **في المتصفح للمعاينة السريعة:** `npm run web`.
- **إخراج نسخة إنتاجية:** `npm run export:web`، وينشئ الملفات الثابتة في `dist/`.
- **نشر Firebase Hosting:** بعد تسجيل الدخول إلى Firebase CLI واختيار المشروع الصحيح من جذر المستودع، شغّل `npm run deploy:web`. يدعم النشر روابط Expo Router المباشرة عبر إعادة كتابتها إلى `index.html`.

## ملاحظات الويب

- تسجيل البريد وكلمة المرور وFirestore يعملون في المتصفح عند توفير متغيرات `EXPO_PUBLIC_FIREBASE_*` في `.env.local`. تسجيل Google يستخدم Firebase Authentication ولا يحتاج OAuth client ID منفصلاً في الويب.
- فعّل **Google** من **Firebase Authentication → Sign-in method**، وأضف عنوان موقع الإنتاج (مثل `jorah-app.web.app`) إلى **Settings → Authorized domains** لكي يعمل تسجيل Google.
- لا تضف `**/node_modules/**` إلى `hosting.ignore` في `firebase.json`: Expo يضع الخطوط في `dist/assets/node_modules/`، وتجاهلها يجعل Hosting يعيد `index.html` بدلها فتبقى الصفحة بيضاء.
- للتجربة محلياً على `localhost` أضف `localhost` إلى **Authorized domains**، وأضف `http://localhost:8081/*` إلى قيود HTTP referrers لمفتاح API في Google Cloud Console.
- `EXPO_PUBLIC_GOOGLE_WEB_CLIENT_ID` مخصص لمكتبة تسجيل Google الأصلية على أندرويد، ولا يُستخدم في تسجيل الويب. لا تضع مفاتيح OAuth السرية أو مفاتيح حساب خدمة في متغيرات `EXPO_PUBLIC_*`؛ هذه القيم تُضمّن في التطبيق.
- الإشعارات المجدولة في الخلفية، القفل بالبصمة، Health Connect، والموقع في الخلفية ميزات جهاز أصلي؛ تظهر الواجهة على الويب من دون محاولة تشغيلها.

## ربط Firebase (نفس مشروع iOS)

1. Firebase Console ← Project settings ← **Your apps** ← **Add app** ← **Web** (</>).
2. انسخ `.env.example` إلى `.env.local` واملأ القيم الأربع من إعدادات التطبيق.
3. في **Authentication ← Sign-in method** فعّل **Email/Password** و**Google**.
4. أعد تشغيل `npx expo start`.

بدون هذه الخطوة يعمل التطبيق محلياً فقط (زر «تخطي»).

## تسجيل الدخول عبر Google

- يعمل على الويب عبر نافذة Firebase Auth (`GoogleAuthProvider`)؛ لا يحتاج معرّف OAuth في `.env.local`. على أندرويد يعمل عبر `@react-native-google-signin/google-signin` (بناء تطويري، لا Expo Go) ثم `signInWithCredential` في Firebase.
- التطبيق مسجّل في Firebase كتطبيق أندرويد بالحزمة `com.abdullahalmuwallad.jorah`، وملف `google-services.json` في جذر `mobile/` يُنسخ عند `prebuild`.
- بصمة SHA-1 لمفتاح التصحيح (`android/app/debug.keystore`) مضافة إلى تطبيق أندرويد في Firebase. **عند البناء للنشر** (EAS أو مفتاح توقيع آخر) أضف بصمة SHA-1 لذلك المفتاح من
  Firebase Console ← Project settings ← Your apps ← Android ← Add fingerprint، ثم أعد تنزيل `google-services.json`. بدونها يظهر خطأ «إعداد Google غير مكتمل» (DEVELOPER_ERROR).
- معرّف عميل الويب لتسجيل أندرويد يُقرأ من `EXPO_PUBLIC_GOOGLE_WEB_CLIENT_ID` إن وُجد، وإلا فمن القيمة الافتراضية في `src/lib/googleSignIn.ts`.

## توافق البيانات مع iOS

البيانات تُحفظ في المستند نفسه `users/{uid}/data/snapshot` بنفس صيغة JSON التي يكتبها تطبيق iOS:

- التواريخ ISO 8601 **بلا أجزاء الثانية** والمعرّفات UUID بأحرف كبيرة، كما يرمّزها Swift.
- تطبيق أندرويد **يحافظ على الحقول التي لا يعرفها** (الشركاء، النطاق الآمن، الإعدادات، المرفقات…) ويعدّل الحقول المعروفة فقط، حتى لا يمسح شيئاً يحتاجه تطبيق iOS.
- الجدولة مطابقة لـ iOS: جرعات أسبوعين قادمين، تأجيل ١٥ دقيقة، وخصم حبة من المخزون عند التأكيد.

## البناء للنشر

```bash
npx eas-cli@latest build --platform android
```

(EAS يبني التطبيق في السحاب دون الحاجة إلى Android Studio.)

## Health Connect (بيانات الساعة الذكية)

لوحة «صحتي» تقرأ من Health Connect (نظير HealthKit على iOS) قراءةً فقط: نبض القلب ونبض الراحة وHRV،
أكسجين الدم، معدل التنفس، الحرارة، ضغط الدم، النوم ومراحله، خطوات اليوم، جلسات الانتباه الذهني، سكر الدم والوزن.
المنطق في `src/lib/healthConnect.ts` (مكتبة `react-native-health-connect` تُحمَّل كسولاً على أندرويد فقط).

- يتطلب **بناء تطويري** (`npx expo run:android`)؛ لا يعمل داخل Expo Go.
- Health Connect مدمج في أندرويد 14+، وعلى أندرويد 9–13 يُثبَّت من Google Play (التطبيق يعرض زر التثبيت).
- الحد الأدنى `minSdkVersion 26` (مضبوط عبر `expo-build-properties` في `app.json`).
- عند تفعيل «المشاركة مع شركاء الرعاية» يُنشر ملخص مختصر إلى `users/{uid}/health/latest` بنفس حقول iOS
  (النبض، نبض الراحة، الأكسجين، التنفس، الضغط، ساعات النوم) فيراه الشريك في شاشة «موقع المريض».
- **قبل النشر على Google Play** يجب إعلان استخدام Health Connect من Play Console (قسم Health apps declaration)،
  وقد تستغرق الموافقة نحو أسبوع؛ قبلها تعمل الأذونات في بناء التطوير فقط.

## غير مشمول بعد

مزامنة التقويم، تخطيط القلب (غير متاح عبر Health Connect)،
وإشعارات شركاء الرعاية عندما يكون التطبيق مغلقاً (تحتاج Cloud Function كما في iOS).
خرائط Google على أندرويد تحتاج مفتاح `GOOGLE_MAPS_API_KEY` (Maps SDK for Android) في البيئة عند البناء، وعلى الويب مفتاح `EXPO_PUBLIC_GOOGLE_MAPS_WEB_KEY` (Maps JavaScript API مقيّد بنطاق الموقع)؛ بدون المفتاح تظهر الإحداثيات مع رابط فتح الخرائط.
