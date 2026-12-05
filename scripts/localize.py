"""Maintain explicit English/Arabic translations. Fails CI on missing static keys."""
from pathlib import Path
import re,json
ROOT=Path(__file__).resolve().parents[1]
PAIRS='''
Alarms|المنبهات
Siren|صفارة إنذار
Reveille|نداء الاستيقاظ
Ignition|انطلاقة
Pulse|نبض
Daybreak|شروق
Alarm sounds|أصوات المنبه
Built-in sounds|أصوات جاهزة
My audio|أصواتي
Import audio from Files|استيراد صوت من الملفات
Choose an unprotected MP3, M4A, WAV or another supported audio file. Pick the start of a clip up to 29 seconds long. The clip is copied to your iPhone and works offline.|اختر ملف MP3 أو M4A أو WAV غير محمي أو ملفاً صوتياً مدعوماً. حدّد بداية مقطع لا يتجاوز ٢٩ ثانية. يُحفظ المقطع على الآيفون ويعمل دون إنترنت.
Delete sound|حذف الصوت
Selected or used by an alarm. Choose another sound before deleting.|الصوت محدد أو مستخدم بمنبه. اختر صوتاً آخر قبل حذفه.
Siren and Reveille are more insistent alarm patterns. Loudness still depends on iPhone volume. Remove headphones before testing; never hold the speaker near your ears.|صفارة الإنذار ونداء الاستيقاظ نمطان أكثر إلحاحاً. تعتمد شدة الصوت على مستوى صوت الآيفون. انزع السماعات قبل التجربة وأبعد مكبر الصوت عن أذنيك.
Delete this sound?|هل تريد حذف هذا الصوت؟
Import audio|استيراد صوت
Imported audio|صوت مستورد
Sound name|اسم الصوت
Original duration|مدة الملف الأصلي
Clip starts at|بداية المقطع
Clip duration|مدة المقطع
Only this clip is saved. Apple Music subscription tracks and DRM-protected files cannot be imported. You must have the audio file in Files.|يُحفظ هذا المقطع فقط. لا يمكن استيراد أغاني اشتراك Apple Music أو الملفات المحمية بحقوق رقمية. يجب أن يكون لديك ملف الصوت في تطبيق «الملفات».
Import and select|استيراد واختيار
Preparing audio…|جارٍ تجهيز الصوت…
This audio cannot be decoded. Choose an unprotected audio file from Files.|تعذّرت قراءة هذا الصوت. اختر ملفاً صوتياً غير محمي من تطبيق «الملفات».
Choose a start time inside the audio file.|اختر وقت بداية داخل مدة الملف الصوتي.
The selected audio is empty or too short.|الملف الصوتي فارغ أو قصير جداً.
This sound is missing. Import it again or choose a built-in sound.|هذا الصوت مفقود. استورده مجدداً أو اختر صوتاً جاهزاً.
Your library holds up to 20 imported sounds. Delete an unused sound first.|تتسع المكتبة لـ٢٠ صوتاً مستورداً. احذف صوتاً غير مستخدم أولاً.
WakeForce 1.1|WakeForce 1.1
Allowed|مسموح
Denied|مرفوض
Not requested|لم يُطلب
Unknown|غير معروف
Not allowed|غير مسموح
Sound allowed|الصوت مسموح
Sound disabled|الصوت معطّل
Restricted|مقيّد
Scheduled system alarms|منبهات النظام المجدولة
Action needed|مطلوب إجراء
Dismiss message|إخفاء الرسالة
Finish wake-up|إنهاء الاستيقاظ
Open WakeForce|فتح WakeForce
Alarm ID|معرّف المنبه
Stop|إيقاف
Insights|الإحصاءات
Settings|الإعدادات
RISE WITH INTENTION|ابدأ يومك بإرادة
Own your morning.|صباحك ملكك.
Until your next alarm|حتى منبهك القادم
Your next chapter starts here.|بدايتك الجديدة من هنا.
Wake-up check scheduled|تمت جدولة تأكيد الاستيقاظ
I am awake|أنا مستيقظ
Make room for a better morning|استعد لصباح أفضل
Tap + to create your first alarm.|اضغط + لإنشاء منبهك الأول.
Edit alarm|تعديل المنبه
Enabled|مفعّل
Once|مرة واحدة
Delete alarm|حذف المنبه
Delete this alarm?|هل تريد حذف هذا المنبه؟
Delete|حذف
Start sleep log|بدء تسجيل النوم
Cancel sleep log|إلغاء تسجيل النوم
Sleep duration is measured from your manual sleep log to challenge completion. It is not medical sleep tracking.|تُحسب مدة النوم من بدء التسجيل يدوياً حتى إكمال التحدي. هذا ليس تتبعاً طبياً للنوم.
Add alarm|إضافة منبه
Time|الوقت
Label|العنوان
Repeat|التكرار
Wake challenge|تحدي الاستيقاظ
Challenge|التحدي
Difficulty|الصعوبة
math|الحساب
shake|الحركة
memory|الذاكرة
qr|رمز QR
easy|سهل
medium|متوسط
hard|صعب
Exact QR content|محتوى رمز QR المطابق
Scan target QR code|مسح رمز QR المستهدف
Keep the printed QR code somewhere you must get out of bed to reach. Content stays on this device.|ضع الرمز المطبوع في مكان يتطلب النهوض من السرير للوصول إليه. يبقى المحتوى على هذا الجهاز.
Strict mode|الوضع الصارم
Strict mode removes in-app snooze. iOS stop controls and emergency dismissal remain available.|يمنع الوضع الصارم الغفوة داخل التطبيق. تظل أدوات إيقاف iOS والإيقاف الطارئ متاحة.
Safety net|شبكة الأمان
Zero disables the check or backup. A backup is scheduled in advance. A wake-up check is scheduled after challenge completion; confirm from the dashboard to cancel it.|الصفر يعطّل التأكيد أو المنبه الاحتياطي. يُجدول الاحتياطي مسبقاً، ويُجدول تأكيد الاستيقاظ بعد إكمال التحدي. أكّد من لوحة المنبهات لإلغائه.
Sound & haptics|الصوت والاهتزاز
Sound|الصوت
Preview sound|معاينة الصوت
Escalate foreground sound|تصاعد الصوت أثناء فتح التطبيق
Foreground vibration|اهتزاز أثناء فتح التطبيق
Escalation and vibration apply while WakeForce is active. System alarm volume and haptics are controlled by iOS.|يعمل التصاعد والاهتزاز أثناء نشاط WakeForce. يتحكم iOS في صوت منبه النظام واهتزازه.
Cancel|إلغاء
Save|حفظ
Hearing safety|سلامة السمع
Play 4-second preview|تشغيل معاينة لمدة ٤ ثوانٍ
Remove headphones and keep the phone away from your ears. Preview gain is reduced, but device volume still matters.|انزع سماعات الأذن وأبعد الهاتف عن أذنيك. صوت المعاينة منخفض لكن مستوى صوت الجهاز يظل مؤثراً.
Time to rise.|حان وقت النهوض.
Start wake challenge|بدء تحدي الاستيقاظ
Snooze|غفوة
Emergency dismissal|إيقاف طارئ
Challenges protect dismissal inside WakeForce. iOS always allows you to stop its system alarm.|تحمي التحديات الإيقاف داخل WakeForce. يتيح iOS دائماً إيقاف منبه النظام.
Use this if you feel unwell, cannot safely complete a challenge, or need to stop immediately. This is recorded as an emergency dismissal.|استخدم هذا إذا شعرت بتوعك أو تعذّر إكمال التحدي بأمان أو احتجت للإيقاف فوراً. يُسجل ذلك كإيقاف طارئ.
Type STOP to confirm.|اكتب STOP للتأكيد.
Stop alarm|إيقاف المنبه
Answer|الإجابة
Check answer|تحقق من الإجابة
Gently move your phone|حرّك هاتفك برفق
Keep a secure grip. Do not shake forcefully. Stop if movement is uncomfortable; emergency dismissal is always available.|أمسك الهاتف بإحكام ولا تهزه بعنف. توقف إذا سببت الحركة انزعاجاً؛ الإيقاف الطارئ متاح دائماً.
Motion is unavailable. Use emergency dismissal.|استشعار الحركة غير متاح. استخدم الإيقاف الطارئ.
Remember the numbered order|تذكّر ترتيب الأرقام
Tap the cells in order|اضغط الخانات بالترتيب
The pattern hides after 5 seconds.|يختفي النمط بعد ٥ ثوانٍ.
Scan your saved QR code|امسح رمز QR المحفوظ
Open camera|فتح الكاميرا
Try again|حاول مجدداً
Point the camera at a QR code|وجّه الكاميرا نحو رمز QR
Camera access needed|مطلوب إذن الكاميرا
Allow camera access in Settings to scan your QR code.|اسمح باستخدام الكاميرا في الإعدادات لمسح رمز QR.
Open Settings|فتح الإعدادات
Scan QR code|مسح رمز QR
Camera unavailable. Use emergency dismissal if needed.|الكاميرا غير متاحة. استخدم الإيقاف الطارئ عند الحاجة.
Your mornings|صباحاتك
Challenges completed|التحديات المكتملة
Snoozes|مرات الغفوة
Emergency dismissals|مرات الإيقاف الطارئ
Average challenge time|متوسط وقت التحدي
Sleep log|سجل النوم
Start a sleep log on the Alarms tab. Complete a morning challenge to record its duration.|ابدأ سجل النوم من تبويب المنبهات. أكمل تحدي الصباح لتسجيل مدته.
Recent sleep duration in hours|مدة النوم الأخيرة بالساعات
Average hours|متوسط الساعات
Manual estimates only. No HealthKit data or automatic sleep detection.|تقديرات يدوية فقط. لا تُستخدم بيانات HealthKit أو الرصد التلقائي للنوم.
Recent activity|النشاط الأخير
Your wake history will appear here.|سيظهر سجل استيقاظك هنا.
completed|مكتمل
snoozed|غفوة
emergency|إيقاف طارئ
ringing|يرن
Personalize|التخصيص
Language|اللغة
System|النظام
English|English
Appearance|المظهر
Dark|داكن
Light|فاتح
Reliability|الموثوقية
Permissions & diagnostics|الأذونات والتشخيص
Limits & hearing safety|القيود وسلامة السمع
Review onboarding|مراجعة المقدمة
Private by design|خصوصيتك أساس التصميم
Alarms, QR targets and statistics stay on your device. No account, ads, subscriptions or network service. iOS device backups may include your local app data.|تبقى المنبهات ورموز QR والإحصاءات على جهازك. بلا حساب أو إعلانات أو اشتراكات أو خدمة شبكية. قد تشمل نسخ iOS الاحتياطية بيانات التطبيق المحلية.
Status|الحالة
Alarm backend|نظام جدولة المنبهات
Authorization|الإذن
Camera|الكاميرا
Pending notifications|الإشعارات المعلّقة
Device media volume|مستوى صوت الوسائط
Media volume is not the system alarm volume. WakeForce cannot read Focus, silent switch state, or all system alarm settings.|صوت الوسائط ليس صوت منبه النظام. لا يستطيع WakeForce قراءة حالة التركيز أو الوضع الصامت أو جميع إعدادات منبهات النظام.
Request alarm permission|طلب إذن المنبهات
Refresh diagnostics|تحديث التشخيص
Test ringing screen|اختبار شاشة الرنين
Test alarm|منبه تجريبي
Test mode creates no system alarm. Use a real alarm a few minutes ahead to test Lock Screen delivery on your iPhone.|لا ينشئ الاختبار منبهاً للنظام. اضبط منبهاً حقيقياً بعد بضع دقائق لاختبار ظهوره على شاشة قفل iPhone.
Diagnostics|التشخيص
System controls|أدوات النظام
iOS 26+ AlarmKit can alert through Focus and silent mode when authorized. iOS retains its own stop control. WakeForce cannot force a challenge before that control stops the system alert.|يستطيع AlarmKit على iOS 26 والأحدث التنبيه عبر التركيز والوضع الصامت عند منحه الإذن. يحتفظ iOS بأداة الإيقاف الخاصة به، ولا يستطيع WakeForce فرض تحدٍ قبل إيقاف تنبيه النظام بها.
On older iOS, notifications are brief alerts, not continuous alarms. Focus, silent mode, notification permissions, sound settings and system limits can prevent audible delivery. No critical-alert entitlement is used.|في إصدارات iOS الأقدم تكون الإشعارات تنبيهات قصيرة وليست منبهات مستمرة. قد تمنع إعدادات التركيز والصامت والأذونات والصوت وقيود النظام صدور الصوت. لا يُستخدم استحقاق التنبيهات الحرجة.
Force-quitting or suspending WakeForce stops in-app audio, motion challenges and timers. Previously accepted system alarms and local notifications are system-managed; always test your exact iOS version and device. An app cannot prevent uninstalling, shutdown, permission revocation or system dismissal.|يوقف إغلاق WakeForce قسرياً أو تعليقه الصوت والتحديات والمؤقتات داخله. يدير النظام المنبهات والإشعارات المقبولة مسبقاً؛ اختبر دائماً جهازك وإصدار iOS. لا يستطيع التطبيق منع الحذف أو إيقاف الجهاز أو سحب الأذونات أو الإيقاف من النظام.
Volume & movement|الصوت والحركة
WakeForce never changes system volume. Foreground audio gradually increases its own gain only, up to 70%. Actual loudness depends on device volume and audio routing. Bluetooth and headphones can change where sound plays.|لا يغيّر WakeForce صوت النظام. يزيد صوت التطبيق النشط تدريجياً حتى ٧٠٪ فقط. تعتمد شدة الصوت الفعلية على مستوى الجهاز ومسار الصوت، وقد يغيّر البلوتوث وسماعات الأذن موضع تشغيله.
Preview uses 15% app gain and stops after 4 seconds. Remove headphones, keep the phone away from your ears and start with low device volume. Stop immediately if sound causes discomfort. Do not rely on a phone alarm for safety-critical needs.|تستخدم المعاينة ١٥٪ من صوت التطبيق وتتوقف بعد ٤ ثوانٍ. انزع السماعات وأبعد الهاتف عن أذنيك وابدأ بصوت جهاز منخفض. توقف فوراً عند الانزعاج. لا تعتمد على منبه هاتف للاحتياجات المرتبطة بالسلامة.
Shake gently with a secure grip. If movement, vision, hearing or camera access is difficult, choose another challenge or use emergency dismissal.|حرّك الهاتف برفق مع إمساكه بإحكام. إذا صعبت الحركة أو الرؤية أو السمع أو استخدام الكاميرا، اختر تحدياً آخر أو استخدم الإيقاف الطارئ.
Scheduling|الجدولة
Repeats follow the device calendar and local time. Recheck alarms after travel, daylight-saving changes, restoring a backup or reinstalling. Backups are scheduled independently; they are not proof that you woke up. A wake-up check is scheduled only after in-app completion.|تتبع التكرارات تقويم الجهاز وتوقيته المحلي. راجع المنبهات بعد السفر أو تغيير التوقيت الصيفي أو استعادة نسخة احتياطية أو إعادة التثبيت. تُجدول المنبهات الاحتياطية مستقلة ولا تثبت استيقاظك. يُجدول تأكيد الاستيقاظ بعد الإكمال داخل التطبيق فقط.
Keep a separate trusted alarm until you have tested WakeForce on your device, including a locked screen, Focus, silent mode, Bluetooth and a restart.|احتفظ بمنبه موثوق منفصل حتى تختبر WakeForce على جهازك مع قفل الشاشة والتركيز والصامت والبلوتوث وإعادة التشغيل.
Limits & safety|القيود والسلامة
Meet your morning force.|تعرّف على قوة صباحك.
Wake your mind.|أيقظ ذهنك.
Know your safety net.|تعرّف على شبكة أمانك.
Original sounds. Purposeful challenges. A calmer start, earned.|أصوات أصلية وتحديات هادفة لبداية أهدأ تستحقها.
Choose math, gentle motion, memory or a QR code. Strict mode disables in-app snooze. Emergency dismissal remains available.|اختر الحساب أو الحركة اللطيفة أو الذاكرة أو رمز QR. يعطّل الوضع الصارم الغفوة داخل التطبيق مع بقاء الإيقاف الطارئ متاحاً.
Allow alarms, review the system limits, and test a real alarm on your device. iOS always retains its system stop controls.|اسمح بالمنبهات وراجع قيود النظام واختبر منبهاً حقيقياً على جهازك. يحتفظ iOS دائماً بأدوات إيقاف النظام.
Read limits & hearing safety|اقرأ القيود وسلامة السمع
Allow alarms|السماح بالمنبهات
Begin|ابدأ
Continue|متابعة
Open WakeForce to complete your challenge.|افتح WakeForce لإكمال التحدي.
Alarm permission is required. Open Settings to allow alarms.|إذن المنبهات مطلوب. افتح الإعدادات للسماح بها.
Check the alarm settings and QR target.|تحقق من إعدادات المنبه ورمز QR المستهدف.
Too many scheduled notifications. Reduce repeats or backup alarms.|الإشعارات المجدولة كثيرة. قلّل التكرارات أو المنبهات الاحتياطية.
Saved data could not be read. The original file has been preserved. Restore a backup before saving changes.|تعذّرت قراءة البيانات المحفوظة. حُفظ الملف الأصلي. استعد نسخة احتياطية قبل حفظ التغييرات.
Questions: %lld|الأسئلة: %lld
Snooze minutes: %lld|دقائق الغفوة: %lld
Wake-up check minutes: %lld|دقائق تأكيد الاستيقاظ: %lld
Backup minutes: %lld|دقائق المنبه الاحتياطي: %lld
Question %lld of %lld|السؤال %lld من %lld
Cell %lld|الخانة %lld
Cell %lld, order %lld|الخانة %lld، الترتيب %lld
Page %lld of 3|الصفحة %lld من ٣
%lld / 15|%lld / ١٥
'''
translations=dict(line.split('|',1) for line in PAIRS.strip().splitlines())
for key in ['WakeForce','WakeForce 1.0','STOP','OK','العربية']:
    translations[key]=key
for lang in ['en','ar']:
    directory=ROOT/'WakeForce'/f'{lang}.lproj'; directory.mkdir(exist_ok=True)
    def q(s): return json.dumps(s,ensure_ascii=False)
    (directory/'Localizable.strings').write_text('\n'.join(f'{q(k)} = {q(v if lang=="ar" else k)};' for k,v in sorted(translations.items()))+'\n',encoding='utf-8')
    info={'NSAlarmKitUsageDescription':('WakeForce schedules the wake-up alarms, backups and checks you choose.','يجدول WakeForce منبهات الاستيقاظ والاحتياط والتأكيد التي تختارها.'),'NSCameraUsageDescription':('Scan a QR code you choose to complete your wake-up challenge. No images are saved or uploaded.','امسح رمز QR الذي تختاره لإكمال تحدي الاستيقاظ. لا تُحفظ الصور ولا تُرفع.'),'NSMotionUsageDescription':('Measure gentle phone movement during your chosen shake challenge.','قياس حركة الهاتف اللطيفة أثناء تحدي الحركة الذي تختاره.')}
    (directory/'InfoPlist.strings').write_text('\n'.join(f'{q(k)} = {q(v[lang=="ar"])};' for k,v in info.items())+'\n',encoding='utf-8')
print(f'Generated {len(translations)} English and Arabic strings')
