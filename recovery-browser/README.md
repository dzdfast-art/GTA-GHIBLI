# بوابة استعادة game-asset.js — GTA-GHIBLI

هذه البوابة مخصصة لاستعادة النسخ التاريخية الأربع وعرضها كملفات داخل GitHub، دون Termux ودون تنزيل أي أداة أو ملف على الهاتف.

## الروابط المباشرة

- [فتح هذا الفرع](https://github.com/dzdfast-art/GTA-GHIBLI/tree/recovery/browser-decrypt-20261217)
- [فتح سير عمل فك التشفير](https://github.com/dzdfast-art/GTA-GHIBLI/actions/workflows/decrypt-historical-game-asset.yml)
- [إعدادات خصوصية المستودع](https://github.com/dzdfast-art/GTA-GHIBLI/settings)
- [إضافة أسرار Actions](https://github.com/dzdfast-art/GTA-GHIBLI/settings/secrets/actions/new)
- [فتح ملف تشغيل الاستعادة](https://github.com/dzdfast-art/GTA-GHIBLI/edit/recovery/browser-decrypt-20261217/recovery-browser/RUN.txt)

## شرط أمان إلزامي قبل التشغيل

آخر فحص للمستودع بتاريخ 17 ديسمبر 2026 أظهر أنه **عام (Public)**. لا تشغّل الاستعادة قبل تحويل المستودع إلى **Private**؛ سير العمل يرفض العمل تلقائياً ما دام المستودع عاماً، حتى لا تُنشر ملفات المصدر المستعادة للعموم.

بعد جعل المستودع خاصاً، أضف السرّين التاليين من صفحة أسرار Actions:

1. الاسم: `RECOVERY_PGP_PRIVATE_KEY`
   القيمة: المحتوى الكامل لملف المفتاح الخاص المحفوظ لديك، بما في ذلك سطرا BEGIN وEND.
2. الاسم: `RECOVERY_PGP_PASSPHRASE`
   القيمة: كلمة مرور ذلك المفتاح.

لا تضع المفتاح أو كلمة المرور في ملف داخل المستودع، أو في رسالة، أو في سجل Actions. لا ترسلهما إلى ChatGPT. لا يلزم `VERCEL_TOKEN` لهذه المرحلة؛ حزمة المصدر المشفّرة محفوظة بالفعل في هذا الفرع.

## تشغيل الاستعادة من واجهة GitHub

1. بعد جعل المستودع خاصاً وإضافة السرّين، افتح [ملف RUN.txt](https://github.com/dzdfast-art/GTA-GHIBLI/edit/recovery/browser-decrypt-20261217/recovery-browser/RUN.txt).
2. اضغط ✏️ Edit، واستبدل النص بكلمة `RUN`.
3. في رسالة الـCommit اكتب بالضبط: `Start private source recovery [decrypt-now]`.
4. اضغط **Commit changes**. هذا التعديل على هذا الفرع فقط هو الذي يشغّل GitHub Actions.
5. افتح [سجل Actions](https://github.com/dzdfast-art/GTA-GHIBLI/actions/workflows/decrypt-historical-game-asset.yml)، ثم افتح أحدث تشغيل.

## أين ستظهر الملفات؟

عند نجاح التشغيل، تُكتب النسخ الأربع وملف manifest في:

`recovered/game-asset-variants/`

- `game-asset-earliest-signed-url.js`
- `game-asset-streaming-get-v2.js`
- `game-asset-streaming-get-v3.js`
- `game-asset-production-current.js`
- `recovery-manifest.csv`

هذه نسخ مرشحة للمراجعة والمقارنة فقط. لن يستبدل سير العمل `src/api/game-asset.js`، ولن يعدّل `main`، ولن ينشئ Merge أو ينفّذ أي نشر Production.

## بيانات سلامة الحزمة المشفّرة

- SHA-256 لملف PGP المشفّر: `c87aa8929fd59f482f65baf53d62df1874074a27f3be374eb1c863474d548bea`
- بصمة المفتاح المطلوبة: `3970F058361F1F3C83F6CFA1A099DD97E0A6C957`
- سير العمل يتحقق من SHA-256 للحزمة وبصمة المفتاح قبل فك التشفير.

**ملاحظة:** الملفات المفكوكة لا تظهر إلا بعد نجاح التشغيل، وبعد أن يصبح المستودع خاصاً وتكون الأسرار صحيحة.