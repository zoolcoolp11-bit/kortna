# كورتنا (Kortna) — كرة قدم في ملعب ليلي

لعبة كرة قدم 3D (٤ ضد ٤) بـGodot 4.3 (GL Compatibility) على أندرويد: ملعب عشب ليلي تحت ٤ أبراج كشافات، مدرجات وحشود، شباك أهداف، لوحة نتائج، وكاميرا سينمائية.

## اللعب
- ٤ ضد ٤: حارس + ٣ لاعبين لكل فريق، مباراة دقيقتين.
- تحكم: عصا يسار للحركة، «تسديد» (اضغط مطولاً لقوة أكبر)، «تمرير»، «سرعة» (تستهلك اللياقة).
- كيبورد للتجربة: WASD/الأسهم + مسافة تسديد + E تمرير + Shift سرعة.
- بعد الهدف: احتفال + كاميرا دورانية + كونفيتي، ثم ضربة البداية من جديد.
- قوائم عربية بخط Noto Kufi: ابدأ المباراة / الإعدادات (الصوت، الظلال، الجودة، الحشود) / حول اللعبة.

## الأصل (كلها مرخّصة، تُنزّل وقت البناء مع بدائل إجرائية)
- الشخصيات: **Ultimate Animated Character Pack** من Quaternius — **CC0** (نسخ GLB من مستودع Yametech12/ghostname-3d-assets، فيها 16–17 أنيميشن: مشي، جري، ركض، رقص...).
- التكسترات: ambientCG — CC0 (Grass004، Plaster001، PavingStones026، Bricks075A، Asphalt026A).
- الأصوات: جمهور (OpenGameArt CC0 — StarNinjas)، صافرة حكم (Wikimedia Commons — SpliceSound)، تصفيق (OpenGameArt CC0 — qubodup)، والباقي مولّد بالكود كبديل.
- الخط: Noto Kufi Arabic (SIL OFL) مع خط Droid Kufi المرفق كبديل (Apache 2.0).
- كل أشكال الكرة، الشباك، الحشود، السماء، الأيقونة مولّدة إجرائياً بالكود.

## البناء
GitHub Actions — `.github/workflows/build.yml`: يستورد المشروع، يشغّل اختباراً ذاتياً للمباراة (headless)، يلتقط لقطات حقيقية من داخل اللعبة (Xvfb + OpenGL برمجي Mesa llvmpipe) ويحفظها في `screenshots/` ويرفعها كأرتيفاكت، ثم يصدّر APK تجريبي arm64 ويرفعه على إصدار `latest`.

لقطات الشاشة في `screenshots/`: القائمة الرئيسية، ضربة البداية، تسديدة على المرمى، احتفال الهدف، شاشة النتيجة.
لتوليدها محلياً: `xvfb-run -a godot --path . --rendering-driver opengl3 -- --screenshots`

الرابط المباشر: https://github.com/zoolcoolp11-bit/kortna/releases/latest/download/kortna-debug.apk
