# بوابة GTA-GHIBLI: صفحة 404 والحماية واستعادة المصدر

## صفحة 404 السابقة

هذا الفرع مبني على فرع Vercel السابق الذي يتضمن الصفحة العربية المخصصة `src/404.html`، ومسار `src/api/404-view.js`، ومكتبة Grafana، واختبارات الصفحة والمسار. الصفحة تعرض 404 للروابط غير الموجودة، وتحتوي على `noindex` و`noarchive`، وتسجل عدّاداً محدود البيانات عند مشاهدة الصفحة.

**مهم أمنياً:** صفحة 404 ليست نظام مصادقة ولا تمنع وحدها الوصول إلى ملفات اللعبة أو واجهات API. طبقة التحكم بالوصول منفصلة؛ فحص Vercel للمشروع أظهر أن SSO Protection مفعّلة على جميع أنواع النشر. لا نغيّر إعدادات الحماية هنا.

## الروابط

- [فتح هذا الفرع](https://github.com/dzdfast-art/GTA-GHIBLI/tree/recovery/browser-404-decrypt-20261217)
- [فتح صفحة 404 في الشيفرة](https://github.com/dzdfast-art/GTA-GHIBLI/blob/recovery/browser-404-decrypt-20261217/src/404.html)
- [فتح مسار عدّاد 404](https://github.com/dzdfast-art/GTA-GHIBLI/blob/recovery/browser-404-decrypt-20261217/src/api/404-view.js)
- [فتح اختبارات 404](https://github.com/dzdfast-art/GTA-GHIBLI/tree/recovery/browser-404-decrypt-20261217/src/test)
- [سير عمل اختبارات 404](https://github.com/dzdfast-art/GTA-GHIBLI/actions/workflows/404-page-check.yml)
- [سير عمل فك التشفير](https://github.com/dzdfast-art/GTA-GHIBLI/actions/workflows/decrypt-historical-game-asset.yml)
- [إعدادات المستودع](https://github.com/dzdfast-art/GTA-GHIBLI/settings)
- [أسرار GitHub Actions](https://github.com/dzdfast-art/GTA-GHIBLI/settings/secrets/actions/new)

## شرط الاستعادة

المستودع لا يزال عاماً في آخر تحقق؛ لذلك سير عمل فك التشفير يرفض العمل حتى يصبح المستودع خاصاً. بعد تحويله إلى Private أضف السرّين التاليين:

1. `RECOVERY_PGP_PRIVATE_KEY`: محتوى المفتاح الخاص المحفوظ لديك.
2. `RECOVERY_PGP_PASSPHRASE`: كلمة مرور المفتاح.

لا تضع هاتين القيمتين في ملفات المستودع أو رسائل GitHub أو سجلات Actions، ولا ترسلهما إلى ChatGPT.

## تشغيل الاستعادة بعد إعداد الخصوصية والأسرار

1. افتح [ملف RUN.txt](https://github.com/dzdfast-art/GTA-GHIBLI/edit/recovery/browser-404-decrypt-20261217/recovery-browser/RUN.txt).
2. بعد استكمال الشروط، بدّل `WAITING` إلى `RUN`.
3. استخدم رسالة Commit تحتوي النص: `Start private source recovery [decrypt-now]`.
4. افتح [سجل فك التشفير](https://github.com/dzdfast-art/GTA-GHIBLI/actions/workflows/decrypt-historical-game-asset.yml).

عند نجاح العملية ستظهر الملفات المرشحة داخل `recovered/game-asset-variants/` لفتحها مباشرة في GitHub. لن يتم ترقية أي نسخة تلقائياً إلى `src/api/game-asset.js`، ولن يتغير `main`، ولن يحدث نشر Production.

## إثبات سلامة الأرشيف

- SHA-256 للأرشيف المشفر: `c87aa8929fd59f482f65baf53d62df1874074a27f3be374eb1c863474d548bea`
- بصمة المفتاح المطلوبة: `3970F058361F1F3C83F6CFA1A099DD97E0A6C957`
