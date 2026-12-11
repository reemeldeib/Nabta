/* Shared display translations. Never translates payloads or saved user text. */
(() => {
  'use strict';
  const dictionary = {
    "This drone is occupied by scan #{0} ({1}). Complete that scan before approving this request.": "هذه الطائرة مشغولة بالمسح رقم {0} ({1}). أكمل هذا المسح قبل اعتماد الطلب الحالي.",
    "The assigned Executor completes preparation and marks the drone ready. The Operator then launches and completes the scan. Refresh after completion to approve the waiting request.": "يُكمل المنفّذ المكلّف التجهيز ويؤكد جاهزية الطائرة، ثم يبدأ المشغّل المسح ويُكمله. حدّث البيانات بعد اكتماله لاعتماد الطلب المنتظر.",
    "Open active scan #{0}": "فتح المسح النشط رقم {0}",
    "This drone is already preparing or running another scan. Complete that scan, then refresh and approve this request.": "هذه الطائرة قيد التجهيز أو التشغيل لمسح آخر. أكمل ذلك المسح، ثم حدّث البيانات واعتمد الطلب الحالي.",
    "Home": "الرئيسية",
    "Farm": "المزرعة",
    "Budget": "الميزانية",
    "Payback": "العائد المالي",
    "Report": "التقارير",
    "Crops": "المحاصيل",
    "Map": "خريطة العناصر",
    "Review": "المراجعة",
    "Scan": "المسح",
    "Plan": "الخطة",
    "Run": "التشغيل",
    "Today": "مهام اليوم",
    "Tank": "الخزان",
    "Help": "المساعدة",
    "Farm Owner": "مالك المزرعة",
    "Farm Manager": "مدير المزرعة",
    "Operator": "مشغّل المعدات",
    "Executor": "منفّذ المهام",
    "Language": "اللغة",
    "Nabta": "نبتة",
    "Nabta · Farm workspace": "نبتة · إدارة المزرعة",
    "Precision agriculture · from scan to recorded application": "الزراعة الدقيقة · من المسح إلى التسميد الموثّق",
    "Authenticated account": "الحساب المسجّل",
    "Nabta workspace": "مساحة عمل نبتة",
    "Refresh": "تحديث",
    "Sign out": "تسجيل الخروج",
    "Sign in": "تسجيل الدخول",
    "Show": "إظهار",
    "Hide": "إخفاء",
    "Show password": "إظهار كلمة المرور",
    "Hide password": "إخفاء كلمة المرور",
    "Email address": "البريد الإلكتروني",
    "Password": "كلمة المرور",
    "Secure workspace": "مساحة عمل آمنة",
    "Welcome back": "أهلاً بعودتك",
    "Sign in to your farm account": "سجّل الدخول إلى حساب مزرعتك",
    "Precision agriculture": "الزراعة الدقيقة",
    "Grow with clarity.": "زراعة بقرارات أوضح.",
    "Your farm, your team, one recorded workflow.": "مزرعتك وفريقك في دورة عمل واحدة موثّقة.",
    "Use your existing account. Passwords are never saved by Nabta’s application code.": "استخدم حسابك الحالي. تطبيق نبتة لا يحفظ كلمات المرور.",
    "From scan to evidence.": "من المسح إلى نتائج موثّقة.",
    "Your own authenticated Nabta workspace.": "مساحة عملك في نبتة بعد التحقق من حسابك.",
    "Prepare, approve and apply one recorded plan across your farm team.": "جهّز خطة موثّقة وراجعها واعتمدها ونفّذها بالتعاون مع فريق المزرعة.",
    "Sign in to your own account": "سجّل الدخول بحسابك الشخصي",
    "See your farm and assigned responsibilities": "اطّلع على مزرعتك ومسؤولياتك المكلّف بها",
    "Work from persisted records": "اعمل استناداً إلى السجلات المحفوظة",
    "Hardware readings and equipment are simulated. Accounts and database operations are real. Your role is assigned by the project administrator.": "قراءات الأجهزة وتشغيل المعدات محاكاة. الحسابات وعمليات قاعدة البيانات فعلية. يحدّد مسؤول المشروع صلاحيات دورك.",
    "Account access": "صلاحية الوصول إلى الحساب",
    "Connecting to Nabta": "جارٍ الاتصال بنبتة",
    "Restoring and verifying your session…": "جارٍ استعادة جلسة الدخول والتحقق منها…",
    "Retry connection": "إعادة محاولة الاتصال",
    "Signing in…": "جارٍ تسجيل الدخول…",
    "Saving…": "جارٍ الحفظ…",
    "Refreshing…": "جارٍ التحديث…",
    "Connecting": "جارٍ الاتصال",
    "Synced ": "آخر تحديث: ",
    "Simulated hardware": "محاكاة المعدات",
    "Farm onboarding": "تسجيل المزرعة",
    "Onboarding": "التسجيل الأولي",
    "Welcome to Nabta": "مرحباً بك في نبتة",
    "Recorded team member": "عضو الفريق المسجّل",
    "Review approvals and track the farm’s recorded outcomes.": "راجع طلبات الاعتماد وتابع النتائج المسجّلة للمزرعة.",
    "Keep planting stages current and review application plans.": "حدّث مراحل نمو المحاصيل وراجع خطط التسميد.",
    "Scan, plan and run approved operations with recorded evidence.": "أجرِ المسح وأعدّ الخطط وشغّل العمليات المعتمدة مع توثيق النتائج.",
    "Complete assigned preparation, loading and corrective actions.": "أنجز مهام التجهيز والتعبئة والإجراءات التصحيحية المكلّف بها.",
    "Live hand-offs": "متابعة انتقال المهام",
    "Scan approval": "اعتماد المسح",
    "Prepare and scan": "التجهيز والمسح",
    "Plan review": "مراجعة الخطة",
    "Budget approval": "اعتماد الميزانية",
    "Apply and verify": "التسميد والتحقق",
    "Counts reflect records visible to your account (latest 100 per history). Refresh retrieves other users’ changes. No role switching or database reset is available.": "تعكس الأعداد السجلات المسموح لحسابك بعرضها، بحد أقصى آخر ١٠٠ سجل لكل قائمة. استخدم التحديث لعرض تغييرات الفريق. لا يمكن تبديل الأدوار أو إعادة ضبط قاعدة البيانات.",
    "Hardware is simulated. Financial projections are assumptions, and incomplete work is never claimed as achieved savings.": "المعدات تعمل بالمحاكاة، والتوقعات المالية مبنية على افتراضات. لا يُعرض العمل غير المكتمل على أنه وفر محقّق.",
    "Persisted demonstration records · simulated readings and equipment · agronomic and price assumptions": "سجلات تجريبية محفوظة · محاكاة القراءات والمعدات · افتراضات زراعية وسعرية",
    "{0} awaiting Owner": "بانتظار المالك: {0}",
    "{0} awaiting Manager": "بانتظار المدير: {0}",
    "{0} active scans": "عمليات المسح النشطة: {0}",
    "{0} active missions": "مهام التشغيل النشطة: {0}",
    "{0} · authenticated workspace": "{0} · مساحة عمل بحساب موثّق",
    "Scan history": "سجل المسح",
    "Latest authorized scans": "أحدث عمليات المسح المسموح بعرضها",
    "Plans awaiting your decision": "خطط تنتظر قرارك",
    "Recorded workflow state": "حالة دورة العمل المسجّلة",
    "Active robot missions": "مهام الروبوت النشطة",
    "Ready, running or paused": "جاهزة أو قيد التشغيل أو متوقفة مؤقتاً",
    "Budget requests ({0})": "طلبات الميزانية ({0})",
    "Plan reviews ({0})": "مراجعات الخطط ({0})",
    "Planting records and stages": "سجلات الزراعة ومراحل النمو",
    "Recorded decisions": "القرارات المسجّلة",
    "No recorded decisions": "لا توجد قرارات مسجّلة",
    "Scan #{0}": "عملية المسح رقم {0}",
    "Plan #{0}": "الخطة رقم {0}",
    "Plan #{0} · revision {1}": "الخطة رقم {0} · الإصدار {1}",
    "Approved {0}": "تم الاعتماد في {0}",
    "Manager review {0} · budget {1}": "مراجعة المدير: {0} · الميزانية: {1}",
    "Scan requests": "طلبات المسح",
    "Approve scan": "اعتماد المسح",
    "Reject scan": "رفض المسح",
    "No scan approval requests.": "لا توجد طلبات مسح بانتظار الاعتماد.",
    "Pending budget requests": "طلبات الميزانية المعلّقة",
    "Pending plan reviews": "خطط بانتظار المراجعة",
    "From {0}": "مقدّمة من {0}",
    "Review plan #{0}": "مراجعة الخطة رقم {0}",
    "No plan decisions are waiting for you.": "لا توجد خطط تنتظر قرارك.",
    "Farm name": "اسم المزرعة",
    "Location": "الموقع",
    "Total feddans": "إجمالي المساحة بالفدان",
    "Farm segment": "فئة المزرعة",
    "Medium": "متوسطة",
    "Large": "كبيرة",
    "Soil": "نوع التربة",
    "Sandy": "رملية",
    "Clay": "طينية",
    "Loam": "طميية",
    "Irrigation": "نظام الري",
    "Drip": "بالتنقيط",
    "Pivot": "محوري",
    "Flood": "بالغمر",
    "Register farm": "تسجيل المزرعة",
    "No farm is assigned. Contact your administrator.": "لم تُربط مزرعة بهذا الحساب. تواصل مع المسؤول.",
    "Block {0}": "القطاع {0}",
    "Zone {0}": "المنطقة {0}",
    "No zones": "لا توجد مناطق",
    "Owner can create them below.": "يمكن للمالك إضافتها أدناه.",
    "Add a block or zone": "إضافة قطاع أو منطقة",
    "Existing layout cannot be edited or deleted in this backend. New areas must fit the stored parent area.": "لا يتيح النظام الحالي تعديل التقسيم المسجّل أو حذفه. يجب ألا تتجاوز المساحات الجديدة مساحة القطاع أو المزرعة التابعة لها.",
    "Create block": "إنشاء قطاع",
    "Block code": "رمز القطاع",
    "Block feddans": "مساحة القطاع بالفدان",
    "Create zone": "إنشاء منطقة",
    "Parent block": "القطاع التابع له",
    "Zone code": "رمز المنطقة",
    "Zone feddans": "مساحة المنطقة بالفدان",
    "Authorized equipment": "المعدات المسموح بعرضها",
    "No equipment": "لا توجد معدات",
    "Maintenance history": "سجل الصيانة",
    "No maintenance records": "لا توجد سجلات صيانة",
    "Block {0} · {1} fd": "القطاع {0} · {1} فدان",
    "Crop": "المحصول",
    "Calendar stage": "مرحلة النمو حسب التقويم",
    "Configuration needs review": "تحتاج الإعدادات إلى مراجعة",
    "Reference {0} · week {1}": "تاريخ مرجعي: {0} · الأسبوع {1}",
    "{0} · planted {1}": "{0} · تاريخ الزراعة: {1}",
    "{0} · current configured target": "{0} · المستهدف المحدّد حالياً",
    "End this planting": "إنهاء هذه الزراعة",
    "End state": "حالة الإنهاء",
    "Harvested": "تم الحصاد",
    "Cancelled": "ملغاة",
    "End this active planting? Its history remains, and active plans may need revision.": "هل تريد إنهاء هذه الزراعة النشطة؟ سيُحفظ سجلها، وقد تحتاج الخطط النشطة إلى مراجعة.",
    "Save planting": "حفظ الزراعة",
    "Season / planting label": "الموسم أو اسم العروة",
    "Planting date": "تاريخ الزراعة",
    "Growth reference / pruning date": "التاريخ المرجعي للنمو أو التقليم",
    "Expected harvest (optional)": "موعد الحصاد المتوقع (اختياري)",
    "Planting history": "سجل الزراعات",
    "present": "حتى الآن",
    "{0} · {1} to {2}": "{0} · من {1} إلى {2}",
    "No records": "لا توجد سجلات",
    "The Owner needs to configure blocks before planting.": "يجب على المالك إعداد القطاعات قبل تسجيل الزراعة.",
    "Plan history": "سجل الخطط",
    "Mission history": "سجل مهام التشغيل",
    "Revision {0} · {1}": "الإصدار {0} · {1}",
    " · revision {0}": " · الإصدار {0}",
    "Return reason": "سبب الإعادة للمراجعة",
    "Zone": "المنطقة",
    "Zone ": "المنطقة ",
    "Product": "المنتج",
    "Product ": "المنتج ",
    "{0} kg/fd · {1} · order {2}": "{0} كجم/فدان · {1} · الترتيب {2}",
    "Planned product cost": "تكلفة السماد المخطّطة",
    "Frozen price and area snapshots": "الأسعار والمساحات المثبّتة عند إعداد الخطة",
    "Blanket comparison": "المقارنة بالتسميد الشامل",
    "Planning estimate, not achieved savings": "تقدير تخطيطي وليس وفراً محقّقاً",
    "Select an available plan to see its items.": "اختر خطة متاحة لعرض بنودها.",
    "Open Map to create a draft": "افتح الخريطة لإنشاء مسودة",
    "{0} item(s) no longer match the current planting, growth stage or product limits. Review the crop calendar and revise/re-add affected items before approval or execution.": "هناك {0} بند لا يتوافق مع الزراعة الحالية أو مرحلة النمو أو حدود المنتج. راجع تقويم المحصول وعدّل البنود المعنية أو أعد إضافتها قبل الاعتماد أو التنفيذ.",
    "Save item #{0}": "حفظ البند رقم {0}",
    "{0} rate · kg/fd": "معدل المنطقة {0} · كجم/فدان",
    "Order": "الترتيب",
    "Tank number": "رقم الخزان",
    "Remove this draft item": "حذف هذا البند من المسودة",
    "Remove this unsubmitted item?": "هل تريد حذف هذا البند الذي لم يُرسل للمراجعة؟",
    "Add zones on Map": "إضافة مناطق من الخريطة",
    "Send for Manager review": "إرسال إلى المدير للمراجعة",
    "Clear draft items": "حذف بنود المسودة",
    "Returned: {0} A revision is a new empty draft; add the intended items again.": "أُعيدت للمراجعة: {0} الإصدار الجديد مسودة فارغة؛ أضف البنود المطلوبة من جديد.",
    "Review the recorded reason.": "راجع السبب المسجّل.",
    "Create revised draft": "إنشاء مسودة معدّلة",
    "Approve for Owner budget review": "اعتماد الخطة وإحالتها للمالك لمراجعة الميزانية",
    "Request revision": "طلب تعديل",
    "Approve budget": "اعتماد الميزانية",
    "Return budget for revision": "إعادة الميزانية للتعديل",
    "Assign an approved mission": "إسناد مهمة تشغيل معتمدة",
    "Create robot mission": "إنشاء مهمة للروبوت",
    "Robot": "الروبوت",
    "Close remaining plan as partial": "إغلاق بقية الخطة باعتبارها منفّذة جزئياً",
    "Close this plan using recorded actuals? Unassigned or unfinished items will remain incomplete.": "هل تريد إغلاق الخطة وفق الكميات المسجّلة فعلياً؟ ستظل البنود غير المسندة أو غير المنتهية غير مكتملة.",
    "Decision recorded by {0} · {1}.": "سجّل القرار {0} · {1}.",
    "Reason": "السبب",
    "A stored scan will appear here after scheduling.": "ستظهر عملية المسح المحفوظة هنا بعد جدولتها.",
    "Persisted scan · simulated": "مسح محفوظ · بالمحاكاة",
    "Nitrogen": "النيتروجين",
    "Phosphorus": "الفوسفور",
    "Potassium": "البوتاسيوم",
    "On target": "ضمن المستهدف",
    "Slightly low": "نقص طفيف",
    "Low": "نقص",
    "Very low": "نقص شديد",
    "Gray: not recorded": "الرمادي: لا توجد قراءة",
    "not recorded": "غير مسجّل",
    " percent": " بالمائة",
    "%": "٪",
    "{0}%": "{0}٪",
    "{0} · {1} recorded zones": "{0} · {1} مناطق لها قراءات",
    "No active planting": "لا توجد زراعة نشطة",
    "{0} · recorded {1}% of normalized target": "{0} · القراءة المسجّلة {1}٪ من المستهدف النسبي",
    "{0} kg/fd target": "المستهدف {0} كجم/فدان",
    "Hold": "التسميد غير مسموح حالياً",
    "All recorded zones are on target": "جميع المناطق ذات القراءات ضمن المستهدف",
    "For the selected nutrient": "للعنصر الغذائي المختار",
    "Create an empty draft from this scan": "إنشاء مسودة فارغة من هذا المسح",
    "This draft uses a different scan.": "تعتمد هذه المسودة على عملية مسح أخرى.",
    "Show the draft source scan": "عرض المسح الذي تستند إليه المسودة",
    "Select a low zone, then confirm its product and rate. SQL validates the current crop stage.": "اختر منطقة بها نقص، ثم أكّد نوع السماد ومعدله. يتحقق النظام من مرحلة نمو المحصول الحالية.",
    "Add low and very low zones with allowed targets": "إضافة المناطق ذات النقص والنقص الشديد ضمن المستهدفات المسموح بها",
    "{0} · limit {1} kg/fd": "{0} · الحد الأقصى {1} كجم/فدان",
    "Add zone to draft": "إضافة المنطقة إلى المسودة",
    "Fertilizer": "السماد",
    "Proposed kg product/feddan": "معدل السماد المقترح بالكجم/فدان",
    "Select your own draft plan to add items. Submitted/approved plans are locked.": "اختر مسودتك لإضافة البنود. لا يمكن تعديل الخطط المرسلة أو المعتمدة.",
    "Recorded before / after": "القراءات المسجّلة قبل التنفيذ وبعده",
    "Before": "قبل",
    "After": "بعد",
    "Remaining deficiencies": "أوجه النقص المتبقية",
    "{0}% · {1}": "{0}٪ · {1}",
    "{0} kg/fd suggested": "المقترح {0} كجم/فدان",
    "No touch-up recommendations": "لا توجد توصيات تسميد تكميلي",
    "For the related recorded mission": "لمهمة التشغيل المسجّلة المرتبطة",
    "Create empty touch-up draft": "إنشاء مسودة فارغة للتسميد التكميلي",
    "Stored coverage": "التغطية المحفوظة",
    "Simulated nutrient readings": "قراءات العناصر الغذائية بالمحاكاة",
    "{0} zones · {1}%": "{0} مناطق · {1}٪",
    "Rejected": "مرفوضة",
    "Launch simulated scan": "بدء المسح بالمحاكاة",
    "Record next scan step": "تسجيل خطوة المسح التالية",
    "Stop automatic steps": "إيقاف الخطوات التلقائية",
    "Request automatic scan steps": "تشغيل خطوات المسح تلقائياً",
    "Open stored nutrient map": "فتح خريطة العناصر المحفوظة",
    "Schedule a scan": "جدولة عملية مسح",
    "Request scan approval": "طلب اعتماد المسح",
    "Drone": "الطائرة المسيّرة",
    "Assigned Executor": "منفّذ المهام المكلّف",
    "Flight time (your local timezone)": "موعد الطيران (بتوقيت جهازك)",
    "Scan type": "نوع المسح",
    "Initial": "أولي",
    "Routine": "دوري",
    "Schedule a follow-up scan": "جدولة مسح متابعة",
    "Choose the finished mission. Its original scan becomes the parent. Owner approval and Executor preparation are still required.": "اختر مهمة التشغيل المنتهية لربط المتابعة بمسحها الأصلي. يظل اعتماد المالك وتجهيز منفّذ المهام مطلوبين.",
    "Request follow-up approval": "طلب اعتماد المتابعة",
    "Follow-up time (local)": "موعد المتابعة (بالتوقيت المحلي)",
    "Finished mission": "مهمة التشغيل المنتهية",
    "Mission #{0} · {1}": "مهمة التشغيل رقم {0} · {1}",
    "Compare before and after / touch-ups": "المقارنة قبل التنفيذ وبعده والتسميد التكميلي",
    "Create a mission from an approved plan.": "أنشئ مهمة تشغيل من خطة معتمدة.",
    "Mission #{0} · simulated": "مهمة التشغيل رقم {0} · بالمحاكاة",
    "{0} · {1} / {2} kg recorded": "{0} · المسجّل {1} من {2} كجم",
    "Battery": "البطارية",
    "Persisted simulation telemetry": "بيانات المحاكاة المحفوظة",
    "Confirmed loads minus recorded application": "الكميات المؤكّدة بالخزان بعد خصم التسميد المسجّل",
    "The current crop stage/product configuration changed. Pause or end with recorded actuals, then revise and obtain approvals before further application.": "تغيّرت مرحلة نمو المحصول أو إعدادات المنتج. أوقف التشغيل مؤقتاً أو أنهِ المهمة بالكميات المسجّلة، ثم عدّل الخطة واحصل على الاعتمادات قبل مواصلة التسميد.",
    "Operational alerts": "تنبيهات التشغيل",
    "No unresolved alerts": "لا توجد تنبيهات دون معالجة",
    "Assign selected plan items": "إسناد بنود الخطة المختارة",
    "Order {0} · {1} · {2} · {3} kg": "الترتيب {0} · {1} · {2} · {3} كجم",
    "Start simulated mission": "بدء مهمة التشغيل بالمحاكاة",
    "Record next application step": "تسجيل خطوة التسميد التالية",
    "Request automatic mission steps": "تشغيل خطوات المهمة تلقائياً",
    "Pause mission": "إيقاف المهمة مؤقتاً",
    "Simulate an interruption": "محاكاة عطل",
    "Fault": "نوع العطل",
    "Nozzle blockage": "انسداد فونية الرش",
    "Low battery": "انخفاض شحن البطارية",
    "Low tank": "انخفاض مستوى الخزان",
    "Off route": "انحراف عن المسار",
    "Equipment failure": "عطل بالمعدات",
    "Resume after corrections": "استئناف التشغيل بعد المعالجة",
    "End now using recorded actuals": "إنهاء المهمة الآن وفق الكميات المسجّلة",
    "End this mission now? Incomplete application is preserved as partial.": "هل تريد إنهاء المهمة الآن؟ سيُحفظ التسميد غير المكتمل باعتباره تنفيذاً جزئياً.",
    "Cancel / finish this mission": "إلغاء هذه المهمة أو إنهاؤها",
    "Cancel this mission? Any application already recorded will remain in its history.": "هل تريد إلغاء المهمة؟ ستظل جميع كميات التسميد المسجّلة محفوظة في سجلها.",
    "Preparation and execution order": "التجهيز وترتيب التنفيذ",
    "Order {0} · {1}": "الترتيب {0} · {1}",
    "{0} kg · tank {1}": "{0} كجم · الخزان {1}",
    "Assigned tasks": "المهام المكلّف بها",
    "After operation": "بعد التشغيل",
    "Preparation": "التجهيز",
    "scan #": "مسح رقم ",
    "mission #": "مهمة تشغيل رقم ",
    "Confirm task": "تأكيد إنجاز المهمة",
    "Confirm this assigned task has actually been completed?": "هل تؤكّد إنجاز هذه المهمة المكلّف بها فعلياً؟",
    "No assigned preparation tasks in this selection.": "لا توجد مهام تجهيز مكلّف بها ضمن هذا الاختيار.",
    "{0} pending · {1}": "{0} مهام معلّقة · {1}",
    "{0} · {1} pending task(s)": "{0} · {1} مهام معلّقة",
    "Drone scan #{0}": "مسح بالطائرة المسيّرة رقم {0}",
    "Drone ready": "الطائرة المسيّرة جاهزة",
    "Robot mission #{0}": "مهمة الروبوت رقم {0}",
    "Assigned to you": "مكلّف بها أنت",
    "Approved execution order": "ترتيب التنفيذ المعتمد",
    "{0} · tank {1}": "{0} · الخزان {1}",
    "{0} kg · {1} kg/fd": "{0} كجم · {1} كجم/فدان",
    "No items assigned": "لم تُسند بنود",
    "Robot ready": "الروبوت جاهز",
    "Recorded task history (latest 300)": "سجل المهام المسجّلة (آخر ٣٠٠ مهمة)",
    "No completed tasks": "لا توجد مهام مكتملة",
    "No assigned mission is available.": "لا توجد مهمة تشغيل مسندة متاحة.",
    "Assigned mission · simulated": "مهمة مسندة · بالمحاكاة",
    "{0} · loaded stock remaining": "{0} · مخزون السماد المتبقي بالخزان",
    "Next ordered product": "السماد التالي حسب الترتيب",
    "Tank {0}": "الخزان {0}",
    "Next contiguous zones": "المناطق المتتابعة التالية",
    "Next contiguous run remaining": "الكمية المتبقية للمجموعة المتتابعة التالية",
    "Cannot preload across a product switch": "لا تُعبّئ سماداً لمرحلة لاحقة قبل تغيير نوع المنتج",
    "Maximum additional load": "أقصى كمية تعبئة إضافية",
    "Equipment capacity and remaining approved work": "سعة المعدة والعمل المعتمد المتبقي",
    "Confirm loading": "تأكيد التعبئة",
    "Quantity actually loaded (kg)": "الكمية المعبّأة فعلياً (كجم)",
    "I checked the product label, wore protection and closed the tank safely.": "راجعت بطاقة بيانات المنتج، وارتديت معدات الوقاية، وأغلقت الخزان بأمان.",
    "No remaining assigned item needs loading.": "لا توجد بنود مسندة متبقية تحتاج إلى تعبئة.",
    "Confirmed loading history": "سجل التعبئة المؤكّدة",
    "Batch {0} · tank {1}": "الدفعة {0} · الخزان {1}",
    "No loads yet": "لم تُسجّل تعبئة بعد",
    "Record correction; Operator resumes": "تسجيل المعالجة؛ يستأنف المشغّل التشغيل",
    "I completed the required correction. Low tank requires a matching refill first.": "أنجزت المعالجة المطلوبة. عند انخفاض مستوى الخزان، يجب إعادة التعبئة بالسماد المطابق أولاً.",
    "Recorded resolution": "المعالجة المسجّلة",
    "No operational alerts on this assigned mission.": "لا توجد تنبيهات تشغيل لهذه المهمة المسندة.",
    "For a physical emergency, follow your farm safety procedure. Nabta support contact/ticket dispatch is not configured in this project.": "في الطوارئ الفعلية، اتّبع إجراءات السلامة بالمزرعة. لم تُفعّل بيانات اتصال الدعم أو خدمة البلاغات في هذا المشروع.",
    "Select a plan to load its persisted report.": "اختر خطة لعرض تقريرها المحفوظ.",
    "Planned versus applied · simulated": "المخطّط والمنفّذ · بالمحاكاة",
    "{0} / {1} kg · {2}": "{0} من {1} كجم · {2}",
    "Planned {0} kg · applied {1} kg": "المخطّط {0} كجم · المنفّذ {1} كجم",
    "No plan items": "لا توجد بنود بالخطة",
    "Distinct planned zones": "عدد المناطق المخطّطة دون تكرار",
    "Counted across products": "دون تكرار المنطقة بين المنتجات",
    "Historical price snapshots": "الأسعار المثبّتة وقت إعداد الخطة",
    "Actual product cost": "تكلفة السماد المنفّذ فعلياً",
    "Recorded mass at snapshot prices": "الكمية المسجّلة بالأسعار المثبّتة",
    "Estimated avoided cost of the plan": "التكلفة التقديرية التي تتجنبها الخطة",
    "Realized savings": "الوفر المحقّق",
    "No equivalent-coverage control baseline": "لا يوجد خط أساس مقارن لتغطية مماثلة",
    "Not established": "لم يُثبت بعد",
    "Copy recorded report as CSV": "نسخ التقرير المسجّل بصيغة CSV",
    "Schedule follow-up verification": "جدولة مسح متابعة للتحقق",
    "Follow-up verification": "التحقق بمسح المتابعة",
    "Scan #{0} compared with parent #{1}, for mission #{2}.": "مقارنة المسح رقم {0} بالمسح الأصلي رقم {1} لمهمة التشغيل رقم {2}.",
    "Recorded {0}% · {1}": "القراءة المسجّلة {0}٪ · {1}",
    "Touch-up proposed": "تسميد تكميلي مقترح",
    "No remaining touch-up recommendations": "لا توجد توصيات تسميد تكميلي متبقية",
    "For this recorded mission": "لمهمة التشغيل المسجّلة هذه",
    "Select a completed follow-up belonging to this plan to compare its recorded results.": "اختر مسح متابعة مكتملاً مرتبطاً بهذه الخطة لمقارنة نتائجه المسجّلة.",
    "Lease model": "نظام التأجير",
    "Lease-to-own": "إيجار منتهٍ بالتمليك",
    "Operating lease": "إيجار تشغيلي",
    "Assumed annual fertilizer spend / feddan": "الإنفاق السنوي المفترض على السماد لكل فدان",
    "Assumed fertilizer saving (%)": "الوفر المفترض في السماد (٪)",
    "Assumed workers saved": "عدد العمال المفترض توفير تكلفتهم",
    "Update financial projection": "تحديث التوقع المالي",
    "Financial projection · assumptions": "توقع مالي · مبني على افتراضات",
    "Estimated annual net, not recorded operational savings": "صافي سنوي تقديري، وليس وفراً تشغيلياً مسجّلاً",
    "Assigned / owned fleet": "المعدات المملوكة أو المسندة",
    "{0} drones · {1} robots": "{0} طائرات مسيّرة · {1} روبوتات",
    "Assumed fertilizer saving": "الوفر المفترض في السماد",
    "Annual": "سنوياً",
    "Assumed labor saving": "الوفر المفترض في العمالة",
    "Estimated monthly fee": "الرسوم الشهرية التقديرية",
    "Selected model": "النظام المختار",
    "Estimated net after ownership": "صافي العائد التقديري بعد التملّك",
    "Assumed software/support fee": "رسوم البرنامج والدعم المفترضة",
    "Operating lease buyout estimate": "القيمة التقديرية لشراء المعدة المؤجّرة",
    "No payment is processed": "لا تُنفّذ أي مدفوعات",
    "Update the projection to load server-calculated estimates.": "حدّث التوقع لعرض التقديرات التي يحسبها النظام.",
    "Equipment contracts": "عقود المعدات",
    "Contract #{0} · {1}": "العقد رقم {0} · {1}",
    "Contract term": "مدة العقد",
    "Monthly service fee": "رسوم الخدمة الشهرية",
    "Recorded contract amount": "قيمة العقد المسجّلة",
    "Machine #{0}": "المعدة رقم {0}",
    "/month": "/شهر",
    "No equipment contracts.": "لا توجد عقود معدات.",
    "Payment records": "سجل المدفوعات",
    "Payment #{0}": "الدفعة رقم {0}",
    "Due {0} · {1}": "الاستحقاق {0} · {1}",
    "No payments": "لا توجد مدفوعات",
    "Pilot credits, refunds and ownership transfer are not automatically booked. These records are read-only.": "لا تُسجّل أرصدة التجربة أو المبالغ المستردّة أو نقل الملكية تلقائياً. هذه السجلات للعرض فقط.",
    "{0} to {1}": "من {0} إلى {1}",
    "{0} to {1} · {2}": "من {0} إلى {1} · {2}",
    "{0} feddans": "{0} فدان",
    "{0} fd": "{0} فدان",
    "{0} kg": "{0} كجم",
    "{0} kg/fd": "{0} كجم/فدان",
    " · check schedule": " · راجع جدول المعدة",
    "Previous request needs confirmation": "يحتاج الطلب السابق إلى تأكيد النتيجة",
    "{0}. Retry sends the original request; do not submit it again.": "{0}. تعيد المحاولة إرسال الطلب الأصلي؛ لا تنشئ طلباً جديداً له.",
    "Retry previous request": "إعادة محاولة الطلب السابق",
    "Connection unavailable. Showing the last successful snapshot; changes are disabled until Refresh succeeds.": "الاتصال غير متاح. تُعرض آخر بيانات جرى تحميلها، وتظل التغييرات معطّلة حتى ينجح التحديث.",
    "{0} pages": "صفحات {0}",
    "Charge drone batteries": "اشحن بطاريات الطائرة المسيّرة",
    "Inspect propellers": "افحص المراوح",
    "Prepare launch position": "جهّز موقع الإقلاع",
    "Charge robot batteries": "اشحن بطاريات الروبوت",
    "Inspect nozzles and safe handling equipment": "افحص فونيات الرش ومعدات التداول الآمن",
    "Move robot to assigned block": "انقل الروبوت إلى القطاع المكلّف به",
    "Confirm safe tank loading": "أكّد تعبئة الخزان بأمان",
    "Move robot to Block B": "انقل الروبوت إلى القطاع B",
    "Simulated pause: load the next ordered product": "توقف بالمحاكاة: عبّئ السماد التالي حسب الترتيب",
    "Simulated pause: replace/charge battery": "توقف بالمحاكاة: استبدل البطارية أو اشحنها",
    "Operator-triggered simulated equipment interruption": "عطل بالمعدات أدخله المشغّل ضمن المحاكاة",
    "Demonstration blanket counterfactual minus planned cost; incomplete/unapplied work is not achieved savings": "تقدير تجريبي لفرق تكلفة التسميد الشامل عن تكلفة الخطة؛ العمل غير المكتمل أو غير المنفّذ ليس وفراً محقّقاً",
    "actual farm-owned or currently assigned equipment, not an unverified sizing heuristic": "المعدات المملوكة للمزرعة أو المسندة إليها حالياً، وليس تقديراً افتراضياً غير متحقق منه لحجم الأسطول",
    "No assigned fleet: arrange a real contract before interpreting payback": "لا توجد معدات مسندة؛ أبرم عقداً فعلياً قبل تفسير العائد المالي",
    "Assumed prices/savings; not realized operational savings or payment processing": "أسعار ووفر مفترضان؛ لا يمثّلان وفراً تشغيلياً محقّقاً أو معالجة مدفوعات",
    "The operation could not be completed.": "تعذّر إتمام العملية.",
    "The request could not be completed. Refresh and try again.": "تعذّر إتمام الطلب. حدّث البيانات ثم أعد المحاولة.",
    "Connection interrupted. The result may already be saved. Retry the same request below.": "انقطع الاتصال. ربما حُفظت نتيجة العملية بالفعل. أعد محاولة الطلب نفسه أدناه.",
    "Your session expired. Sign in again to continue.": "انتهت جلسة دخولك. سجّل الدخول مجدداً للمتابعة.",
    "Your active account, role or assignment does not allow this action.": "لا يسمح حسابك النشط أو دورك أو التكليف المسند إليك بهذا الإجراء.",
    "This record is no longer available to your account. Refresh first.": "لم يعد هذا السجل متاحاً لحسابك. حدّث البيانات أولاً.",
    "Check the fields, dates and numeric limits before submitting.": "راجع الحقول والتواريخ والحدود الرقمية قبل الإرسال.",
    "Check approvals, crop stage, preparation and product/loading limits. Refresh before continuing.": "راجع الاعتمادات ومرحلة نمو المحصول والتجهيز وحدود السماد والتعبئة. حدّث البيانات قبل المتابعة.",
    "These details conflict with an existing record or equipment assignment. Refresh first.": "تتعارض هذه البيانات مع سجل موجود أو تكليف معدة. حدّث البيانات أولاً.",
    "A related record is missing or belongs to a different farm. Refresh first.": "يوجد سجل مرتبط غير متاح أو تابع لمزرعة أخرى. حدّث البيانات أولاً.",
    "An active Nabta profile is required.": "يلزم ملف مستخدم نشط في نبتة.",
    "The pending request could not be read. Keep this tab open and contact the administrator.": "تعذّرت قراءة الطلب المعلّق. اترك علامة التبويب مفتوحة وتواصل مع المسؤول.",
    "Sign in to the original account and farm to retry this request.": "سجّل الدخول بالحساب والمزرعة الأصليين لإعادة محاولة هذا الطلب.",
    "Sign in to the original account before retrying.": "سجّل الدخول بالحساب الأصلي قبل إعادة المحاولة.",
    "Wait for the previous request to finish.": "انتظر حتى ينتهي الطلب السابق.",
    "The session changed. Sign in again.": "تغيّرت جلسة الدخول. سجّل الدخول مجدداً.",
    "Your Nabta profile is inactive or has not been provisioned.": "ملفك في نبتة غير نشط أو لم يُجهّز بعد.",
    "This page is not available to your role.": "هذه الصفحة غير متاحة لدورك.",
    "Financial projections are Owner-only.": "التوقعات المالية متاحة لمالك المزرعة فقط.",
    "This task view is for assigned Executors.": "عرض هذه المهام متاح لمنفّذي المهام المكلّفين بها فقط.",
    "This action is not available to your role.": "هذا الإجراء غير متاح لدورك.",
    "Another operation is being saved. Wait for it to finish.": "تُحفظ عملية أخرى حالياً. انتظر حتى تنتهي.",
    "Resolve the previous request with Retry before starting another operation.": "أكّد نتيجة الطلب السابق بإعادة المحاولة قبل بدء عملية أخرى.",
    "Allow session storage before sending changes. Nothing was submitted.": "اسمح بتخزين جلسة المتصفح قبل إرسال التغييرات. لم يُرسل أي شيء.",
    "There is no pending request to retry.": "لا يوجد طلب معلّق لإعادة المحاولة.",
    "The email/password is incorrect, or this account cannot sign in. Check your details.": "البريد الإلكتروني أو كلمة المرور غير صحيحة، أو لا يُسمح لهذا الحساب بالدخول. راجع بياناتك.",
    "Sign-in could not be verified. Check your connection and try again.": "تعذّر التحقق من تسجيل الدخول. راجع اتصالك ثم أعد المحاولة.",
    "The session could not be verified. Sign in again.": "تعذّر التحقق من الجلسة. سجّل الدخول مجدداً.",
    "Signed out locally. Server sign-out could not be confirmed; check the connection.": "تم تسجيل الخروج محلياً. تعذّر تأكيد تسجيل الخروج لدى الخادم؛ راجع الاتصال.",
    "The authentication client could not load. Reload the page.": "تعذّر تحميل مكوّن تسجيل الدخول. أعد تحميل الصفحة.",
    "Allow session storage for this site to sign in securely.": "اسمح لهذا الموقع بتخزين الجلسة لتسجيل الدخول بأمان.",
    "The authenticated identity changed. Sign in again.": "تغيّرت هوية الحساب المسجّل. سجّل الدخول مجدداً.",
    "Connection unavailable. Use Refresh to try again.": "الاتصال غير متاح. اضغط تحديث لإعادة المحاولة.",
    "Your session could not be verified. Sign in again.": "تعذّر التحقق من جلسة دخولك. سجّل الدخول مجدداً.",
    "Saved. Your team can refresh to see the change.": "تم الحفظ. يمكن للفريق تحديث البيانات لعرض التغيير.",
    "Enter a valid numeric value.": "أدخل قيمة رقمية صحيحة.",
    "Choose a future flight time.": "اختر موعد طيران لاحقاً للوقت الحالي.",
    "Select at least one unassigned plan item.": "اختر بنداً واحداً على الأقل من بنود الخطة غير المسندة.",
    "The mission’s source plan is not loaded. Select a recent finished mission.": "لم تُحمّل الخطة الأصلية للمهمة. اختر مهمة منتهية حديثة.",
    "Refresh or retry the pending request before submitting changes.": "حدّث البيانات أو أعد محاولة الطلب المعلّق قبل إرسال تغييرات.",
    "Projection updated from the backend.": "تم تحديث التوقع المالي من النظام.",
    "Load a report before copying.": "حمّل تقريراً قبل نسخه.",
    "Clipboard access requires localhost/HTTPS and browser permission.": "يتطلب استخدام الحافظة فتح التطبيق عبر localhost أو HTTPS والسماح بذلك في المتصفح.",
    "Clipboard unavailable. Allow clipboard access and try again.": "الحافظة غير متاحة. اسمح باستخدامها ثم أعد المحاولة.",
    "Recorded report copied.": "تم نسخ التقرير المسجّل.",
    "Previous request confirmed from the backend.": "تم تأكيد نتيجة الطلب السابق من النظام.",
    "This zone does not have an allowed current target.": "لا توجد لهذه المنطقة جرعة مستهدفة مسموح بها حالياً.",
    "Choose your own draft first.": "اختر مسودتك أولاً.",
    "No additional low zones have an allowed target.": "لا توجد مناطق إضافية بها نقص ولها جرعات مستهدفة مسموح بها.",
    "Add {0} suggested {1} items? Each is validated and saved separately.": "هل تريد إضافة {0} بنود مقترحة من {1}؟ سيُتحقق من كل بند ويُحفظ بشكل منفصل.",
    "Suggested items saved. Review their recorded quantities.": "حُفظت البنود المقترحة. راجع كمياتها المسجّلة.",
    "Remove every item from this unsubmitted draft? Each removal is saved separately.": "هل تريد حذف جميع بنود هذه المسودة غير المرسلة؟ سيُحفظ حذف كل بند بشكل منفصل.",
    "Draft items removed.": "حُذفت بنود المسودة.",
    "Automatic steps stopped while another operation was active.": "توقفت الخطوات التلقائية بسبب وجود عملية أخرى نشطة.",
    "You are offline. Reconnect and Refresh before sending changes.": "أنت غير متصل بالإنترنت. أعد الاتصال وحدّث البيانات قبل إرسال تغييرات.",
    "Please fill in this field.": "يرجى تعبئة هذا الحقل.",
    "Enter a valid email address.": "أدخل عنوان بريد إلكتروني صحيحاً.",
    "Enter a valid value.": "أدخل قيمة صحيحة.",
    "Enter a value of at least {0}.": "أدخل قيمة لا تقل عن {0}.",
    "Enter a value no greater than {0}.": "أدخل قيمة لا تتجاوز {0}.",
    "Use the allowed increment of {0}.": "استخدم زيادة بالقيمة المسموح بها: {0}.",
    "Enter at least {0} characters.": "أدخل {0} أحرف على الأقل.",
    "Enter no more than {0} characters.": "أدخل {0} أحرف بحد أقصى.",
    "Item": "البند",
    "Planned kg": "الكمية المخطّطة بالكجم",
    "Applied kg": "الكمية المنفّذة بالكجم",
    "Completion %": "نسبة الإنجاز ٪",
    "Source": "المصدر",
    "you@nabta.example": "you@nabta.example"
};
  const codes = {
    "owner": [
        "owner",
        "مالك المزرعة"
    ],
    "manager": [
        "manager",
        "مدير المزرعة"
    ],
    "operator": [
        "operator",
        "مشغّل المعدات"
    ],
    "executor": [
        "executor",
        "منفّذ المهام"
    ],
    "pending": [
        "pending",
        "معلّق"
    ],
    "not_started": [
        "not started",
        "لم يبدأ"
    ],
    "in_progress": [
        "in progress",
        "قيد التنفيذ"
    ],
    "active": [
        "active",
        "نشطة"
    ],
    "completed": [
        "completed",
        "مكتملة"
    ],
    "partially_completed": [
        "partially completed",
        "منفّذة جزئياً"
    ],
    "cancelled": [
        "cancelled",
        "ملغاة"
    ],
    "expired": [
        "expired",
        "منتهية"
    ],
    "pending_approval": [
        "pending approval",
        "بانتظار الاعتماد"
    ],
    "scheduled": [
        "scheduled",
        "مجدولة"
    ],
    "preparing": [
        "preparing",
        "جارٍ التجهيز"
    ],
    "ready": [
        "ready",
        "جاهزة"
    ],
    "draft": [
        "draft",
        "مسودة"
    ],
    "pending_manager_approval": [
        "pending manager approval",
        "بانتظار اعتماد المدير"
    ],
    "revision_required": [
        "revision required",
        "مطلوب تعديل"
    ],
    "pending_owner_approval": [
        "pending owner approval",
        "بانتظار اعتماد المالك"
    ],
    "approved": [
        "approved",
        "معتمدة"
    ],
    "rejected": [
        "rejected",
        "مرفوضة"
    ],
    "pending_preparation": [
        "pending preparation",
        "بانتظار التجهيز"
    ],
    "paused": [
        "paused",
        "متوقفة مؤقتاً"
    ],
    "open": [
        "open",
        "مفتوح"
    ],
    "acknowledged": [
        "acknowledged",
        "تم الاطّلاع"
    ],
    "resolved": [
        "resolved",
        "تمت المعالجة"
    ],
    "skipped": [
        "skipped",
        "تم التجاوز"
    ],
    "available": [
        "available",
        "متاحة"
    ],
    "assigned": [
        "assigned",
        "مسندة"
    ],
    "in_use": [
        "in use",
        "قيد الاستخدام"
    ],
    "under_maintenance": [
        "under maintenance",
        "تحت الصيانة"
    ],
    "retired": [
        "retired",
        "خارج الخدمة"
    ],
    "reserved": [
        "reserved",
        "محجوزة"
    ],
    "paid": [
        "paid",
        "مدفوعة"
    ],
    "overdue": [
        "overdue",
        "متأخرة السداد"
    ],
    "harvested": [
        "harvested",
        "تم الحصاد"
    ],
    "initial": [
        "initial",
        "أولي"
    ],
    "routine": [
        "routine",
        "دوري"
    ],
    "follow_up": [
        "follow up",
        "متابعة"
    ],
    "touch_up": [
        "touch up",
        "تسميد تكميلي"
    ],
    "simulated": [
        "simulated",
        "بالمحاكاة"
    ],
    "real_hardware": [
        "real hardware",
        "معدات فعلية"
    ],
    "low_tank": [
        "low tank",
        "انخفاض مستوى الخزان"
    ],
    "low_battery": [
        "low battery",
        "انخفاض شحن البطارية"
    ],
    "off_route": [
        "off route",
        "انحراف عن المسار"
    ],
    "nozzle_blockage": [
        "nozzle blockage",
        "انسداد فونية الرش"
    ],
    "equipment_failure": [
        "equipment failure",
        "عطل بالمعدات"
    ],
    "low": [
        "low",
        "منخفضة"
    ],
    "medium": [
        "medium",
        "متوسطة"
    ],
    "high": [
        "high",
        "مرتفعة"
    ],
    "critical": [
        "critical",
        "حرجة"
    ],
    "large": [
        "large",
        "كبيرة"
    ],
    "sandy": [
        "sandy",
        "رملية"
    ],
    "clay": [
        "clay",
        "طينية"
    ],
    "loam": [
        "loam",
        "طميية"
    ],
    "drip": [
        "drip",
        "ري بالتنقيط"
    ],
    "pivot": [
        "pivot",
        "ري محوري"
    ],
    "flood": [
        "flood",
        "ري بالغمر"
    ],
    "drone": [
        "drone",
        "طائرة مسيّرة"
    ],
    "robot": [
        "robot",
        "روبوت"
    ],
    "scan": [
        "scan",
        "مسح"
    ],
    "mission": [
        "mission",
        "مهمة تشغيل"
    ],
    "operating_lease": [
        "operating lease",
        "إيجار تشغيلي"
    ],
    "lease_to_own": [
        "lease to own",
        "إيجار منتهٍ بالتمليك"
    ],
    "pilot": [
        "pilot",
        "تجربة تشغيل"
    ],
    "support_plan": [
        "support plan",
        "خطة دعم"
    ],
    "seedling": [
        "seedling",
        "البادرات والشتلات"
    ],
    "vegetative": [
        "vegetative",
        "النمو الخضري"
    ],
    "flowering": [
        "flowering",
        "التزهير"
    ],
    "fruiting": [
        "fruiting",
        "الإثمار"
    ],
    "tuber_growth": [
        "tuber growth",
        "نمو الدرنات"
    ],
    "dormant": [
        "dormant",
        "السكون"
    ],
    "bulbing": [
        "bulbing",
        "تكوين الأبصال"
    ],
    "harvest": [
        "harvest",
        "الحصاد"
    ],
    "preparation": [
        "preparation",
        "التجهيز"
    ],
    "post_operation": [
        "post operation",
        "بعد التشغيل"
    ],
    "on_target": [
        "on target",
        "ضمن المستهدف"
    ],
    "slightly_low": [
        "slightly low",
        "نقص طفيف"
    ],
    "very_low": [
        "very low",
        "نقص شديد"
    ],
    "register_farm": [
        "register farm",
        "تسجيل المزرعة"
    ],
    "create_block": [
        "create block",
        "إنشاء قطاع"
    ],
    "create_zone": [
        "create zone",
        "إنشاء منطقة"
    ],
    "set_planting": [
        "set planting",
        "حفظ الزراعة"
    ],
    "end_planting": [
        "end planting",
        "إنهاء هذه الزراعة"
    ],
    "schedule_scan": [
        "schedule scan",
        "جدولة عملية مسح"
    ],
    "approve_scan": [
        "approve scan",
        "اعتماد المسح"
    ],
    "reject_scan": [
        "reject scan",
        "رفض المسح"
    ],
    "complete_task": [
        "complete task",
        "تأكيد إنجاز المهمة"
    ],
    "ready_scan": [
        "ready scan",
        "الطائرة المسيّرة جاهزة"
    ],
    "launch_scan": [
        "launch scan",
        "بدء المسح بالمحاكاة"
    ],
    "step_scan": [
        "step scan",
        "تسجيل خطوة المسح التالية"
    ],
    "create_plan": [
        "create plan",
        "إنشاء مسودة فارغة من هذا المسح"
    ],
    "revise_plan": [
        "revise plan",
        "إنشاء مسودة معدّلة"
    ],
    "add_plan_item": [
        "add plan item",
        "إضافة المنطقة إلى المسودة"
    ],
    "update_plan_item": [
        "update plan item",
        "حفظ البند"
    ],
    "remove_plan_item": [
        "remove plan item",
        "حذف هذا البند من المسودة"
    ],
    "submit_plan": [
        "submit plan",
        "إرسال إلى المدير للمراجعة"
    ],
    "review_plan": [
        "review plan",
        "مراجعة الخطة"
    ],
    "approve_budget": [
        "approve budget",
        "اعتماد الميزانية"
    ],
    "reject_budget": [
        "reject budget",
        "إعادة الميزانية للتعديل"
    ],
    "create_mission": [
        "create mission",
        "إنشاء مهمة للروبوت"
    ],
    "assign_items": [
        "assign items",
        "إسناد بنود الخطة المختارة"
    ],
    "load_tank": [
        "load tank",
        "تأكيد التعبئة"
    ],
    "ready_mission": [
        "ready mission",
        "الروبوت جاهز"
    ],
    "start_mission": [
        "start mission",
        "بدء مهمة التشغيل بالمحاكاة"
    ],
    "step_mission": [
        "step mission",
        "تسجيل خطوة التسميد التالية"
    ],
    "pause_mission": [
        "pause mission",
        "إيقاف المهمة مؤقتاً"
    ],
    "resume_mission": [
        "resume mission",
        "استئناف التشغيل بعد المعالجة"
    ],
    "raise_alert": [
        "raise alert",
        "محاكاة عطل"
    ],
    "resolve_alert": [
        "resolve alert",
        "تسجيل المعالجة؛ يستأنف المشغّل التشغيل"
    ],
    "finish_mission": [
        "finish mission",
        "إنهاء المهمة الآن وفق الكميات المسجّلة"
    ],
    "cancel_mission": [
        "cancel mission",
        "إلغاء هذه المهمة أو إنهاؤها"
    ],
    "finish_plan": [
        "finish plan",
        "إغلاق بقية الخطة باعتبارها منفّذة جزئياً"
    ]
};
  const missing = new Set();
  const storageKey = 'nabta.language.v1';
  let language = 'en';
  try { if (sessionStorage.getItem(storageKey) === 'ar') language = 'ar'; } catch { /* English remains usable without storage. */ }
  const locale = () => language === 'ar' ? 'ar-EG' : 'en-EG';
  const number = value => new Intl.NumberFormat(locale(), {maximumFractionDigits:6}).format(Number(value || 0));
  function t(key, ...values) {
    key = String(key ?? '');
    if (/[A-Za-z]/.test(key) && !Object.hasOwn(dictionary, key)) missing.add(key);
    const translated = language === 'ar' && Object.hasOwn(dictionary,key) ? dictionary[key] : key;
    return translated.replace(/\{(\d+)\}/g, (whole,index) => index < values.length ? String(values[index] ?? '') : whole);
  }
  function text(strings, ...values) {
    return t(strings.reduce((key,part,i) => key + (i ? `{${i-1}}` : '') + part, ''), ...values.map(v => typeof v === 'number' ? number(v) : v));
  }
  const token = /__NABTA_SLOT_(\d+)__/g;
  function phrase(source) {
    const slots = [], start = source.match(/^\s*/)[0], end = source.match(/\s*$/)[0];
    const key = source.trim().replace(/\s+/g,' ').replace(token, value => {slots.push(value); return `{${slots.length-1}}`;});
    return key && /[A-Za-z]/.test(key) ? start + t(key, ...slots) + end : source;
  }
  function markup(source) {
    return source.replace(/<!--[\s\S]*?-->|<[^>]*(?:>|$)|[^<]+/g, part => {
      if (!part.startsWith('<')) return phrase(part);
      return part.replace(/\b(aria-label|title|placeholder)="([^"]*)"/g, (whole,name,value) => `${name}="${phrase(value).replaceAll('"','&quot;')}"`);
    });
  }
  function html(strings, ...values) {
    const skeleton = strings.reduce((result,part,i) => result + (i ? `__NABTA_SLOT_${i-1}__` : '') + part, '');
    const textSlots = new Set();
    for (const part of skeleton.match(/<[^>]*>|[^<]+/g) || []) if (!part.startsWith('<')) {
      for (const match of part.matchAll(token)) textSlots.add(match[1]);
    }
    return markup(skeleton).replace(token, (whole,index) => typeof values[index] === 'number' && textSlots.has(index) ? number(values[index]) : String(values[index] ?? ''));
  }
  function code(value) {
    const raw = String(value ?? '');
    return Object.hasOwn(codes,raw) ? (language === 'ar' ? codes[raw][1] : codes[raw][0]) : raw;
  }
  function date(value, withTime = false) {
    if (!value) return '—';
    const dateOnly = /^\d{4}-\d{2}-\d{2}$/.test(value);
    const parsed = new Date(dateOnly ? value+'T12:00:00Z' : value);
    if (!Number.isFinite(parsed.getTime())) return String(value);
    return new Intl.DateTimeFormat(locale(), {timeZone:'Africa/Cairo',year:'numeric',month:'short',day:'numeric',
      ...(withTime && !dateOnly ? {hour:'2-digit',minute:'2-digit'} : {})}).format(parsed);
  }
  function money(value) {
    if (value == null) return t('Not established');
    return language === 'ar' ? new Intl.NumberFormat('ar-EG',{style:'currency',currency:'EGP',maximumFractionDigits:2}).format(Number(value))
      : `EGP ${number(value)}`;
  }
  const taskLabels = {
    charge_drone:['Charge drone batteries'], charge_robot:['Charge robot batteries'], charge_batteries:['Charge drone batteries','Charge robot batteries'],
    inspect_propellers:['Inspect propellers'], position_drone:['Prepare launch position'], place_drone:['Prepare launch position'],
    inspect_robot:['Inspect nozzles and safe handling equipment'],position_robot:['Move robot to assigned block','Move robot to Block B'],load_tank:['Confirm safe tank loading']
  };
  function task(record) {
    return taskLabels[record.task_type]?.includes(record.task_description) ? t(record.task_description) : record.task_description;
  }
  const alertLabels = {
    low_tank:['Simulated pause: load the next ordered product'],low_battery:['Simulated pause: replace/charge battery']
  };
  function alert(record) {
    return alertLabels[record.alert_type]?.includes(record.description) || record.description === 'Operator-triggered simulated equipment interruption'
      ? t(record.description) : record.description;
  }
  const systemLabels = new Set([
    'Demonstration blanket counterfactual minus planned cost; incomplete/unapplied work is not achieved savings',
    'actual farm-owned or currently assigned equipment, not an unverified sizing heuristic',
    'No assigned fleet: arrange a real contract before interpreting payback',
    'Assumed prices/savings; not realized operational savings or payment processing'
  ]);
  const system = value => systemLabels.has(value) ? t(value) : value;
  function validate(input) {
    if (!input?.setCustomValidity || input.disabled || !input.willValidate) return;
    input.setCustomValidity('');
    const v = input.validity;
    let key = '', values = [];
    if (v.valueMissing) key='Please fill in this field.';
    else if (v.typeMismatch) key=input.type==='email'?'Enter a valid email address.':'Enter a valid value.';
    else if (v.badInput) key='Enter a valid numeric value.';
    else if (v.rangeUnderflow) {key='Enter a value of at least {0}.';values=[input.type==='number'?number(input.min):date(input.min)];}
    else if (v.rangeOverflow) {key='Enter a value no greater than {0}.';values=[input.type==='number'?number(input.max):date(input.max)];}
    else if (v.stepMismatch) {key='Use the allowed increment of {0}.';values=[number(input.step||1)];}
    else if (v.tooShort) {key='Enter at least {0} characters.';values=[number(input.minLength)];}
    else if (v.tooLong) {key='Enter no more than {0} characters.';values=[number(input.maxLength)];}
    else if (!v.valid) key='Enter a valid value.';
    if (key) input.setCustomValidity(t(key,...values));
  }
  function setLanguage(value) {
    language = value === 'ar' ? 'ar' : 'en';
    try { sessionStorage.setItem(storageKey,language); } catch { /* Preference lasts for this page if storage is unavailable. */ }
    document.documentElement.lang = language;
    document.documentElement.dir = language === 'ar' ? 'rtl' : 'ltr';
  }
  const toggle = () => `<button type="button" class="mini language-toggle" data-a="language" data-v="${language==='en'?'ar':'en'}" lang="${language==='en'?'ar':'en'}" dir="${language==='en'?'rtl':'ltr'}" aria-label="${t('Language')}: ${language==='en'?'عربي':'EN'}">${language==='en'?'عربي':'EN'}</button>`;
  setLanguage(language);
  const clock = value => new Intl.DateTimeFormat(locale(),{timeZone:'Africa/Cairo',hour:'2-digit',minute:'2-digit'}).format(new Date(value));
  window.NabtaI18n = Object.freeze({t,text,html,markup,code,number,money,date,datetime:value=>date(value,true),clock,task,alert,system,validate,toggle,setLanguage,
    get language(){return language;},get direction(){return language==='ar'?'rtl':'ltr';},
    get missing(){return [...missing].sort();},get coverage(){return {phrases:Object.keys(dictionary).length,codes:Object.keys(codes).length};}});
})();
