# السيناريو الأول: وثيقة توثيق التصميم الحالية (UI/UX Design Documentation)
**التطبيق:** SALEEM | سليم — منصة الذكاء الطبي  
**الإصدار المفحوص:** `1.0.0+1` (Flutter SDK `^3.13.2` / `Flutter 3.47.2`)  
**نطاق التوثيق:** وصف موضوعي ومحايد للتصميم الفعلي المستخرج من الشيفرة المصدرية والأصول البصرية للمشروع، دون أحكام تقييمية أو اقتراح تعديلات.

---

## أولاً: الهوية البصرية (Visual Identity & Color System)

### 1. الأصول البصرية والشعار
- **الشعار (`assets/logo.png`):** درع طبي/تقني بتدرج لوني من الفيروزي السماوي في الأعلى واليسار إلى الأزرق الكحلي العميق في اليمين، يتوسطه رمز شخصي مرفوع الذراعين، ويتفكك جزؤه السفلي الأيمن إلى مربعات رقمية (Pixels) باللون الفيروزي للدلالة على التحليل الرقمي/الذكاء الاصطناعي، مع قوس هلالي علوي في الجهة اليمنى. يظهر أسفل الدرع اسم التطبيق بالخط العريض: **«سليم»** بالكحلي، ثم **`SALEEM`** بأحرف كبيرة بالفيروزي، وتحتها شعار فرعي **«تطمن»** بالكحلي.
- **الخلفية الموحدة (`assets/images/back.png` via `SaleemBackground`):** صورة عمودية بدقة عالية تُطبّق عبر `BoxFit.cover` وبمحاذاة `Alignment.topCenter`. مركزها أبيض صافٍ، وتحيط بها أمواج منحنية متداخلة بألوان الأزرق الداكن والسماوي والفيروزي في الزاوية العلوية اليسرى وأسفل الشاشة، مع مربعات رقمية شبه شفافة بأزرق فاتح في الزاوية العلوية اليمنى والزاوية السفلية اليسرى.

### 2. لوحة الألوان المعرّفة في `AppColors` (`lib/app/theme/app_colors.dart`)

| الدور اللوني | المعرّف البرمجي | HEX | RGB / RGBA | الاستخدام الفعلي في الواجهة |
|---|---|---|---|---|
| الأساسي (Primary) | `AppColors.primary` | `#1E5FA8` | `rgb(30, 95, 168)` | الأزرار الأساسية، الأيقونات النشطة، خلفيات `CircleAvatar`، `CircularProgressIndicator`/`LinearProgressIndicator` في بعض الشاشات، حدود التركيز `focusedBorder`، رسائل Toast الافتراضية |
| الأساسي الداكن | `AppColors.primaryDark` | `#1A3A5C` | `rgb(26, 58, 92)` | العناوين الرئيسية، نصوص الترحيب، أيقونات شريط التنقل النشطة، خلفية زر `PrimaryButton(pill: true)`، `CircleAvatar` لصورة الملف الشخصي في `AppShell`، `appBarTheme.foregroundColor` |
| الأساسي الفاتح | `AppColors.primaryLight` | `#EBF3FC` | `rgb(235, 243, 252)` | خلفية `SecondaryButton`، خلفية `ChoiceChip` المحددة، خلفية أيقونات السجلات، خلفية بطاقات الأدوية في خطة العلاج |
| الثانوي (Secondary) | `AppColors.secondary` | `#2196C9` | `rgb(33, 150, 201)` | الخط الفاصل تحت `DashboardHero` و`LoginPage` (عرض 44–48، ارتفاع 3)، روابط `TextButton` مثل «نسيت كلمة المرور؟» و«عرض الكل»، مؤشر `TabBar`، أيقونات التقارير والذكاء الاصطناعي |
| التمييز (Accent) | `AppColors.accent` | `#3CB8E0` | `rgb(60, 184, 224)` | معرّف في `AppColors` (لا توجد استخدامات مباشرة له في ملفات العرض الحالية خارج التعريف) |
| الخلفية العامة | `AppColors.background` | `#F4F7FB` | `rgb(244, 247, 251)` | `scaffoldBackgroundColor` في `AppTheme.light()`، ولون تعبئة الحقول `inputDecorationTheme.fillColor` |
| السطح (Surface) | `AppColors.surface` | `#FFFFFF` | `rgb(255, 255, 255)` | `ColorScheme.surface` وخلفيات البطاقات والنوافذ السفلية |
| النص الأساسي | `AppColors.textPrimary` | `#1A2535` | `rgb(26, 37, 53)` | `AppTextStyles.title` و`AppTextStyles.body` وعناوين `InfoCard` |
| النص الثانوي | `AppColors.textSecondary` | `#5A6A7E` | `rgb(90, 106, 126)` | النصوص الوصفية، التسميات في `ReportRow` و`ReportMini`، نصوص الأزرار الشبحية `GhostButton`، التسميات الفرعية |
| النص الخافت | `AppColors.textMuted` | `#4A6880` | `rgb(74, 104, 128)` | النص الفرعي تحت الترحيب (`subtitle`) ونص التلميح في نافذة التحقق من البريد |
| النص العكسي | `AppColors.textInverse` | `#FFFFFF` | `rgb(255, 255, 255)` | النصوص فوق الأزرار الداكنة والملونة |
| الحدود القياسية | `AppColors.border` | `#DCE6F1` | `rgb(220, 230, 241)` | حدود حقول الإدخال (`1.5px`)، `GhostButton` (`1.5px`)، مقبض السحب في `BottomSheet`، المسار الخلفي في `ConfidenceRing` |
| الحدود الخفيفة | `AppColors.borderLight` | `#EEF3F9` | `rgb(238, 243, 249)` | الخط الفاصل `Divider` أسفل عنوان `InfoCard` |
| حدود البطاقات الزجاجية | `AppColors.glassBorder` | `#99D2EBFA` | `rgba(210, 235, 250, 0.60)` | حدود `InfoCard` و`StatCard` و`QuickCard` و`PatientCard` وبطاقات القوائم |
| النجاح (Success) | `AppColors.success` | `#22A87E` | `rgb(34, 168, 126)` | شارات «معتمد» و«نشط» و«ثقة مرتفعة»، تنبيهات النجاح، رسائل Toast للنجاح |
| خلفية النجاح | `AppColors.successBg` | `#E8F7F2` | `rgb(232, 247, 242)` | خلفية شارات النجاح وتنبيه `AlertType.success` |
| التحذير (Warning) | `AppColors.warning` | `#E8A020` | `rgb(232, 160, 32)` | شارات «بانتظار الرفع» و«ثقة منخفضة» و«مسودة»، أيقونة `UnauthorizedPage`، حد `MriPainter` حول منطقة الاهتمام |
| خلفية التحذير | `AppColors.warningBg` | `#FDF3E0` | `rgb(253, 243, 224)` | خلفية شارات التحذير وتنبيه `AlertType.warning` |
| الخطر/الخطأ (Danger) | `AppColors.danger` | `#D94040` | `rgb(217, 64, 64)` | أزرار الحذف وتسجيل الخروج الخطرة، شارة «فشل» و«غير نشط»، حدود أخطاء الحقول، نقطة الإشعارات غير المقروءة |
| خلفية الخطر | `AppColors.dangerBg` | `#FDEAEA` | `rgb(253, 234, 234)` | خلفية شارات الفشل وعدم النشاط وتنبيه `AlertType.error` |
| المعلومات (Info) | `AppColors.info` | `#2196C9` | `rgb(33, 150, 201)` | شارات «تم الرفع» و«تم إرسال التقرير»، تنبيه `AlertType.info` |
| خلفية المعلومات | `AppColors.infoBg` | `#E8F4FB` | `rgb(232, 244, 251)` | خلفية شارات المعلومات وتنبيه `AlertType.info` |
| البنفسجي | `AppColors.purple` | `#7B4FC9` | `rgb(123, 79, 201)` | شارة «قيد المراجعة»، أيقونة مهام الذكاء الاصطناعي في `AiJobsPage`، بطاقة «عارض الرنين» في لوحة الأشعة |
| خلفية البنفسجي | `AppColors.purpleBg` | `#F0EAFB` | `rgb(240, 234, 251)` | خلفية شارة «قيد المراجعة» ودائرة أيقونة مهمة AI |
| شارة رمادية | `AppColors.grayBadge` | `#EEF0F4` | `rgb(238, 240, 244)` | شارة المريض «جديد» بدون فحوصات، خلفية الإشعار المقروء |
| النص التلميحي | `AppColors.placeholder` | `#A8B5C5` | `rgb(168, 181, 197)` | `hintStyle` داخل `SaleemTextField` |
| خلفية عارض MRI | `AppColors.mriBg` | `#0A1520` | `rgb(10, 21, 32)` | خلفية حاوية عرض صور الرنين المغناطيسي و`MriSampleView` |
| عنصر تنقل غير نشط | `AppColors.navInactive` | `#A0BAD0` | `rgb(160, 186, 208)` | أيقونات ونصوص شريط التنقل السفلي غير النشطة، سهم `chevron_left`، أيقونة `EmptyState`، أيقونة البداية في `SaleemTextField` |

### 3. ألوان مضمّنة مباشرة خارج `AppColors` (Hardcoded Colors)
- شريط التنقل السفلي (`AppShell`): خلفية `#F8FFFFFF` (`rgba(255,255,255,0.97)`) وظل `Color(0x1A1E5FA8)` (`rgba(30,95,168,0.10)`).
- زر الدائرة العلوي (`AppShell._roundBtn`): خلفية `Colors.white.withValues(alpha: 0.88)` وحد `Color(0xFFD6EAF8)` (`rgb(214,234,248)`).
- نصوص التسمية في `StatCard`: `Color(0xFF6A88A0)` (`rgb(106,136,160)`).
- تنبيه الذكاء الاصطناعي (`AlertType.ai` في `info_card.dart`): خلفية `#FFF8E1` (`rgb(255,248,225)`) ولون نص/أيقونة `#856404` (`rgb(133,100,4)`).
- صندوق خطأ تسجيل الدخول (`login_page.dart`): خلفية `Color(0xE6FFEBEB)` (`rgba(255,235,235,0.90)`) وحد `Color(0xFFF4A0A0)` (`rgb(244,160,160)`).
- ظلال البطاقات: `Color(0x171E5FA8)` (`rgba(30,95,168,0.09)`) في `StatCard`، و`Color(0x141E5FA8)` (`rgba(30,95,168,0.08)`) في `InfoCard` و`PatientCard`.
- شفافيات البطاقات البيضاء فوق الخلفية: `Colors.white.withValues(alpha: 0.92)` إلى `0.94`.
- رسام `MriSampleView`: `#FF2A4A6A`، `#CC1A3A5A`، `#992A6A9A`، `#59E8A020`.

### 4. التدرجات اللونية وأوضاع العرض
- **التدرجات اللونية في الكود:** تدرج خطي وحيد (`LinearGradient`) من `AppColors.primaryDark` (`#1A3A5C`) إلى `AppColors.primary` (`#1E5FA8`) في بطاقة الترويسة داخل `ReportPage` (`AlignmentDirectional.topStart` إلى `AlignmentDirectional.bottomEnd`) وفي بطاقة الترحيب داخل `PatientPortalPage`.
- **وضع الإضاءة (Light / Dark Mode):** التطبيق يدعم **Light Mode فقط** عبر `AppTheme.light()` في `MaterialApp.router` (`brightness: Brightness.light`، `useMaterial3: true`). لا يوجد `darkTheme` أو `ThemeMode` في المشروع.

---

## ثانياً: الخطوط والطباعة (Typography)

### 1. عائلة الخطوط واللغات
- **الخط المحدد في `AppTheme.light()`:** `fontFamily: 'Segoe UI'` على مستوى `ThemeData` بالكامل.
- **ملفات خطوط مدمجة (Custom Font Assets):** لا توجد أي خطوط مدمجة في `pubspec.yaml` (لا يوجد قسم `fonts:`، ولا يظهر خط عربي مخصص مثل Cairo أو Tajawal أو Noto Sans Arabic). تعتمد النصوص العربية والإنجليزية على خط النظام الافتراضي (أو `Segoe UI` على Windows، مع سقوط تلقائي Fallback للخط العربي للنظام على Android/iOS).
- **الاتجاه والتعريب (RTL / LTR & Localization):**
  - يدعم `SaleemApp` لغتين: `Locale('ar')` (الافتراضية في `LocaleController`) و`Locale('en')` مع `GlobalMaterialLocalizations`, `GlobalWidgetsLocalizations`, `GlobalCupertinoLocalizations`.
  - يعتمد الاتجاه التلقائي RTL للعربية وLTR للإنجليزية عبر مكونات Material، مع استخدام `AlignmentDirectional` في بعض المواضع (`login_page.dart`, `treatment_plan_page.dart`, `report_page.dart`).
  - يحتوي `AppStrings` (`lib/core/l10n/app_strings.dart`) على 29 مفتاحاً مترجماً فقط (نصوص شاشة الدخول، عناصر شريط التنقل السفلي، الترحيب في لوحة التحكم). باقي شاشات التطبيق (الأزرار الداخلية، العناوين، البطاقات، الرسائل، التنبيهات) مكتوبة بنصوص عربية ثابتة (Hardcoded Arabic Strings) ولا تتغير عند التبديل إلى الإنجليزية.

### 2. التسلسل الهرمي للخطوط (Type Scale)
معرّف في `AppTextStyles` (`lib/app/theme/app_text_styles.dart`) مع قيم إضافية مستخدمة مباشرة في الصفحات:

| النمط / الموضع | الحجم (`fontSize`) | الوزن (`fontWeight`) | ارتفاع السطر (`height`) | المسافة بين الحروف (`letterSpacing`) | اللون |
|---|---|---|---|---|---|
| `LoginPage` ترحيب | `30px` | `w800` | افتراضي | افتراضي | `#1A3A5C` |
| `AppTextStyles.hero` / `DashboardHero` | `28px` | `w800` | `1.2` | افتراضي | `#1A3A5C` |
| `StatCard` الرقم (wide) | `26px` | `w800` | افتراضي | افتراضي | `#1A3A5C` |
| `StatCard` الرقم (grid) | `24px` | `w800` | افتراضي | افتراضي | `#1A3A5C` |
| `AppTextStyles.title` / ترويسة التقرير وبوابة المريض / `ConfidenceRing` | `20px` | `w800` | افتراضي | افتراضي | `#1A2535` / `#FFFFFF` / لون الثقة |
| عنوان نافذة التحقق من البريد | `19px` | `w800` | افتراضي | افتراضي | `#1A3A5C` |
| اسم المريض في التفاصيل / عنوان المعالجة / `UnauthorizedPage` | `18px` | `w800` | افتراضي | افتراضي | `#1A3A5C` |
| عنوان `showSaleemSheet` | `17px` | `w800` | افتراضي | افتراضي | افتراضي |
| نص زر `PrimaryButton` / عنوان `EmptyState` / بطاقة نتيجة AI | `16px` | `w800` | افتراضي | افتراضي | `#FFFFFF` / `#1A2535` / `#1A3A5C` |
| `AppTextStyles.section` / `SectionTitle` / عنوان `InfoCard` / `PatientCard` | `15px` | `w800` / `w700` | افتراضي | افتراضي | `#1A3A5C` / `#1A2535` |
| `AppTextStyles.body` / تسميات الحقول / `SecondaryButton` | `14px` | `w500` / `w700` | `1.6` | افتراضي | `#1A2535` / `#1A3A5C` / `#1E5FA8` |
| نصوص البطاقات التفصيلية و`AlertBanner` والصفوف | `13px` | `w400`–`w700` | `1.5`–`1.7` | افتراضي | `#1A2535` / `#5A6A7E` |
| `AppTextStyles.meta` / `AppTextStyles.label` | `12px` | `w500` / `w700` | `1.5`–`1.7` | `0.3` (في `label` فقط) | `#5A6A7E` |
| `StatusBadge` / التفاصيل الثانوية / تاريخ الإشعار | `11px` | `w400`–`w700` | `1.5`–`1.7` | افتراضي | متنوع |
| نصوص `BottomNavigationBar` / `StatCard` الصغير / `QuickCard` / شارة حالة المستخدم | `10px` | `w600`–`w700` | افتراضي | افتراضي | `#1A3A5C` / `#A0BAD0` / `#6A88A0` |

---

## ثالثاً: الأزرار (Buttons)

جميع المكونات القياسية للأزرار معرّفة في `lib/core/widgets/saleem_buttons.dart`:

| النوع | البنية واللون | الأبعاد (`W x H`) | `BorderRadius` | `Padding` / المحاذاة | الأيقونة والمسافة | حالات التفاعل (Disabled / Loading) |
|---|---|---|---|---|---|---|
| **PrimaryButton** (`pill: false`) | `ElevatedButton` بخلفية `#1E5FA8` (`color ?? primary`) ونص أبيض، ظل `elevation: 4` بلون `#1E5FA8` شفافية `0.35` | `double.infinity x 50` | `12px` | `Row(center)` داخل زر بارتفاع `50px` | `size: 18`، `SizedBox(width: 8)` بين الأيقونة والنص | عند `loading: true` يُعطّل `onPressed: null` ويعرض `CircularProgressIndicator` (`22x22`, `strokeWidth: 2`, أبيض) |
| **PrimaryButton** (`pill: true`) | يستخدم في `LoginPage` فقط؛ خلفية `#1A3A5C` (`primaryDark`) | `double.infinity x 50` | `999px` | `Row(center)` | — | نفس سلوك `PrimaryButton` |
| **SecondaryButton** | `OutlinedButton` بخلفية `#EBF3FC` (`primaryLight`)، نص وحد `#1E5FA8` بسماكة `1.5px` | `double.infinity x 50` | `12px` | `Row(center)` | `size: 17`، `SizedBox(width: 8)` | عند `loading: true` يعرض مؤشراً (`20x20`, `strokeWidth: 2`, `#1E5FA8`) ويعطل الضغط |
| **GhostButton** | `OutlinedButton` بدون تعبئة، نص `#5A6A7E`، حد `#DCE6F1` بسماكة `1.5px` | `double.infinity x 50` | `12px` | `Text(label)` في المنتصف | لا يدعم أيقونة | عند `onPressed: null` (مثل زر «توليد PDF (غير موصول بعد)») يظهر بحالة معطّلة الافتراضية لـ Material |
| **TextButton / TextButton.icon** | بدون خلفية، نص `#2196C9` أو الافتراضي للثيم | حسب المحتوى | الافتراضي | افتراضي لـ Material | في «إضافة دواء»: `Icons.add` | يستخدم في: «نسيت كلمة المرور؟»، «عرض الكل»، «تبديل اللغة»، «إيقاف/تفعيل» في `UsersPage`، وأزرار الإلغاء في الحوارات |
| **IconButton** | أيقونة فقط أو ضمن `AppShell._roundBtn` (`42x42` دائري، خلفية بيضاء `0.88`، حد `1.5px` بلون `#D6EAF8`) | قياسي `48x48` (Material) أو `42x42` في `AppShell` | دائري | قياسي | `20px` (في `AppShell` وحذف المستخدم) | لا يحتوي على حالة تحميل مدمجة |
| **FloatingActionButton** | الافتراضي من Material 3 (`ColorScheme` الأساسي) مع أيقونة `Icons.person_add_alt_1` | `56x56` الافتراضي | `16px` الافتراضي في M3 | أسفل يسار/يمين الشاشة حسب الاتجاه | `24px` | موجود في شاشتين فقط: `PatientsPage` (لموظف الاستقبال فقط) و`UsersPage` (للمدير) |
| **أزرار `ElevatedButton` المباشرة** | مستخدمة خارج `saleem_buttons.dart` في: `confirmDialog`, `showNotifyUserEmailDialog`, `AppShell` (تسجيل خروج أحمر `#D94040`), `DashboardPage` (إعادة المحاولة), `UsersPage` (إعادة المحاولة), `UnauthorizedPage`, `errorBuilder` | عرض تلقائي أو `double.infinity` | الافتراضي لـ M3 | الافتراضي لـ M3 | `18px` في `showNotifyUserEmailDialog` | بدون مؤشر تحميل |

---

## رابعاً: الحواف والمسافات والتخطيط (Borders, Spacing & Layout)

### 1. الحواف (Border Radius)
- `999px`: `PrimaryButton(pill: true)`، `SearchField`، `StatusBadge`، شارات حالة المستخدم في `UsersPage`، شرائح `_chip` في `LoginPage`.
- `24px` (أعلى فقط): `showModalBottomSheet` في `showSaleemSheet`.
- `22px` (أعلى فقط): حاوية `bottomNavigationBar` في `AppShell`.
- `20px`: بطاقة التتبع الرئيسية في `AiProcessingPage`.
- `18px`: `StatCard`، `QuickCard`، `PatientCard`، بطاقة رأس المريض في `PatientDetailPage`، بطاقة الترويسة في `ReportPage` و`PatientPortalPage`، بطاقة النتيجة في `AiResultPage`.
- `16px`: `InfoCard`، `AlertDialog` في `app_dialogs.dart`، بطاقات القوائم في `UsersPage` و`ReportsPage` و`AiJobsPage` و`PatientDetailPage` و`_AdminDash`، وحاوية `_chip` المعلّقة في `LoginPage`.
- `14px`: بطاقات السجلات في `AuditPage`، حاوية عرض صورة الرنين في `MriUploadPage` و`MriViewerPage`، مربع أيقونة `QuickCard`.
- `12px`: `PrimaryButton`، `SecondaryButton`، `GhostButton`، حقول الإدخال (`InputDecorationTheme`)، `AlertBanner`، `SnackBar` (`showToast`)، `MriSampleView`، بطاقة الدواء في `TreatmentPlanPage`، صفوف الإعدادات في `AuditPage`.
- `8px`: شارات الثقة `StatusLowConfidence` و`StatusHighConfidence`.

### 2. الحدود والظلال (Borders & Shadows)
- **سماكة الحدود:**
  - `1.0px` (افتراضي `Border.all`): `InfoCard`, `StatCard`, `QuickCard`, `PatientCard`, `AlertBanner`, وبطاقات القوائم بلون `AppColors.glassBorder` (`#99D2EBFA`).
  - `1.5px`: حقول الإدخال، `GhostButton`, `SecondaryButton`, `SearchField`, وأزرار `AppShell._roundBtn` (`#D6EAF8`).
- **الظلال (`BoxShadow`):**
  - `AppShell` شريط التنقل السفلي: `color: Color(0x1A1E5FA8), blurRadius: 24, offset: Offset(0, -4)`.
  - `StatCard`: `color: Color(0x171E5FA8), blurRadius: 18, offset: Offset(0, 4)`.
  - `InfoCard` و`PatientCard`: `color: Color(0x141E5FA8), blurRadius: 14, offset: Offset(0, 4)`.
  - `PrimaryButton`: `elevation: 4`, `shadowColor: AppColors.primary.withValues(alpha: 0.35)`.
  - باقي البطاقات (`QuickCard`, بطاقات `UsersPage`, `ReportsPage`, `AiJobsPage`, `AuditPage`, `AiResultPage`): بدون `boxShadow` (تعتمد على الحد `glassBorder` فقط).

### 3. المسافات والتخطيط (Spacing & Grid)
- **الحشو العام للصفحات (`SaleemPage`):** `EdgeInsets.fromLTRB(16, 12, 16, bottomPadding)` حيث `bottomPadding = 90` (أو `110` في `AuditPage`). في `LoginPage`: `fromLTRB(24, 24, 24, 32)` داخل `ConstrainedBox(maxWidth: 430)`. في `ForgotPasswordPage` و`ResetPasswordPage`: `EdgeInsets.all(20)`.
- **الحشو الداخلي للبطاقات (`InfoCard`):** العنوان `fromLTRB(16, 14, 16, 10)`، والمحتوى `all(16)`، والهامش السفلي الافتراضي `fromLTRB(16, 0, 16, 12)` (تنتج مسافة أفقية تراكمية `32px` عندما تُستخدم `InfoCard` داخل `SaleemPage` الذي يملك padding `16px` فعلياً).
- **شبكات لوحة التحكم (`DashboardPage`):**
  - `_AdminDash`, `_ReceptionDash`, `_RadioDash`: `GridView.count(crossAxisCount: 3, crossAxisSpacing: 10, childAspectRatio: 0.85)` بـ padding أفقي `14px`.
  - `_DoctorDash`: `GridView.count(crossAxisCount: 2, crossAxisSpacing: 10, mainAxisSpacing: 10, childAspectRatio: 1.35)` للإحصائيات و`1.4` للإجراءات السريعة.
- **الاستجابة (Responsive Design):**
  - `LoginPage` محصورة بعرض أقصى `430px` وممركزة (`Center` + `ConstrainedBox`).
  - لا توجد نقاط توقف (`Breakpoints` أو `LayoutBuilder`) لبقية الصفحات؛ جميعها مصممة بتخطيط عمودي متدفق للعرض الهاتفي (`ListView` بعرض الشاشة الكامل)، مع استخدام `GridView.count` ثابت الأعمدة (2 أو 3) مما يعتمد على `FittedBox` في `StatCard` لمنع overflow الأرقام.

---

## خامساً: البطاقات والمكونات المتكررة (Cards & Reusable Containers)

| نوع البطاقة | الملف المعرّف فيه | الخلفية والحدود والظلال | ترتيب المحتوى والمسافات |
|---|---|---|---|
| **InfoCard** | `lib/core/widgets/info_card.dart` | أبيض `0.93`، نصف قطر `16px`، حد `glassBorder`، ظل `14px` | رأس اختياري (`title` 15px bold + `trailing`) يتبعه `Divider(height: 1)` ثم محتوى `padding: 16`. تُستخدم في تفاصيل المريض، التسجيل، الفحص، النتائج، التقارير، الإعدادات، وبوابة المريض |
| **PatientCard** | `lib/core/widgets/patient_card.dart` | أبيض `0.93`، نصف قطر `18px`، حد `glassBorder`، ظل `14px`، `padding: 16x14` | `Row`: `CircleAvatar` (`r: 22`, `#1E5FA8`) بالأحرف الأولى -> عمود (`اسم 15px bold` + `العمر والجنس ورقم الملف 12px` + `آخر فحص وتاريخه 12px`) -> عمود نهاية (`StatusBadge` + `Icons.chevron_left`) |
| **StatCard** | `lib/app/shell/app_shell.dart` | أبيض `0.92`، نصف قطر `18px`، حد `glassBorder`، ظل `18px` | وضعان: شبكي (`Column`: دائرة أيقونة `r: 21` + رقم `24px` داخل `FittedBox` + تسمية `10px` بسطرين) وعريض `wide: true` (`Row`: أيقونة + عمود رقم `26px` وتسمية `11px` + `chevron_left`) |
| **QuickCard** | `lib/app/shell/app_shell.dart` | أبيض `0.93`، نصف قطر `18px`، حد `glassBorder`، بدون ظل | `Column`: مربع أيقونة `44x44` بحواف `14px` وخلفية ملونة `0.15` + مسافة `6px` + تسمية `10px w700` |
| **بطاقة الترويسة المتدرجة** | `report_page.dart` و`patient_portal_page.dart` | تدرج من `#1A3A5C` إلى `#1E5FA8`، نصف قطر `18px`، `padding: 18` | نصوص بيضاء وشفافة `white70` (ترويسة المنصة في التقرير أو تحية المريض في البوابة) |
| **بطاقات `ListTile` المغلفة** | `users_page.dart`, `patient_detail_page.dart`, `ai_jobs_page.dart`, `reports_page.dart`, `audit_page.dart` | أبيض `0.93`–`0.94`، نصف قطر `14`–`16px`، حد `glassBorder`، بدون ظل | تحتوي `CircleAvatar` (`primaryLight` أو `purpleBg` أو `successBg`) + عنوان + وصف + `StatusBadge` أو أزرار إجراءات |
| **بطاقة النتيجة والتتبع للـ AI** | `ai_result_page.dart`, `ai_processing_page.dart` | أبيض `0.94`، نصف قطر `18px` أو `20px`، حد `glassBorder` | في `AiResultPage`: `ConfidenceRing` (`100x100`) بجانب معرف المهمة والفحص والنموذج وشارة الثقة. في `AiProcessingPage`: أيقونة `64px`، عنوان، نص الحالة، `LinearProgressIndicator` بارتفاع `8px` |
| **بطاقة الدواء** | `treatment_plan_page.dart` | خلفية `#EBF3FC` (`primaryLight`)، نصف قطر `12px`، `padding: 12` | اسم الدواء (`13px bold`) + الجرعة والمدة (`11px`) + زر حذف أيقونة حمراء |
| **بطاقة الصلاحية المفقودة / خطأ** | `dashboard_page.dart`, `users_page.dart`, `patient_detail_page.dart` | مسطحة بدون بطاقة أحياناً أو داخل `EmptyState` | أيقونة مركزية كبيرة + نص + زر إعادة المحاولة |

---

## سادساً: الأيقونات والرسومات والمؤشرات (Iconography, Graphics & Indicators)

- **مكتبة الأيقونات:** `Material Icons` المدمجة في Flutter (`Icons.*`)، مع تضمين حزمة `cupertino_icons: ^1.0.8` في `pubspec.yaml` دون استخدام مباشر لها في واجهات الصفحات.
- **النمط الغالب للأيقونات:** مزيج من الأيقونات المفرغة (`_outlined` مثل `home_outlined`, `email_outlined`, `lock_outline`, `notifications_none`, `cloud_upload_outlined`, `description_outlined`, `delete_outline`, `visibility_outlined`) والممتلئة (`Icons.groups`, `Icons.check`, `Icons.image`, `Icons.auto_awesome`, `Icons.cloud_upload`, `Icons.image_search`, `Icons.add`, `Icons.verified`).
- **الأحجام المستخدمة:**
  - `64px`: أيقونة المعالجة في `AiProcessingPage`، أيقونة القفل في `UnauthorizedPage`.
  - `56px`: أيقونة `EmptyState` و`errorBuilder` في الموجه.
  - `52px`: أيقونة البريد في `EmailVerificationDialog`.
  - `44–48px`: أيقونات تعذر الاتصال بالخادم (`cloud_off_outlined`).
  - `22–24px`: أيقونات `QuickCard` و`BottomNavigationBar` و`FAB`.
  - `18–20px`: أيقونات الأزرار القياسية، شريط `AppShell` العلوي، `SearchField`، `StatCard`.
  - `16px`: أيقونات السجلات في `_AdminDash`.
- **الرسومات التوضيحية المخصصة (`CustomPainter`):**
  1. **`ConfidenceRing` (`lib/core/widgets/confidence_ring.dart`):** حلقة دائرية بحجم `100x100` (نصف قطر الرسم `42px`، سماكة الخط `8px`، نهايات دائرية `StrokeCap.round`) تبدأ من الأعلى (`-π/2`) وتعرض النسبة المئوية وكلمة «الثقة» في المنتصف باللون `#1E5FA8` للثقة العادية و`#E8A020` للمنخفضة (`< 70%`).
  2. **`MriSampleView` (`lib/core/widgets/mri_sample_view.dart`):** رسم توضيحي ثنائي الأبعاد يحاكي مقطعاً دماغياً بأشكال بيضاوية متداخلة على خلفية `#0A1520`، مع شكل بيضاوي برتقالي-أصفر (`#E8A020`) كمنطقة اهتمام اختيارية (`showOverlay`). يُستخدم كصورة نائبة قبل رفع الصورة أو كبديل عند تعذر تحميل الصورة من الشبكة.
- **مؤشرات التحميل:** `CircularProgressIndicator` (لتحميل الصفحات، و`22x22` أو `20x20` داخل الأزرار)، و`LinearProgressIndicator` (في `MriUploadPage` أثناء الرفع وفي `AiProcessingPage` بارتفاع `8px`).
- **الرسوم البيانية:** لا توجد مكتبات رسوم بيانية (Charts) في التطبيق؛ الإحصائيات تُعرض رقمياً فقط في `StatCard`.

---

## سابعاً: تحليل جميع الصفحات المكتشفة (Page Inventory & Detailed Specs)

### 1. جدول الصفحات المكتشفة من `app_router.dart` و`features/`

| الصفحة (Widget) | المسار (Route) | وظيفتها | مكوناتها الرئيسية | أسلوب التصميم | أهم التفاصيل |
|---|---|---|---|---|---|
| `LoginPage` | `/login` | تسجيل دخول جميع المستخدمين وتغيير اللغة | شعار، عنوان وترحيب، حقول البريد وكلمة المرور، زر نسيت كلمة المرور، زر دخول، حوار تحقق البريد | مركزي (`maxWidth: 430`) على `SaleemBackground` | أزرار الأدوار التجريبية والتسجيل الذاتي معلّقة (`commented out`) في الكود |
| `ForgotPasswordPage` | `/forgot` | إرسال رابط استعادة كلمة المرور عبر Firebase Auth | `AppBar`، نص توضيحي، حقل بريد، `AlertBanner`، زر أساسي، زر شبحي، `InfoCard` | نموذج عمودي بسيط على `SaleemBackground` | زر الرجوع يعود مباشرة إلى `/login` |
| `ResetPasswordPage` | `/reset-password` | تعيين كلمة مرور جديدة عند فتح رابط الاستعادة | `AppBar`، بطاقة البريد المستهدف، حقلا كلمة المرور والتأكيد، زر الحفظ وزر العودة | نموذج عمودي على `SaleemBackground` | يعرض `CircularProgressIndicator` إذا لم تكن جلسة الاستعادة نشطة |
| `EmailVerificationDialog` | Modal فوق `/login` | حجب الدخول حتى تأكيد البريد الإلكتروني | `AwesomeDialog(noHeader)`، أيقونة `52px`، نصوص، `InfoCard` للبريد، عداد تنازلي 60 ثانية، 3 أزرار | نافذة منبثقة منبثقة من `AwesomeDialog` | غير قابلة للإغلاق بالضغط خارجها أو زر الرجوع؛ تفحص الحالة تلقائياً عند العودة للتطبيق |
| `DashboardPage` | `/app` | لوحة التحكم المخصصة حسب الدور | `DashboardHero`، شبكة `StatCard`، شبكة `QuickCard`، قائمة نشاط أو مرضى أو فحوصات | تختلف بين Admin (3 أعمدة) وReception/Radiology (3 أعمدة) وDoctor (عمودين) | المريض يُعاد توجيهه تلقائياً إلى `/app/portal` |
| `PatientsPage` | `/app/patients` و`/app/assigned` | عرض والبحث وتصفية المرضى | `SearchField`، شرائح تصفية `ChoiceChip`، قائمة `PatientCard`، `FAB` للاستقبال فقط | عمود بحث + قائمة قابلة للسحب للتحديث | في مسار `/app/assigned` (للطبيب) تُخفى شرائح التصفية |
| `PatientDetailPage` | `/app/patient` و`/app/patient/:patientId` | عرض ملف المريض وفحوصاته وتقاريره وإجراءاته | بطاقة رأس بالأحرف الأولى، `InfoCard` للبيانات، قائمة فحوصات، قائمة تقارير، أزرار إجراءات حسب الدور | `SaleemPage` مكدسة عمودياً | تظهر أزرار التعديل/إرسال البيانات، تسجيل فحص، رفع MRI، أو التشخيص حسب الصلاحية |
| `RegisterPatientPage` | `/app/register-patient` و`/app/patient/:patientId/edit` | تسجيل مريض جديد أو تعديل بياناته وإسناد طبيب | `InfoCard` تحوي حقول النص، منتقي التاريخ، قوائم منسدلة للجنس والطبيب، أزرار حفظ وإلغاء | `SaleemPage` نموذج داخل `InfoCard` | كلمة مرور حساب المريض المُنشأ تُضبط لتكون البريد الإلكتروني نفسه مع حوار إرسالها بالبريد |
| `RegisterExaminationPage` | `/app/register-exam` و`/app/patient/:patientId/register-exam` | تسجيل فحص رنين جديد لمريض | `InfoCard` تحوي قائمة المرضى، نوع الفحص (3 خيارات)، تاريخ الفحص، ملاحظات | `SaleemPage` نموذج داخل `InfoCard` | بعد الحفظ ينتقل تلقائياً إلى `/app/mri-upload` |
| `MriUploadPage` | `/app/mri-upload` | اختيار ورفع صورة فحص إلى Cloudinary ثم بدء AI | تنبيها معلومات، اختيار الفحص، معاينة صورة (`200px`)، بطاقة بيانات الملف، شريط تقدم، أزرار اختيار/إزالة/رفع | `SaleemPage` متعددة الأقسام | مقصور على دور `radiology` فقط في الموجه |
| `MriViewerPage` | `/app/mri-viewer` و`/app/mri-viewer/:examId` | عرض صورة الرنين مع أدوات التكبير والتراكب | حاوية صورة (`280px`)، `InfoCard` لمعلومات الصورة، `InfoCard` لأدوات العرض (`Slider` 1–2.5x، `Switch`)، تنبيه AI، زر تحليل/نتيجة | `SaleemPage` | إذا كان المستخدم مريضاً (`patient`) تعرض الصورة فقط دون أي معلومات أو أدوات |
| `RadiologyReportPage` | `/app/radiology-report` | شاشة هيكلية لتقرير أخصائي الأشعة | `AlertBanner` توضيحي، `InfoCard` بقسمي النتائج والانطباع (`—`) | `SaleemPage` للعرض فقط | مقصورة على دور `radiologist` (غير المعتمد بعد)، غير تفاعلية |
| `AiJobsPage` | `/app/ai-jobs` | استعراض مهام الذكاء الاصطناعي وتشغيل مهام جديدة | تنبيه AI، زر بدء تحليل جديد، قائمة `ListTile` للمهام مع شارات الحالة | `SaleemPage` | متاحة للأشعة والمدير والطبيب |
| `AiProcessingPage` | `/app/ai-processing/:jobId` | متابعة حالة مهمة التحليل كل 4 ثوانٍ | تنبيه AI، بطاقة بيضاء بحواف `20px` و`LinearProgressIndicator`، `InfoCard` توضيحية | `SaleemPage` | تنتقل تلقائياً إلى `/app/ai-result/:jobId` عند الاكتمال |
| `AiResultPage` | `/app/ai-result` و`/app/ai-result/:jobId` | عرض نتائج تحليل الذكاء الاصطناعي التفصيلية | تنبيه AI، بطاقة `ConfidenceRing`، بطاقة الملخص، بطاقات المناطق المكتشفة، القيود، بيانات المعالجة، أزرار المراجعة والعرض | `SaleemPage` | زر «مراجعة النتيجة واتخاذ قرار» يظهر للطبيب فقط |
| `AiReviewPage` | `/app/ai-review` و`/app/ai-review/:jobId` | توثيق قرار الطبيب حول مخرجات AI | تنبيه AI، ملخص AI، 3 خيارات `RadioListTile`، حقل تعليق، سجل مراجعة سابق، زر حفظ | `SaleemPage` | يتطلب ذكر سبب عند اختيار «رفض»، وينتقل إلى `/app/diagnosis/:examId` بعد الحفظ |
| `DiagnosisPage` | `/app/diagnosis/:examId` | كتابة التشخيص السريري والملاحظات الطبية | تنبيه AI، بطاقة المريض والفحص، بطاقة ملخص AI، بطاقة حقول التشخيص والملاحظات، زرا حفظ ومتابعة / حفظ مسودة | `SaleemPage` | ينتقل إلى `/app/treatment/:reportId` عند اختيار المتابعة |
| `TreatmentPlanPage` | `/app/treatment/:reportId` | إعداد خطة العلاج والأدوية والمتابعة والتعليمات | بطاقة التشخيص، بطاقة الخطة مع قائمة الأدوية المضافة، حقول الدواء، حقول المتابعة والتعليمات، 3 أزرار حفظ/إرسال | `SaleemPage` | يضيف الدواء المكتوب غير المؤكد تلقائياً عند الحفظ؛ يوفر إرسالاً عبر البريد |
| `ReportsPage` | `/app/reports` | قائمة التقارير الطبية للطبيب | قائمة بطاقات `ListTile` تعرض اسم المريض ورقم التقرير والتاريخ و`StatusBadge` | `SaleemPage` | مقصورة على الطبيب |
| `ReportPage` | `/app/report` و`/app/report/:reportId` | عرض التقرير الطبي النهائي واعتماده وإرساله | ترويسة متدرجة، بطاقة الحالة، بيانات المريض، ملخص AI، التشخيص، الخطة، الاعتماد، أزرار الاعتماد والإرسال والتعديل | `SaleemPage` | يحتوي على زر معطّل `توليد PDF (غير موصول بعد)` بعد الاعتماد |
| `PatientPortalPage` | `/app/portal` | بوابة المريض لعرض فحوصاته وتقاريره المعتمدة | ترويسة ترحيب متدرجة، قسم «فحوصاتي» مع زر عرض الصورة، قسم «تقريري الطبي» الكامل، زر «تحديد كمقروء» أو PDF معطّل، تنبيه إعلامي | `SaleemPage` | الصفحة الوحيدة للمريض داخل `AppShell` مع زر الخروج |
| `UsersPage` | `/app/users` | إدارة مستخدمي النظام وتفعيلهم وحذفهم | شرائح تصفية `FilterChip` حسب الدور، قائمة بطاقات المستخدمين بأزرار إيقاف/تفعيل وحذف، `FAB` لإضافة مستخدم، نوافذ سفلية `AddUserSheet`/`EditUserSheet` | `SaleemPage` | مقصورة على المدير (`admin`) |
| `AuditPage` | `/app/audit` | عرض سجلات التدقيق وإعدادات تجريبية | `TabBar` بتبويبين: سجلات التدقيق + إعدادات النظام (للقراءة فقط) + زر تبديل اللغة | `SaleemPage` بـ `TabBarView` ارتفاعه الثابت `620px` | مقصورة على المدير |
| `SettingsPage` | `/app/settings` | إعدادات اللغة ومعلومات الحساب والقرارات المفتوحة | 4 بطاقات `InfoCard` (اللغة، بيئة التطبيق، الحساب، قرارات مفتوحة)، `AlertBanner` تحذيري، زر تسجيل الخروج أحمر | `SaleemPage` | مقصورة على المدير في التوجيه رغم عدم وجود رابط لها في الشريط السفلي |
| `UnauthorizedPage` | `/app/unauthorized` | شاشة رفض الصلاحية | أيقونة قفل `64px`، عنوان، شرح قواعد Firestore، زر العودة للوحة التحكم | `Scaffold` ممركز داخل `AppShell` | تظهر عند محاولة فتح مسار غير مصرح للدور الحالي |
| `ErrorPage` (`errorBuilder`) | أي مسار غير معرّف | شاشة خطأ التوجيه | أيقونة `error_outline` `56px`، «الصفحة غير موجودة»، عرض URI، زر العودة للوحة التحكم | `Scaffold` ممركز | خارج `ShellRoute` |

### 2. الوصف التفصيلي للإطار المشترك (`AppShell` و`SaleemPage`)
- **الشريط العلوي في `AppShell`:** ليس `AppBar` تقليدياً بل صف مخصص بارتفاع ضمني داخل `SafeArea` وبحشو `fromLTRB(12, 4, 12, 0)` فوق محتوى كل شاشات `/app/*`:
  - في البداية: زر رجوع دائري `42x42` (يظهر إذا أمكن الرجوع أو تجاوز عمق المسار مقطعين، وإلا مساحة فارغة `width: 42`).
  - `Spacer()`.
  - زر الإشعارات الدائري `42x42` مع نقطة حمراء `CircleAvatar(radius: 4)` في الموضع `(top: 6, left: 8)` عند وجود إشعارات غير مقروءة. يفتح `BottomSheet` (`_NotificationsBody`) يعرض قائمة `ListTile` للإشعارات مع وسمها كمقروءة عند النقر.
  - مسافة `8px` ثم `CircleAvatar(radius: 21)` بلون `#1A3A5C` يحمل الأحرف الأولى للمستخدم. النقر عليه يفتح `BottomSheet` يعرض الاسم، الدور، اسم المستخدم، الجلسة (`Firebase Auth`)، زر تسجيل الخروج الأحمر، وزر تبديل اللغة `العربية / English`.
- **الشريط السفلي (`BottomNavigationBar`) في `AppShell`:** حاوية مرتفعة بارتفاع `64px` وحواف علوية `22px`، بدون `BottomNavigationBar` القياسي بل `Row` من `Expanded(InkWell)`. عدد العناصر يتغير حسب الدور:
  - **المدير (5 عناصر):** لوحة التحكم، المرضى، المستخدمون، التدقيق، تسجيل الخروج.
  - **الاستقبال (4 عناصر):** لوحة التحكم، المرضى، تسجيل، تسجيل الخروج.
  - **الأشعة وأخصائي الأشعة (5 عناصر):** لوحة التحكم، المرضى، رفع، مهام الذكاء الاصطناعي، تسجيل الخروج.
  - **الطبيب (4 عناصر):** لوحة التحكم، مرضاي، التقارير، تسجيل الخروج.
  - **المريض (عنصران):** تقاريري، تسجيل الخروج.
- **المحتوى الداخلي (`SaleemPage`):** `Scaffold` شفاف فوق `SaleemBackground`، **بدون `AppBar`** (لعدم تكرار زر الرجوع مع `AppShell`)؛ وبالتالي لا يظهر عنوان الصفحة (`title`) بصرياً على الشاشة نفسها رغم تمريره في كل استدعاء لـ `SaleemPage`.
- **الحوارات والنوافذ السفلية (`app_dialogs.dart`):**
  - `confirmDialog`: `AlertDialog` بحواف `16px`، عنوان `w800`، نص بارتفاع سطر `1.6`، زر «إلغاء» وزر تأكيد (أزرق أو أحمر).
  - `showSaleemSheet`: `ModalBottomSheet` أبيض بحواف علوية `24px`، مقبض علوي `40x4`، عنوان `17px w800`، ومحتوى قابل للتمرير.
  - `showToast`: `SnackBar` عائم بحواف `12px` وهامش سفلي `80px` لتجنب تغطية شريط التنقل السفلي.

---

## ثامناً: تجربة المستخدم والرحلات الفعلية (User Journeys)

بناءً على ملفات التوجيه (`app_router.dart`) والشاشات الفعلية، توجد الرحلات التالية:

1. **تسجيل الدخول والتحقق واستعادة كلمة المرور:**
   - يبدأ التطبيق على `/login`. يُدخل المستخدم البريد الإلكتروني وكلمة المرور.
   - إذا كان البريد غير موثق، يظهر `EmailVerificationDialog` الحاجز (مع إمكانية إعادة الإرسال بعد مهلة 60 ثانية، والتحقق اليدوي أو التلقائي عند العودة للتطبيق، أو تسجيل الخروج).
   - بالضغط على «نسيت كلمة المرور؟» ينتقل المستخدم إلى `/forgot` لإدخال بريده وإرسال رابط الاستعادة، وعند فتح رابط الاستعادة يعود التطبيق لفتح `/reset-password` لتعيين كلمة مرور جديدة.
   - **ملاحظة واقعية:** لا توجد شاشة أو مسار متاح لإنشاء حساب ذاتي (`/sign-up` غير مسجل في `GoRouter` وزر «إنشاء حساب» معلّق في `LoginPage`). يتم إنشاء حسابات الطاقم من لوحة المدير، وحسابات المرضى تلقائياً عند تسجيل المريض من الاستقبال/المدير.
2. **تسجيل المرضى والبحث عنهم (الاستقبال / المدير):**
   - من لوحة التحكم أو الشريط السفلي -> `/app/patients` أو `/app/register-patient`.
   - البحث بالاسم أو المعرف أو رقم الملف الطبي (`MRN`)، والتصفية بالحالة (الكل، بانتظار الرفع، قيد المعالجة، معتمد).
   - عند تسجيل مريض جديد (`RegisterPatientPage`)، تُطلب البيانات الأساسية والبريد الإلكتروني (يصبح هو نفسه كلمة المرور الأولية) ويُختار الطبيب المعالج. بعد الحفظ، يعرض النظام حواراً (`showNotifyUserEmailDialog`) لفتح تطبيق البريد وإرسال بيانات الدخول للمريض، ثم ينتقل لملف المريض `/app/patient/:id`.
3. **تسجيل الفحص ورفع صورة الرنين المغناطيسي (موظف الأشعة):**
   - من ملف المريض (`/app/patient/:id/register-exam`) أو مسار `/app/register-exam`، يُسجل فحص جديد، فينقل التطبيق المستخدم مباشرة إلى `/app/mri-upload`.
   - في `MriUploadPage` يختار الموظف الفحص وصورة (PNG/JPG) من المعرض عبر `ImagePicker`، يعاينها، ويرفعها إلى Cloudinary، ثم يضغط زر «بدء تحليل الذكاء الاصطناعي».
4. **تشغيل ومتابعة وعرض نتائج الذكاء الاصطناعي (الأشعة / الطبيب):**
   - عند بدء التحليل ينتقل المستخدم إلى `/app/ai-processing/:jobId` الذي يستعلم الخادم كل 4 ثوانٍ تلقائياً، وعند الاكتمال ينقله تلقائياً إلى `/app/ai-result/:jobId`.
   - تعرض صفحة النتيجة حلقة الثقة (`ConfidenceRing`) وشارة الثقة والملخص والمناطق المكتشفة والقيود، مع زر الانتقال إلى عارض الصورة (`/app/mri-viewer/:examId`).
5. **مراجعة الطبيب والتشخيص وخطة العلاج واعتماد التقرير (الطبيب):**
   - سلسلة مترابطة من 4 خطوات:
     1) من نتيجة AI ينتقل إلى `/app/ai-review/:jobId` لاختيار قرار (قبول / قبول مع ملاحظات / رفض مع سبب) وكتابة تعليق -> الحفظ ينقل إلى التشخيص.
     2) `/app/diagnosis/:examId`: إدخال التشخيص السريري والملاحظات -> «حفظ التشخيص ← خطة العلاج» ينقل إلى الخطة.
     3) `/app/treatment/:reportId`: إدخال ملخص العلاج، إضافة الأدوية (اسم، جرعة، مدة)، موعد المتابعة، وتعليمات المريض -> «حفظ وإنشاء التقرير النهائي» ينقل إلى التقرير.
     4) `/app/report/:reportId`: معاينة التقرير، اعتماده نهائياً (مع حوار تأكيد)، وإرساله لبوابة المريض أو عبر تطبيق البريد الإلكتروني.
6. **بوابة المريض وتجربته (`/app/portal`):**
   - فور تسجيل دخول المريض، يوجهه `GoRouter` تلقائياً إلى `/app/portal`.
   - يستعرض المريض قائمة فحوصاته (مع إمكانية فتح الصورة فقط في `/app/mri-viewer/:examId` دون أدوات أو بيانات وصفية) وتقاريره المعتمدة والمسلّمة شاملة التشخيص وخطة العلاج والأدوية والمتابعة والتعليمات، مع زر «تحديد التقرير كمقروء».
7. **الإشعارات وإدارة النظام:**
   - الإشعارات متاحة من أيقونة الجرس في أعلى `AppShell` عبر `BottomSheet` يعرض الإشعارات مع وسمها كمقروءة عند النقر.
   - المدير يصل إلى `/app/users` (إضافة/تعديل/إيقاف/حذف) و`/app/audit` (سجلات التدقيق وإعدادات العرض) عبر الشريط السفلي، بينما مسار `/app/settings` معرّف في الموجه دون رابط مباشر له في شريط التنقل أو لوحة التحكم.
