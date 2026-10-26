# دليل تفعيل Firebase وتسجيل الدخول عبر Google — جرعة | Jor'ah

الكود جاهز بالكامل داخل المشروع، لكنه محميّ بشروط ترجمة (`#if canImport(FirebaseCore)` وما شابه).
يعني ذلك أن التطبيق يُبنى ويعمل اليوم دون أي حزم، وبمجرد إتمام الخطوات التالية يتفعّل
التخزين السحابي وتسجيل الدخول عبر Google تلقائياً دون تعديل في الكود.

## حالة الإعداد الحالية (١٣ أكتوبر ٢٠٢٦)

| الخطوة | الحالة |
|---|---|
| معرّف الحزمة `com.abdullahalmuwallad.jorahApp` | ✅ مثبّت |
| `GoogleService-Info.plist` داخل المشروع | ✅ مُنزّل من Firebase CLI لمشروع `jorah-app` (معرّف التطبيق `1:971411962242:ios:7285fecf99ec159d53379b`) |
| حزمة `firebase-ios-sdk` 12.19.2 (FirebaseAuth + FirebaseFirestore) | ✅ مضافة في ملف المشروع |
| حزمة `GoogleSignIn-iOS` 9.2.0 | ✅ مضافة في ملف المشروع |
| علم الربط `-ObjC` في `OTHER_LDFLAGS` | ✅ مضاف (توصية مهارة إعداد Xcode لحزم Firebase) |
| مزوّد البريد وكلمة المرور في Authentication | ✅ مفعّل عبر `firebase deploy --only auth` |
| مزوّد Google في Authentication | ✅ مفعّل، والملف يحوي `CLIENT_ID` الصحيح (`971411962242-…`) |
| مزوّد Apple في Authentication | ⬜ يُفعَّل من Firebase Console فقط (Authentication ← Sign-in method ← Apple) |
| مخطط URL بقيمة `REVERSED_CLIENT_ID` | ✅ محدّث في `jor-ah-App-Info.plist` |
| قاعدة Firestore `(default)` | ✅ منشأة في منطقة الدمام `me-central2` (Standard، Native) |
| تطبيق أندرويد `com.abdullahalmuwallad.jorah` + بصمة SHA-1 لمفتاح التصحيح (لتسجيل Google) | ✅ أُنشئ عبر `firebase apps:create android` و`apps:android:sha:create`؛ الملف في `mobile/google-services.json` |
| قواعد Firestore وفهارسها | ✅ منشورة من `firestore.rules` و`firestore.indexes.json` عبر `firebase deploy --only firestore` |

### تشغيل أوامر Firebase CLI على هذا الجهاز

Node مثبّت عبر nvm فقط، لذا حمّله قبل أي أمر:

```bash
export NVM_DIR="$HOME/.nvm"; . "$NVM_DIR/nvm.sh"
npx -y firebase-tools@latest <command> --project jorah-app
```

المشروع الافتراضي مثبّت في `.firebaserc`، وإعدادات المصادقة وFirestore في `firebase.json`.
بعد أي تعديل على القواعد: `npx -y firebase-tools@latest deploy --only firestore:rules --dry-run` ثم بدون `--dry-run`.

> إن أظهر Xcode خطأ `Missing package product 'FirebaseAuth'` بعد فتح المشروع، اختر
> **File ← Packages ← Resolve Package Versions** مرة واحدة، أو **Reset Package Caches**. هذا
> يحدث لأن الحزمة أُضيفت إلى ملف المشروع خارج Xcode.

## ما الذي يحدث بعد التفعيل؟

| الميزة | قبل التفعيل | بعد التفعيل |
|---|---|---|
| تسجيل الدخول عبر Google | رسالة تشرح الإعداد المطلوب | نافذة Google ثم إنشاء حساب Firebase |
| تسجيل الدخول عبر Apple | حساب محلي على الجهاز | حساب محلي + ربط بـ Firebase (nonce مشفّر) |
| البريد وكلمة المرور | تحقق محلي فقط | Firebase Auth مع رسائل خطأ عربية |
| استعادة كلمة المرور | رسالة تنبيه فقط | إرسال رابط إعادة التعيين فعلياً |
| التخزين السحابي | البيانات على الجهاز فقط | رفع تلقائي إلى Firestore بعد كل تغيير، واستعادة عند الدخول من أي جهاز |

البيانات المرفوعة: الملف الطبي، الأدوية والمخزون، الجرعات والمواعيد، شركاء الرعاية، والنطاق الآمن.
المرفقات (الصور وملفات PDF) تبقى على الجهاز لحجمها.

مسار التخزين في Firestore: `users/{uid}/data/snapshot` (مستند واحد يحتوي حقل `json`).

---

## الخطوة ١: إنشاء مشروع Firebase

1. افتح <https://console.firebase.google.com> وسجّل الدخول بحساب Google.
2. اختر **Add project** واكتب اسماً مثل `Jorah`.
3. يمكنك تعطيل Google Analytics إن لم تحتجه، ثم **Create project**.

## الخطوة ٢: تحديد معرّف الحزمة (Bundle ID) في Xcode

معرّف الحزمة الحالي في المشروع قيمة مؤقتة (`devplaceholder…`). يجب تثبيته قبل ربطه بـ Firebase:

1. في Xcode اختر المشروع ← الهدف **jor'ah App** ← تبويب **Signing & Capabilities**.
2. اكتب معرّفاً ثابتاً في حقل **Bundle Identifier**، مثل `com.yourname.jorah`.
3. اختر فريق التوقيع (**Team**) الخاص بك.

## الخطوة ٣: إضافة تطبيق iOS إلى مشروع Firebase

1. في صفحة المشروع على Firebase اضغط أيقونة **iOS+**.
2. في **Apple bundle ID** اكتب المعرّف نفسه الذي ثبّته في الخطوة ٢.
3. اضغط **Register app** ثم **Download GoogleService-Info.plist**.
4. اسحب الملف إلى Xcode داخل مجلد `jor'ah App/jor'ah App` (بجوار `MyApp.swift`).
   تأكد من تفعيل **Copy items if needed** وأن الهدف **jor'ah App** محدد.
5. تجاوز خطوات "Add Firebase SDK" في المعالج؛ سنضيفها عبر Swift Package Manager في الخطوة التالية.

## الخطوة ٤: إضافة الحزم عبر Swift Package Manager

في Xcode: **File ← Add Package Dependencies…**

### الحزمة الأولى: Firebase

- الرابط: `https://github.com/firebase/firebase-ios-sdk`
- القاعدة: **Up to Next Major Version** (أحدث إصدار 11 أو أعلى).
- عند اختيار المنتجات أضف إلى الهدف **jor'ah App**:
  - `FirebaseAuth`
  - `FirebaseFirestore`

### الحزمة الثانية: Google Sign-In

- الرابط: `https://github.com/google/GoogleSignIn-iOS`
- القاعدة: **Up to Next Major Version**.
- أضف إلى الهدف: `GoogleSignIn` (و`GoogleSignInSwift` اختياري).

بعد انتهاء التحميل، نظّف المشروع (**Product ← Clean Build Folder**) ثم ابنِ.
سيلتقط الكود الحزم تلقائياً عبر `canImport`.

## الخطوة ٥: تفعيل طرق المصادقة في Firebase

في Firebase Console ← **Build ← Authentication ← Get started ← Sign-in method**:

1. **Google**: فعّله، اكتب اسم التطبيق وبريد الدعم، ثم **Save**.
2. **Apple**: فعّله ثم **Save** (لا يحتاج إعدادات إضافية لتطبيقات iOS الأصلية).
3. **Email/Password**: فعّله ثم **Save**.

> بعد تفعيل Google قد يطلب Firebase إعادة تنزيل `GoogleService-Info.plist` لأن الملف الجديد
> يحتوي على `CLIENT_ID` و`REVERSED_CLIENT_ID`. إن كان ملفك لا يحتوي هذين المفتاحين، نزّله مجدداً
> من **Project settings ← Your apps** واستبدل القديم.

## الخطوة ٦: إضافة مخطط URL لعودة Google إلى التطبيق

تسجيل الدخول عبر Google يفتح صفحة ثم يعود إلى التطبيق عبر رابط خاص:

1. افتح `GoogleService-Info.plist` وانسخ قيمة `REVERSED_CLIENT_ID`
   (تبدأ بـ `com.googleusercontent.apps.`).
2. في Xcode: الهدف **jor'ah App** ← تبويب **Info** ← قسم **URL Types** ← اضغط **+**.
3. في **URL Schemes** الصق القيمة المنسوخة. اترك باقي الحقول فارغة.

الكود في `MyApp.swift` يعالج هذا الرابط عبر `onOpenURL` ويمرره إلى `GIDSignIn`.

## الخطوة ٧: إنشاء قاعدة بيانات Firestore

1. Firebase Console ← **Build ← Firestore Database ← Create database**.
2. اختر الموقع **الدمام `me-central2`** حصراً، ليبقى تخزين البيانات الصحية داخل المملكة (نظام حماية البيانات الشخصية). لا تختر منطقة خارج المملكة، فالموقع لا يمكن تغييره بعد إنشاء القاعدة.
3. ابدأ في **production mode** ثم استبدل القواعد في تبويب **Rules** بما يلي، واضغط **Publish**:

```
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {
    // هل المستخدم الحالي شريك رعاية مرتبط بهذا المريض؟
    function isFollower(uid) {
      return request.auth != null
        && exists(/databases/$(database)/documents/users/$(uid)/followers/$(request.auth.uid));
    }

    // رموز الدعوة: ينشئها المريض لنفسه فقط، ويقرؤها أي مستخدم مسجّل لربط حسابه.
    match /invites/{code} {
      allow read: if request.auth != null;
      allow create, update: if request.auth != null
        && request.resource.data.patientUID == request.auth.uid;
    }

    match /users/{uid} {
      // بيانات المريض الخاصة: يقرؤها ويكتبها صاحبها فقط.
      match /data/{document=**} {
        allow read, write: if request.auth != null && request.auth.uid == uid;
      }

      // موقع المريض الحي وتنبيهات الخروج: يكتبها المريض، ويقرؤها المريض وشركاؤه المرتبطون.
      match /location/{document=**} {
        allow write: if request.auth != null && request.auth.uid == uid;
        allow read: if (request.auth != null && request.auth.uid == uid) || isFollower(uid);
      }
      match /locationAlerts/{document=**} {
        allow write: if request.auth != null && request.auth.uid == uid;
        allow read: if (request.auth != null && request.auth.uid == uid) || isFollower(uid);
      }

      // المتابعون: يسجّل الشريك نفسه فقط، وبرمز دعوة صالح يخص هذا المريض.
      match /followers/{followerUID} {
        allow read: if request.auth != null && (request.auth.uid == uid || request.auth.uid == followerUID);
        allow create, update: if request.auth != null
          && request.auth.uid == followerUID
          && get(/databases/$(database)/documents/invites/$(request.resource.data.code)).data.patientUID == uid;
        allow delete: if request.auth != null && (request.auth.uid == uid || request.auth.uid == followerUID);
      }
    }
  }
}
```

### مشاركة موقع المريض مع شركاء الرعاية

- **جهة المريض:** عندما تكون «مشاركة موقعي مع شركاء الرعاية» مفعّلة في الإعدادات والمستخدم مسجّلاً بحساب سحابي، يُرسل التطبيق موقعه تلقائياً إلى `users/{uid}/location/current` (كل دقيقة أو عند التحرك ٥٠ متراً)، وكل خروج أو عودة إلى `users/{uid}/locationAlerts/{id}` فوراً.
- **جهة الشريك:** من «شركاء الرعاية ← الانضمام برمز الربط» يُدخل الرمز الظاهر على هاتف المريض؛ يُحلّ الرمز من `invites/{code}` ويُسجَّل الشريك في `users/{patientUID}/followers/{followerUID}`، ثم تظهر شاشة «موقع المريض» بتحديث لحظي.
- **إشعارات الدفع للشريك والتطبيق مغلق:** تتطلب Cloud Function تراقب `locationAlerts` وترسل عبر FCM؛ غير مضمّنة بعد. حالياً يصل الشريك إشعار محلي عندما يكون التطبيق مفتوحاً على شاشة موقع المريض.

## الخطوة ٨: التحقق

1. شغّل التطبيق على جهاز أو محاكي.
2. من تبويب **ملفي ← الإعدادات** يجب أن تعرض بطاقة **المزامنة السحابية** الحالة «متصل بـ Firebase».
3. سجّل الدخول عبر Google؛ ستظهر نافذة اختيار الحساب ثم ينتقل التطبيق إلى إعداد الملف الطبي.
4. أضف دواءً ثم افتح Firebase Console ← Firestore؛ سيظهر المستند `users/{uid}/data/snapshot`.
5. احذف التطبيق وأعد تثبيته وسجّل الدخول بالحساب نفسه؛ ستُستعاد البيانات.

---

## أين الكود؟

| الملف | الدور |
|---|---|
| `Services/FirebaseBootstrap.swift` | تهيئة Firebase عند الإقلاع وكشف وجود الحزم وملف الإعدادات |
| `Services/CloudSyncService.swift` | رفع اللقطة إلى Firestore (مؤجّل ثانيتين لدمج التغييرات) واستعادتها |
| `Models/AuthModel.swift` | Google وApple والبريد عبر Firebase Auth، مع رسائل خطأ عربية |
| `MyApp.swift` | `configureIfPossible()` و`onOpenURL` لعودة Google |
| `ContentView.swift` | استعادة اللقطة عند الدخول، ورفعها تلقائياً عند أي تغيير |
| `Views/Settings/SettingsView.swift` | بطاقة حالة المزامنة وزر «مزامنة الآن» |

## مشكلات شائعة

- **«حزم Firebase غير مضافة بعد»** في الإعدادات: الحزم لم تُضف إلى الهدف. راجع الخطوة ٤ وتأكد من اختيار الهدف الصحيح عند إضافة المنتجات.
- **«ملف GoogleService-Info.plist غير موجود»**: الملف غير مضمّن في الهدف. اختر الملف في Xcode وتأكد من تحديد **Target Membership**.
- **نافذة Google تفتح ثم لا تعود للتطبيق**: مخطط URL غير مضاف أو خاطئ. راجع الخطوة ٦.
- **خطأ `Missing or insufficient permissions`** عند المزامنة: قواعد Firestore لم تُنشر أو المستخدم ضيف. المزامنة تعمل فقط للحسابات المسجّلة (Google/Apple/البريد).
- **تسجيل Apple يعمل لكن دون مزامنة**: فعّل مزود Apple في Authentication (الخطوة ٥).
