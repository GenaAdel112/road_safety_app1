# Road Safety – Backend (MongoDB + Express API)

## التشغيل
```powershell
npm install
copy .env.example .env     # املا MONGO_URI و JWT_SECRET
npm test                   # اختبارات الـ validation (من غير داتابيز)
npm run seed               # بيانات تجريبية (بيمسح الداتابيز الأول!)
npm start                  # http://localhost:3000/health
```
`JWT_SECRET` إجباري. ولّد واحد:
```powershell
node -e "console.log(require('crypto').randomBytes(32).toString('hex'))"
```
لتحويل مستخدم لأدمن: `npm run make-admin -- someone@gmail.com`
(حسابات الـ seed: `roadsafety.admin@gmail.com` / `ahmed.hassan98@gmail.com` / `mona.ibrahim95@gmail.com` — الباسورد `Passw0rd!123`)

اختبارات الـ API (على داتابيز حقيقية، بتتمسح!): اسم الداتابيز لازم ينتهي بـ `_test`
```powershell
$env:TEST_MONGO_URI="mongodb+srv://.../road_safety_test?appName=Cluster0"; npm run test:api
```

## الـ API (كله JSON، والتوكن في Header: `Authorization: Bearer <token>`)
| Method | Path | الغرض | صلاحية |
|---|---|---|---|
| POST | `/api/auth/register` | تسجيل (دايماً role=user) | عام |
| POST | `/api/auth/login` | دخول → `{token,user}` | عام |
| GET | `/api/auth/me` | بياناتي | مسجل |
| GET | `/api/hazards/nearby?lat=&lng=&radius=` | مخاطر قريبة (Map / التنبيهات) | مسجل |
| GET | `/api/hazards/:id` | تفاصيل خطر | مسجل |
| POST | `/api/hazards/:id/verify` `{choice}` | تأكيد/رفض خطر | مسجل |
| PATCH | `/api/hazards/:id` | تعديل severity/status | أدمن |
| DELETE | `/api/hazards/:id` | حذف خطر (resolved بس) | أدمن |
| POST | `/api/reports` | بلاغ جديد | مسجل |
| GET | `/api/reports/mine` · `/api/reports/:id` | تتبع بلاغاتي | مسجل |
| GET | `/api/reports?status=pending` | قايمة المراجعة | أدمن |
| PATCH | `/api/reports/:id/review` `{decision}` | قبول/رفض (القبول بينشئ الخطر) | أدمن |
| POST | `/api/resolution-requests` | طلب "الخطر اتحل" | مسجل |
| GET/PATCH | `/api/resolution-requests` · `/:id/review` | مراجعة الطلبات | أدمن |
| POST/GET | `/api/posts` | نشر / الفيد (المعتمد فقط + بوستاتي) | مسجل |
| GET | `/api/posts/admin?status=pending` | طابور المراجعة | أدمن |
| PATCH | `/api/posts/:id/review` `{decision}` | قبول/رفض بوست | أدمن |
| PUT/DELETE | `/api/posts/:id/reaction` | reaction واحد لكل مستخدم | مسجل |
| POST/GET | `/api/user-routes` · `/mine` | حفظ/عرض المسارات | مسجل |
| POST | `/api/detection/sessions` | بدء جلسة كشف AI | مسجل |
| POST | `/api/detection/sessions/:id/detections` | نتيجة الموديل → خطر | مسجل |
| PATCH | `/api/detection/sessions/:id/end` | إنهاء الجلسة | مسجل |
| GET | `/api/notifications?unread=true` | إشعاراتي | مسجل |
| PATCH | `/api/notifications/:id/read` · `/read-all` | تعليم كمقروء | مسجل |

شكل الأخطاء: `{ "error": { "message": "...", "fields": { "email": "..." } } }`

## القواعد المنطقية
- السن 18+ (`MIN_DRIVING_AGE` في `src/config/constants.js`)، إيميل (قواعد Gmail + أخطاء شائعة)، موبايل مصري، باسورد قوي.
- مراجعة البلاغ بواسطة أدمن بس. القبول بيعمل/يدمج Hazard (نفس النوع خلال 30م = نفس الخطر) ويزوّد سمعة المبلّغ ويبعت إشعار.
- حل الخطر (طلب موافق عليه أو تعديل أدمن) بيبعت إشعار لكل من بلّغ أو صوّت عليه.
- كشف الـ AI: ثقة < 0.6 بيتهمل، ≥ 0.9 بيفعّل الخطر مباشرة، غير كده pending لحد تصويت المجتمع. (قابلة للتعديل: `AI_RULES`)
- مستخدم واحد = تصويت واحد على كل خطر، و reaction واحد على كل بوست.

## ملاحظات
- لا يوجد جدول للـ FCM device tokens في الـ ERD، فالإشعارات هنا داخل التطبيق فقط (Notifications/Receives). الـ push محتاج جدول/حقل للتوكن.
- Flutter على الإيميوليتر يكلم الـ API على `http://10.0.2.2:3000`.
