# خلفية لوحة تحكم جرعة | Jor'ah Admin API

واجهة REST/JSON مبنية بـ **Laravel 13** (PHP 8.3+) و**Laravel Sanctum** لإدارة مستخدمي تطبيق «جرعة»، فريق اللوحة
وأدواره (`owner` / `staff` / `collaborator`)، الدعوات، سجل التدقيق، والإحصاءات. تستهلكها واجهة React في `../admin/`.

## التشغيل محلياً

يحتاج PHP 8.3+ وComposer (على هذا الجهاز عبر Herd Lite). قاعدة البيانات الافتراضية محلياً SQLite؛ في الإنتاج MySQL أو PostgreSQL.

```bash
cd admin-api
composer install
cp .env.example .env
php artisan key:generate
touch database/database.sqlite
php artisan migrate --seed
php artisan serve
```

الخادم على `http://localhost:8000`. ثم في `../admin/.env.local` ضع `VITE_API_URL=http://localhost:8000` وشغّل `npm run dev`.

**حسابات تجريبية** (من `DatabaseSeeder`، كلمة المرور لكلها `password`):

| البريد | الدور |
|---|---|
| `owner@jorah.test` | المالك |
| `staff@jorah.test` | موظف |
| `collab@jorah.test` | متعاون |

بيانات المستخدمين التجريبية مجهولة (148 حساباً مولّداً بـ Faker).

## الاختبارات

```bash
php artisan test
```

27 اختبار Feature تغطي: تسجيل الدخول والـ rate limiting، منع العضو الملغى، حدود كل دور (قراءة/تعديل/حذف/فريق/إعدادات)،
البيانات الطبية للمالك فقط مع تسجيل الاطلاع، التشفير في قاعدة البيانات، الحذف الفردي بتأكيد، عدم وجود حذف جماعي، سجل تدقيق لا يُعدَّل، ورؤوس الأمان.

## المسارات

| الطريقة | المسار | الدور الأدنى |
|---|---|---|
| POST | `/api/auth/login` | — (5 محاولات/دقيقة) |
| POST | `/api/auth/firebase` | — (Firebase ID token من Google) |
| POST | `/api/auth/two-factor/challenge` | — (الخطوة الثانية بعد 202 من login/firebase) |
| GET | `/api/auth/two-factor` | عضو مسجّل: حالة التحقق بخطوتين |
| POST | `/api/auth/two-factor/setup` | عضو مسجّل: سر جديد + رابط otpauth لرمز QR |
| POST | `/api/auth/two-factor/confirm` | عضو مسجّل: تأكيد برمز TOTP، يعيد 8 رموز استرداد |
| DELETE | `/api/auth/two-factor` | عضو مسجّل: تعطيل برمز TOTP أو رمز استرداد |
| GET / POST | `/api/auth/me` / `/api/auth/logout` | عضو |
| GET | `/api/stats` | متعاون |
| GET | `/api/users`, `/api/users/{uid}` | متعاون (البريد مقنّع للمتعاون) |
| GET | `/api/users/{uid}/medical` | **المالك فقط** (يُسجَّل كل اطلاع) |
| PATCH | `/api/users/{uid}/status` | موظف |
| DELETE | `/api/users/{uid}` + `{"confirm":"DELETE"}` | موظف — حذف فردي فقط |
| GET | `/api/team` | المالك |
| POST | `/api/team/invites` | المالك (10/دقيقة، لا يمكن دعوة مالك) |
| DELETE | `/api/team/invites/{id}` | المالك |
| PATCH | `/api/team/members/{id}/role` | المالك (ليس لنفسه) |
| DELETE | `/api/team/members/{id}` | المالك (ليس لنفسه؛ يُنهي جلساته) |
| GET | `/api/activity` | موظف |
| GET / PUT | `/api/settings` | عضو / المالك |

## التصلب الأمني

- **التحقق بخطوتين (TOTP)** لكل عضو: RFC 6238 بلا حزم خارجية (`App\Services\Totp`)، متوافق مع Google Authenticator وAuthy و1Password. عند تفعيله يعيد `login`/`firebase` الحالة `202 {twoFactor:true}` ويضع المستخدم في الجلسة بانتظار الرمز لخمس دقائق، ثم `two-factor/challenge` يكمل الدخول. السر ورموز الاسترداد (8، تُستهلك مرة واحدة) مشفّران في `users`، والتفعيل والتعطيل يُسجَّلان في سجل النشاط (`auth.2fa.enable` / `auth.2fa.disable`). مسارات الرمز خاضعة لمحدد `login` (5 محاولات/دقيقة).

- **المصادقة:** جلسات Sanctum SPA بكوكي HttpOnly مشفّر + حماية CSRF (`/sanctum/csrf-cookie` ثم `X-XSRF-TOKEN`). النطاقات المسموحة في `SANCTUM_STATEFUL_DOMAINS` و`CORS_ALLOWED_ORIGINS`.
- **Google:** يُتحقق من Firebase ID token محلياً (توقيع RS256 بمفاتيح Google، `aud`/`iss` = `FIREBASE_PROJECT_ID`، البريد موثّق). لا يُنشأ حساب إلا بدعوة صالحة.
- **التحقق من المدخلات:** Form Request لكل مسار كتابة؛ الأدوار Enum؛ حجم البحث محدود؛ هروب `LIKE`.
- **التفويض:** Policies (`AppUserPolicy`, `UserPolicy`) وGates (`view-audit`, `edit-settings`) مطبّقة في كل متحكم، إضافة إلى middleware `active` الذي يطرد أي عضو مُلغى حتى لو كانت جلسته حية.
- **Rate limiting:** الدخول 5/دقيقة لكل بريد+IP، الدعوات 10/دقيقة، عام 120/دقيقة.
- **التشفير:** `email` و`medical` في `app_users` مشفّران بمفتاح التطبيق (`encrypted` cast)، مع `email_hash` للبحث دون فك التشفير. الجلسات مشفّرة (`SESSION_ENCRYPT=true`).
- **سجل تدقيق:** كل عملية تعديل واطلاع على بيانات طبية تُسجَّل مع IP؛ النموذج يمنع التعديل والحذف.
- **الحذف:** فردي فقط ويتطلب `confirm: DELETE`، soft delete مع محو البيانات الحساسة. لا يوجد مسار جماعي.
- **الرؤوس:** `CSP default-src 'none'`, `X-Frame-Options: DENY`, `nosniff`, `Referrer-Policy`, `Permissions-Policy`, و`HSTS` على HTTPS/الإنتاج.
- **الاعتماديات:** `composer audit` بلا ثغرات وقت الإنشاء. شغّله دورياً مع `composer update`.

### إعدادات الإنتاج (`.env`)

`APP_ENV=production`, `APP_DEBUG=false`, `APP_URL=https://…`, `SESSION_SECURE_COOKIE=true`, `SESSION_SAME_SITE=lax`,
`SESSION_DOMAIN=` نطاق اللوحة، `SANCTUM_STATEFUL_DOMAINS` و`CORS_ALLOWED_ORIGINS` = نطاق واجهة admin فقط، `TRUSTED_PROXIES` عند وجود Load balancer،
و`DB_CONNECTION=mysql|pgsql`. ثم `php artisan config:cache route:cache`.

## ما يحتاج إعداداً من المطوّر

1. **المالك الأول في الإنتاج:** `php artisan tinker` ثم `User::create([... 'role' => 'owner' ...])` أو عدّل الـ seeder.
2. **مزامنة مستخدمي التطبيق:** جدول `app_users` يُملأ حالياً بالـ seeder. يلزم Cloud Function/وظيفة مجدولة تنسخ ملخص `users/{uid}` من Firestore (وتُحدّث `last_active_at`)، وتقرأ تطبيقات iOS/أندرويد حالة `disabled` عند الدخول.
3. **بريد الدعوات:** غير مفعّل؛ الدعوة تُقبل تلقائياً عند أول دخول Google بالبريد المدعو. لإرسال البريد اضبط `MAIL_*` وأضف Notification.
4. **Google:** يحتاج مفاتيح Firebase للويب في `../admin/.env.local` لجلب الـ ID token من المتصفح.
