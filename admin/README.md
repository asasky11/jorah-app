# لوحة تحكم جرعة | Jor'ah Admin

لوحة ويب خاصة بالمطوّر (المالك) وفريقه لإدارة مستخدمي تطبيق «جرعة» والصلاحيات. تعمل في المتصفح فقط
(Vite + React + TypeScript) وتتصل بنفس مشروع Firebase الذي يستخدمه تطبيق iOS وأندرويد (`jorah-app`).

## التشغيل محلياً

يحتاج Node 20 أو أحدث (على هذا الجهاز عبر nvm):

```bash
export NVM_DIR="$HOME/.nvm"; . "$NVM_DIR/nvm.sh"
cd admin
npm install
npm run dev
```

ثم افتح `http://localhost:5173`.

### الربط بخلفية Laravel (الموصى به)

شغّل الخادم من `../admin-api/` (انظر `admin-api/README.md`: `composer install`، `migrate --seed`، `php artisan serve`)،
ثم أنشئ `admin/.env.local` وفيه `VITE_API_URL=http://localhost:8000`. حسابات الدخول من الـ seeder (كلمة المرور `password`):
`owner@jorah.test` / `staff@jorah.test` / `collab@jorah.test`. إن لم يستجب الخادم تعود اللوحة تلقائياً إلى وضع المحاكاة مع تنبيه في شاشة الدخول.

### وضع المحاكاة

بدون خادم ولا مفاتيح Firebase تعمل اللوحة تلقائياً في **وضع المحاكاة**: بيانات تجريبية مجهولة (148 مستخدماً، فريق من 4 أعضاء،
سجل نشاط) تُحفظ في متصفحك فقط. حسابات الدخول التجريبية (أي كلمة مرور تُقبل):

| البريد | الدور |
|---|---|
| `owner@jorah.test` | المالك |
| `staff@jorah.test` | موظف |
| `collab@jorah.test` | متعاون |

زر «المتابعة بحساب Google» في وضع المحاكاة يدخل كمالك.

## مصادر البيانات

| الوضع | متى يُختار | المصادقة |
|---|---|---|
| `api` | `VITE_API_URL` محدد والخادم يستجيب | جلسة Sanctum (بريد/كلمة مرور، أو Google عبر Firebase ID token إن توفرت المفاتيح) |
| `firebase` | مفاتيح الويب موجودة ولا خادم | Firebase Auth مباشرة على Firestore |
| `mock` | غير ذلك أو `VITE_USE_MOCK=true` | حسابات تجريبية |

## الربط بـ Firebase مباشرة (بلا خادم)

مشروع `jorah-app` يحوي حالياً تطبيقَي iOS وأندرويد فقط، ولا يوجد تطبيق ويب مسجّل. الخطوات:

1. Firebase Console ← Project settings ← **Add app ← Web**، وسمِّه مثلاً `Jorah Admin`.
2. انسخ `apiKey` و`appId` من الإعداد الظاهر.
3. أنشئ `admin/.env.local` من `admin/.env.example` وضع القيم فيه (الملف متجاهل في git).
4. Authentication ← Settings ← **Authorized domains**: أضف `localhost` (موجود افتراضياً) ونطاق النشر.
5. انشر القواعد المحدّثة من جذر المستودع:

   ```bash
   npx -y firebase-tools@latest deploy --only firestore:rules --project jorah-app
   ```

6. **أول مالك:** أنشئ يدوياً في Firestore المستند `admins/{uid الخاص بك}` بالحقول:

   ```json
   { "email": "you@example.com", "displayName": "اسمك", "role": "owner", "status": "active", "createdAt": <timestamp> }
   ```

   (الـ uid يظهر في Authentication ← Users بعد أول تسجيل دخول). بعد ذلك تُدار بقية الدعوات والأدوار من اللوحة.

لإجبار وضع المحاكاة رغم وجود المفاتيح: `VITE_USE_MOCK=true`.

## الأدوار

| الدور | الصلاحيات |
|---|---|
| `owner` | كل شيء: إدارة الفريق والأدوار، الإعدادات، البيانات الطبية الحساسة، حذف المستخدمين |
| `staff` | إدارة المستخدمين (تعطيل/تفعيل/حذف)، المؤشرات، سجل النشاط. لا بيانات طبية |
| `collaborator` | قراءة فقط: المؤشرات وقائمة المستخدمين |

الأدوار مُحكَمة في الواجهة **وفي `firestore.rules`** معاً، فلا يمكن تجاوزها من المتصفح.

## بنية Firestore الخاصة باللوحة

| المسار | الوصف |
|---|---|
| `admins/{uid}` | عضوية الفريق: `email`, `displayName`, `role`, `status`, `createdAt`, `lastSeenAt` |
| `adminInvites/{email}` | دعوة معلّقة (المعرّف = البريد بحروف صغيرة)؛ تُقبل تلقائياً عند أول دخول بذلك البريد |
| `adminAudit/{id}` | سجل النشاط — إلحاق فقط |
| `adminSettings/general` | إعدادات اللوحة |
| `userModeration/{uid}` | `disabled: bool` لتعطيل حساب مستخدم التطبيق |

قائمة المستخدمين تُشتق من استعلامات مجموعات على `users/*/location/status` (للموظفين) و`users/*/data/snapshot` (للمالك).

## حدود النسخة الحالية (تحتاج إعداداً من المطوّر)

- **مفاتيح الويب** غير موجودة بعد (انظر أعلاه).
- **قائمة مستخدمي Firebase Auth الكاملة** (البريد، تاريخ الإنشاء، المنصة) وحذف حساب Auth وتعطيله فعلياً تحتاج
  Admin SDK، أي Cloud Function. الحل الحالي: علامة `userModeration/{uid}.disabled` يجب أن يقرأها التطبيق عند الدخول
  ليمنع المستخدم المعطّل (لم يُضف ذلك إلى iOS/أندرويد في هذه المرحلة).
- **إرسال بريد الدعوة** غير مفعّل؛ الدعوة تُحفظ في Firestore وتُقبل عند أول دخول بالبريد المدعو.
- في وضع Firebase لا يوجد حقل «الالتزام» أو «المنصة» الحقيقي بعد؛ تظهر بقيم افتراضية حتى يُستكمل الباك-إند.
