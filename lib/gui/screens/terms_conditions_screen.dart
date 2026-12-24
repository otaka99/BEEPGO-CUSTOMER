import 'package:flutter/material.dart';
import 'package:beepgo_customer/gui/widgets/beepgo_app_header.dart';
import 'package:beepgo_customer/services/service_locator.dart';
import 'package:beepgo_customer/view_models/this_application_view_model.dart';
import 'package:flutter_html/flutter_html.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:beepgo_customer/utils/app_theme.dart';

import '../languages/language_constants.dart';
import 'support/support_home_screen.dart';

class TermsConditionsScreen extends StatefulWidget {
  final int initialTab;
  const TermsConditionsScreen({super.key, this.initialTab = 0});

  @override
  TermsConditionsScreenState createState() => TermsConditionsScreenState();
}

class TermsConditionsScreenState extends State<TermsConditionsScreen> {
  ThisApplicationViewModel thisAppModel = serviceLocator<ThisApplicationViewModel>();
  late int _activeTab; // 0 for Terms, 1 for Privacy

  @override
  void initState() {
    super.initState();
    _activeTab = widget.initialTab;
  }

  // --- BeepGo Terms & Conditions v1.3 (generated from the final T&C source; Arabic version prevails) ---
  // privacy tab shows section 10 (personal data) of the same document
  static const String supportEmail = 'customerservice@beepgo.org';
  // customer service WhatsApp / phone: fill in when announced; the line is hidden while empty
  static const String supportHotline = '';

  static const String _addressAr = 'القاهرة – بولاق – شارع عبد المنعم رياض – برج الدوحة (ماسبيرو) – الدور السابع';
  static const String _addressEn = 'Cairo – Boulaq – Abdel Moneim Riad St. – Doha Tower (Maspero) – 7th floor';

  static String get _contactAr => '<li><b>التواصل:</b> $supportEmail'
      '${supportHotline.isEmpty ? '' : ' • واتساب/هاتف خدمة العملاء: $supportHotline'}'
      ' • العنوان: $_addressAr.</li>';

  static String get _contactEn => '<li><b>Contact:</b> $supportEmail'
      '${supportHotline.isEmpty ? '' : ' • Customer service WhatsApp/phone: $supportHotline'}'
      ' • Address: $_addressEn.</li>';

  static String get _termsHtmlAr => """
<p><b>BeepGo — شروط وأحكام استخدام المنصة</b><br/>النسخة العربية المعتمدة | الإصدار 1.3 | تاريخ السريان: 1 يناير 2027</p>
<h3>1. مقدمة وتعريفات</h3>
<p>تحكم هذه الشروط والأحكام استخدامك لمنصة BeepGo (تطبيق العميل وتطبيق السائق والموقع www.beepgo.net)، وهي منصة رقمية لتنظيم نقل الركاب عبر خطوط ثابتة. وباستخدامك المنصة أو بإتمام الحجز، فأنت تقر بأنك قرأت هذه الشروط ووافقت عليها.</p>
<ul>
<li><b>الشركة / BeepGo:</b> شركة «بيبجو السيد» Beep Go Elsayed، شركة ذات مسئولية محدودة مؤسسة وفقًا لقانون الاستثمار رقم 72 لسنة 2017، مقيدة بالسجل التجاري برقم 311111 – مكتب سجل تجاري استثمار القاهرة، الرقم الموحد للسجل التجاري \u206611111-0003-10530\u2069، ومركزها: $_addressAr.</li>
<li><b>المنصة:</b> تطبيق العميل، وتطبيق السائق، والموقع الإلكتروني، واللوحة الإدارية.</li>
<li><b>العميل / الراكب:</b> كل شخص يسجّل حسابًا أو يحجز رحلة.</li>
<li><b>الخط:</b> مسار ثابت له محطات ركوب ونزول ومواعيد معلنة.</li>
<li><b>الرحلة:</b> انتقال واحد على خط (ذهاب أو عودة).</li>
<li><b>موعد الرحلة:</b> موعد الركوب المعلن في محطة ركوب الراكب كما يظهر في التطبيق.</li>
<li><b>الاشتراك:</b> باقة رحلات مدفوعة مسبقًا (أسبوعي 10 رحلات، شهري 44 رحلة، وفق ما يُعلن في التطبيق).</li>
<li><b>المحفظة:</b> رصيد العميل داخل تطبيق BeepGo، يُضاف إليه ما يُرد له من مبالغ أو ما يُقرره فريق خدمة العملاء من تعويضات، ولا يُشحن من التطبيق، ويُستخدم لدفع رحلات الذهاب أو الذهاب والعودة.</li>
</ul>
<h3>2. قبول الشروط والأهلية</h3>
<ul>
<li>يلزم أن يكون عمر المستخدم صاحب الحساب 18 سنة على الأقل، وأن يكون متمتعًا بالأهلية القانونية للتعاقد.</li>
<li><b>الأطفال:</b> يُسمح للطفل بالركوب بصحبة وليّ أمره أو بالغ مرافق وتحت مسؤوليته الكاملة، وفق الآتي: الطفل دون سنتين يُحمل في حضن مرافقه دون مقعد ودون رسوم (طفل واحد لكل بالغ)؛ ومن سنتين حتى أقل من 12 سنة يلزم حجز مقعد مستقل بكامل قيمة الرحلة؛ ومن 12 سنة فأكثر يُعامل معاملة الراكب البالغ. ولا يُسمح لمن هم دون 16 سنة بالركوب منفردين دون مرافق بالغ.</li>
<li>يُحدِّد العميل عند الحجز في التطبيق عدد الأطفال من سنتين حتى أقل من 12 سنة (بمقاعد) وعدد الأطفال دون سنتين (على الحجر)، ولا يقبل التطبيق حجزًا لأطفال دون مقعد لراكب بالغ، ولا أكثر من طفل واحد دون سنتين لكل بالغ، ولا يكتمل الحجز إلا بتأكيد العميل أنه لن يركب أي راكب دون 16 سنة بدون مرافق بالغ.</li>
<li>بالنقر على «موافق» أو بإتمام أول حجز، تُعدّ موافقًا على هذه الشروط وعلى سياسة الخصوصية.</li>
<li>تُقدَّم هذه الشروط باللغة العربية، وهي النسخة المعتمدة عند أي تعارض مع أي ترجمة.</li>
<li>إذا لم توافق على هذه الشروط، يُرجى عدم استخدام المنصة.</li>
</ul>
<h3>3. الحساب والتسجيل</h3>
<ul>
<li>تلتزم بتقديم بيانات صحيحة وحديثة (الاسم الكامل، رقم الموبايل/واتساب)، وبتحديثها عند تغيّرها.</li>
<li>حسابك شخصي ولا يجوز مشاركته أو تحويله، وأنت مسؤول عن كل نشاط يتم من خلاله عند إهمال سرية بيانات الدخول.</li>
<li>يحق لـ BeepGo إيقاف الحساب أو إغلاقه إذا ثبت تقديم بيانات غير صحيحة أو إساءة استخدام المنصة، مع إشعارك بالسبب حيثما أمكن.</li>
</ul>
<h3>4. الحجز والرحلات والاشتراكات</h3>
<ul>
<li>تعمل BeepGo على خطوط ثابتة بمحطات ومواعيد معلنة في التطبيق.</li>
<li><b>الصفة القانونية:</b> تزاول BeepGo نشاط النقل البري للركاب باستخدام تكنولوجيا المعلومات وفق قيدها بالسجل التجاري، وتلتزم بالقيد في سجل الناقلين وباستخراج وتجديد تراخيص مزاولة النشاط من جهاز تنظيم النقل البري الداخلي والدولي والجهات المختصة، وبأن تكون المركبات والسائقون مرخَّصين ومستوفين للاشتراطات القانونية.</li>
<li><b>التأمين:</b> تلتزم BeepGo بأن تكون المركبات المستخدمة في تشغيل الخطوط مغطاة بالتأمين الإجباري وبتأمين الركاب وفق ما يوجبه القانون، وتُقدَّم بيانات وثيقة التأمين لمن يطلبها من الركاب عند الحاجة.</li>
<li>يكتمل الحجز عند ظهور رسالة تأكيد في التطبيق تتضمن الخط ومحطة الركوب والموعد والسعر.</li>
<li>أنواع الرحلات: اشتراك أسبوعي (10 رحلات)، اشتراك شهري (44 رحلة)، ذهاب فقط، ذهاب وعودة.</li>
<li>الحجز والاشتراك شخصيان، ولا يجوز تحويلهما إلى شخص آخر.</li>
<li>حق الركوب مرتبط بمقعد محجوز داخل المركبة، ولا يُسمح بتجاوز السعة المعتمدة.</li>
</ul>
<h3>5. الأسعار والدفع</h3>
<ul>
<li>تُعرض الأسعار بالجنيه المصري في التطبيق قبل الحجز، شاملةً كل الضرائب والرسوم، دون أي مبالغ إضافية مخفية.</li>
<li>السعر المؤكد لك عند الحجز لا يتغير، وأي تعديل لاحق يسري على الحجوزات الجديدة فقط. وسعر الاشتراك ثابت طوال مدته.</li>
<li>تُدفع رحلات الذهاب أو الذهاب والعودة نقدًا عند الركوب أو من رصيد المحفظة حسب الخيارات المتاحة في التطبيق.</li>
<li><b>الاشتراكات:</b> تُدفع بالبطاقة البنكية فقط عبر صفحة دفع آمنة لدى مزود الدفع، ولا تُقبل بالمحفظة أو نقدًا، ولا يُفعَّل الاشتراك إلا بعد تأكيد مزود الدفع لنجاح العملية. وإذا تم الدفع وتعذّر تفعيل الاشتراك (مثل تغيّر توفر المقاعد أثناء الدفع)، يُرد المبلغ كاملًا إلى البطاقة تلقائيًا.</li>
<li>تُنفَّذ معاملات الدفع عبر مزودي دفع مرخَّصين، ولا تحتفظ BeepGo ببيانات بطاقتك الكاملة.</li>
<li>في حال فشل الدفع أو رفضه، لا يثبت الحجز.</li>
<li><b>العروض وأكواد الخصم:</b> قد تُتيح BeepGo عروضًا أو أكوادًا ترويجية لمدة وشروط مُعلنة، وهي شخصية وغير قابلة للتحويل أو التحويل إلى نقد، ويجوز إيقافها مستقبلًا دون المساس بما استُخدم منها فعلًا.</li>
</ul>
<h4>تعديل الأسعار عند زيادة أسعار الوقود</h4>
<ul>
<li>إذا قررت الجهات الرسمية رفع أسعار المحروقات البترولية، يجوز لـ BeepGo تعديل أسعار الرحلات والاشتراكات بما يتناسب مع الزيادة الفعلية في تكلفة التشغيل، دون مبالغة فيها.</li>
<li>لا يسري التعديل على أي حجز مؤكد أو اشتراك مدفوع قبل تاريخ سريان السعر الجديد، ويبقى السعر ثابتًا حتى انتهاء مدة هذا الحجز أو الاشتراك.</li>
</ul>
<h3>6. الإلغاء والاسترداد</h3>
<h4>أولًا: الاشتراكات (الأسبوعي والشهري)</h4>
<ul>
<li>لا يمكن إلغاء رحلات الاشتراك بشكل منفرد، وتُحسب كل رحلة محجوزة من رصيد الاشتراك. ويُعدّ عدم الحضور إلى المحطة في الموعد، بعد انتظار المركبة 3 دقائق، رحلةً مستخدمة.</li>
<li>إذا ألغت BeepGo رحلة من رحلات الاشتراك أو أغلقت الخط أو تعذّر التشغيل، تُعاد الرحلة إلى رصيد اشتراكك.</li>
<li>في حالة رحلة تمت بشكل منقوص أو بخلل من جانب BeepGo: تعويض أو استرداد حسب الحالة وبما يقضي به القانون، بعد خصم عمولة بوابات الدفع الإلكتروني إن وُجدت.</li>
<li>يجوز لك في أي وقت طلب استرداد قيمة الرحلات غير المستخدمة من الاشتراك عبر التطبيق، محسوبة على الأساس الآتي: (المبلغ المدفوع) ناقص (عدد الرحلات المستخدمة مضروبًا في سعر الرحلة المفردة المعلن على الخط)، فإن كان الناتج صفرًا أو أقل فلا يُستحق استرداد، ويُخصم من المستحق عمولة بوابات الدفع الإلكتروني إن وُجدت. ويُراجع الطلب من خدمة العملاء ثم الحسابات، ويُرد المبلغ المعتمد إلى البطاقة التي دُفع بها الاشتراك، ويُنهى الاشتراك عند تنفيذ الاسترداد.</li>
</ul>
<h4>ثانيًا: رحلات الذهاب أو الذهاب والعودة</h4>
<ul>
<li><b>الإلغاء قبل موعد الرحلة بـ 3 ساعات أو أكثر:</b> استرداد كامل لقيمة الرحلة.</li>
<li><b>الإلغاء قبل موعد الرحلة بأقل من 3 ساعات وحتى ساعة واحدة:</b> استرداد جزئي بنسبة 50% من قيمة الرحلة.</li>
<li><b>الإلغاء قبل موعد الرحلة بأقل من ساعة واحدة:</b> لا استرداد.</li>
<li>لا استرداد في حالة عدم حضور الراكب إلى المحطة في الموعد، بعد انتظار المركبة 3 دقائق من الموعد المعلن.</li>
<li>يُحسب الاسترداد تلقائيًا عند الإلغاء من التطبيق، ويُعرض المبلغ المستحق قبل تأكيد الإلغاء. وفي حالة الذهاب والعودة يُحسب الاسترداد لكل رحلة حسب موعدها.</li>
<li>إذا كان الحجز بالدفع نقدًا عند الركوب، فلا يُستحق أي مبلغ عند الإلغاء لعدم سداد مبلغ مقدمًا.</li>
<li>في حالة إلغاء BeepGo للرحلة أو إغلاق الخط أو تعذّر التشغيل: استرداد كامل إلى المحفظة أو رحلة بديلة دون رسوم، باختيارك من خلال التطبيق.</li>
<li>تعويض أو استرداد حسب الحالة وبما يقضي به القانون، في حالة رحلة تمت بشكل منقوص أو بخلل من جانب BeepGo.</li>
</ul>
<h4>ثالثًا: شروط عامة</h4>
<ul>
<li><b>الرحلات المكتملة:</b> لا يُسترد ثمن الرحلة المكتملة في أي حال، سواء كانت رحلة ذهاب أو ذهاب وعودة أو ضمن اشتراك. ولا تُعدّ الرحلة التي تمت بشكل منقوص أو بخلل من جانب BeepGo رحلة مكتملة، ويسري عليها ما سبق.</li>
<li>يُرد المبلغ المستحق إلى وسيلة الدفع التي دُفع بها الحجز أو الاشتراك. فإذا كانت المحفظة، يُضاف الاسترداد الناتج عن إلغاء الراكب إليها فورًا دون أي خصم. وإذا كانت بطاقة دفع، يُرد المبلغ إليها خلال 7 أيام عمل من اعتماد الطلب بعد خصم عمولة بوابات الدفع الإلكتروني إن وُجدت، وقد يستغرق ظهوره في كشف الحساب البنكي مدة إضافية تتبع البنك.</li>
<li>تستقبل خدمة العملاء طلبات الإلغاء والاسترداد عبر التطبيق أو $supportEmail وتسجّلها وتحيلها إلى المراجعة المالية (الحسابات)، وتُبلغك بالنتيجة خلال يوم عمل واحد.</li>
<li>لا تُخلّ هذه الأحكام بأي حق مقرر لك بموجب القانون.</li>
</ul>
<h3>7. المواعيد والتأخير وتغيير الخطوط</h3>
<ul>
<li>المواعيد المعلنة تقريبية، وقد تتأثر بالمرور والطقس والظروف التشغيلية الطارئة. ونبذل عناية معقولة للتقيّد بها، ونُعلمك بأي تأخير كبير عبر التطبيق.</li>
<li>في حال عطل المركبة أو غياب السائق، نسعى إلى توفير مركبة وسائق بديلين في أقرب وقت ممكن.</li>
<li>قد تُعدّل BeepGo الخطوط أو المحطات أو المواعيد لأسباب تشغيلية، مع إشعارك مسبقًا قدر المستطاع، ولك الحق في الإلغاء والاسترداد إذا لم تناسبك التغييرات الجوهرية.</li>
<li>التزم بالحضور في محطة الركوب قبل الموعد المعلن بـ 10 دقائق، وتنتظر المركبة في المحطة 3 دقائق بعد الموعد كحد أقصى.</li>
</ul>
<h3>8. قواعد السلوك والسلامة والأمتعة</h3>
<ul>
<li>الالتزام باحترام السائق والركاب وفريق BeepGo، واتباع تعليمات السلامة وتعليمات السائق.</li>
<li>ربط حزام الأمان إن وُجد، ويُمنع التدخين والمواد المخدرة والكحول والأسلحة والمواد الخطرة والممنوعة داخل المركبة.</li>
<li>يُمنع اصطحاب الحيوانات داخل المركبة حرصًا على السلامة والصحة العامة، فيما عدا حيوانات الخدمة والإرشاد المرافقة لذوي الإعاقة.</li>
<li>يتحمّل الراكب تكلفة أي أضرار يُحدثها بالمركبة بخلاف الاستخدام العادي، بما في ذلك ما يُحدثه القاصرون المرافقون له.</li>
<li>الأمتعة المسموح بها هي الشخصية والمعقولة التي تتسع لها المركبة دون إزعاج الآخرين.</li>
<li><b>الطوارئ والحوادث:</b> في حالة الحادث أو الإصابة، يلتزم السائق بإخطار BeepGo فورًا واستدعاء الإسعاف عند اللزوم، ويُحرَّر محضر بالواقعة، وتتعاون BeepGo مع الراكب وشركة التأمين في إجراءات التعويض.</li>
<li><b>المفقودات:</b> تُسلَّم الأشياء المتروكة داخل المركبة إلى خدمة العملاء، ويجري حفظها لمدة 30 يومًا من تاريخ العثور عليها، وتُسلَّم لصاحبها بعد إثبات الملكية والشخصية.</li>
<li><b>إتاحة الخدمة لذوي الإعاقة:</b> تلتزم BeepGo بعدم التمييز وبتقديم تيسيرات معقولة لذوي الإعاقة وكبار السن في حدود إمكانات المركبة، ويُفضَّل إخطارنا عند الحجز لتوفير المقعد المناسب.</li>
<li>يجوز لـ BeepGo أو للسائق رفض الصعود أو إنهاء الرحلة عند السلوك المسيء أو التهديدي أو ما يهدد السلامة، دون استرداد عن هذه الرحلة.</li>
</ul>
<h3>9. المسؤولية</h3>
<ul>
<li>تلتزم BeepGo بتقديم الخدمة بالعناية المعقولة ووفق القانون، وتتحمل المسؤولية عن الأضرار المباشرة الناجمة عن تقصيرها أو تقصير من تعمل معهم من سائقين ومشغّلين.</li>
<li>لا تتحمل BeepGo التأخير أو الإلغاء الناجم عن ظروف خارجة عن إرادتها (المرور، الطقس، القرارات الرسمية، القوة القاهرة)، مع بذل الجهد المعقول لتقليل أثرها.</li>
<li>لا تتحمل BeepGo الأضرار غير المباشرة (مثل فوات موعد خارج الرحلة) إلا فيما يقضي به القانون.</li>
<li>المقتنيات الشخصية تبقى على مسؤولية مالكها، إلا إذا ثبت أن الفقد أو التلف نتج عن خطأ من BeepGo أو ممن تعمل معهم.</li>
<li>لا تحدّ هذه البنود من أي مسؤولية لا يجوز قانونًا استبعادها.</li>
</ul>
$_privacySectionAr
<h3>11. الملكية الفكرية والتعديل والإنهاء</h3>
<ul>
<li>التطبيقان والموقع والعلامة والشعار ملك لـ BeepGo، ولك ترخيص شخصي محدود لاستخدامها لأغراض الركوب فقط.</li>
<li><b>الاستخدام المقبول:</b> يُمنع إساءة استخدام المنصة، بما في ذلك محاولة اختراقها أو الهندسة العكسية أو استخدام برامج آلية للحجز أو إنشاء حسابات وهمية أو استخدام بيانات الغير، وتحتفظ BeepGo بحقها في إيقاف الحساب واتخاذ الإجراءات القانونية.</li>
<li>يجوز لـ BeepGo تعديل هذه الشروط، وتُعلن النسخة الجديدة عبر التطبيق مع تاريخ سريانها، وتُبلَّغ التعديلات الجوهرية قبل سريانها بـ 20 يومًا. ولا تسري التعديلات على حجوزات أو اشتراكات مدفوعة قبلها، ولك الحق في إغلاق حسابك والاسترداد وفق بند الإلغاء والاسترداد إذا لم توافق على التعديل.</li>
<li>يجوز لك إغلاق حسابك في أي وقت، وتسترد قيمة الرحلات غير المستخدمة من الاشتراك وفق طريقة الاحتساب المنصوص عليها في بند (6) الإلغاء والاسترداد. ولـ BeepGo إيقاف أي حساب مخالف للشروط مع إخطار صاحبه بالسبب.</li>
</ul>
<h3>12. القانون الواجب التطبيق والتواصل</h3>
<ul>
<li>تخضع هذه الشروط للقانون المصري وتُفسَّر وفقًا له.</li>
<li>نحرص على حل أي شكوى وديًا أولًا عبر خدمة العملاء، ونرد خلال يومَي عمل.</li>
<li>لا تُخلّ هذه الشروط بحقك المقرر بموجب قانون حماية المستهلك رقم 181 لسنة 2018، ولا بحقك في التقدم بشكوى إلى جهاز حماية المستهلك أو الجهات المختصة.</li>
<li><b>المحكمة المختصة:</b> تختص محاكم القاهرة بنظر أي نزاع لا يُحل وديًا، دون إخلال بحق المستهلك في اللجوء إلى محكمة موطنه متى أجاز القانون ذلك.</li>
$_contactAr
<li><b>تاريخ السريان:</b> 1 يناير 2027.</li>
<li><b>أحكام عامة:</b> تمثل هذه الشروط مع سياسة الخصوصية كامل الاتفاق بينك وبين BeepGo بشأن استخدام المنصة. وإذا بطل أو تعذّر تنفيذ أي بند، تبقى باقي البنود نافذة. ولا يُعدّ تسامح BeepGo في استعمال أي حق تنازلًا عنه. ولا يجوز لك التنازل عن حقوقك بموجب هذه الشروط دون موافقة كتابية. وتُعتبر سجلات المنصة الإلكترونية (الحجوزات والإشعارات والمراسلات) حجةً في الإثبات وفق قانون التوقيع الإلكتروني رقم 15 لسنة 2004، وتُعدّ الإخطارات عبر التطبيق أو الرقم/البريد المسجل لديك إخطارًا صحيحًا.</li>
</ul>
""";

  static String get _privacySectionAr => """
<h3>10. البيانات الشخصية</h3>
<ul>
<li><b>ما نجمعه:</b> الاسم، رقم الموبايل/واتساب، البريد الإلكتروني إن وُجد، محطات الركوب والنزول، بيانات الحجوزات والرحلات (بما فيها عدد الأطفال المرافقين وفئاتهم العمرية)، والموقع الجغرافي عند موافقتك عليه، وحالة الدفع (دون بيانات البطاقة الكاملة)، وبيانات تتبّع المركبة أثناء التشغيل.</li>
<li><b>لماذا نجمعه:</b> تأكيد الحجز، وتشغيل الرحلات، والتواصل معك، ودعم العملاء، ومعالجة المدفوعات، وتحسين الخطوط.</li>
<li><b>الموافقة:</b> نجمع بياناتك بموافقتك الصريحة ووفق قانون حماية البيانات الشخصية رقم 151 لسنة 2020، ويجوز سحبها في أي وقت. والرسائل الترويجية اختيارية ولا تؤثر على استخدام الخدمة.</li>
<li><b>من يطلع عليها:</b> السائق (الاسم ومحطة الركوب، ووجود طفل على الحجر، فقط لتشغيل الرحلة)، ومزودو الدفع، والشريك التقني الذي يشغّل النظام، والجهات الرسمية عند اللزوم القانوني. ولا نبيع بياناتك.</li>
<li><b>حقوقك:</b> الاطلاع على بياناتك وتصحيحها وطلب حذفها أو الاعتراض على معالجتها، عبر $supportEmail.</li>
<li><b>الحماية والاحتفاظ:</b> نطبّق إجراءات أمنية مناسبة، ونحتفظ بالبيانات للمدة اللازمة للخدمة وللالتزامات القانونية.</li>
<li><b>مسؤول حماية البيانات:</b> للتواصل بشأن بياناتك أو تقديم شكوى: $supportEmail، ولك الحق في التقدم بشكوى إلى مركز حماية البيانات الشخصية.</li>
<li><b>نقل البيانات خارج مصر:</b> لا تُنقل بياناتك خارج جمهورية مصر العربية إلا وفق الشروط والتراخيص المقررة في قانون حماية البيانات الشخصية رقم 151 لسنة 2020 ولائحته التنفيذية.</li>
<li><b>المدة:</b> نحتفظ ببيانات الحساب طوال سريانه ولمدة سنة بعد إغلاقه، وبالمستندات والفواتير المالية للمدة التي يوجبها القانون، ثم تُحذف أو يُزال ما يدل على هويتك.</li>
</ul>
""";

  static String get _termsHtmlEn => """
<p><b>BeepGo — Platform Terms &amp; Conditions</b><br/>Version 1.3 | Effective date: 1 January 2027. This is a translation; the Arabic version is the approved version and prevails in case of any conflict.</p>
<h3>1. Introduction and Definitions</h3>
<p>These Terms and Conditions govern your use of the BeepGo platform (the customer app, the driver app and the website www.beepgo.net), a digital platform for organising passenger transport on fixed routes. By using the platform or completing a booking, you confirm that you have read and agreed to these terms.</p>
<ul>
<li><b>The Company / BeepGo:</b> Beep Go Elsayed («بيبجو السيد»), a limited liability company established under Investment Law No. 72 of 2017, registered in the Commercial Register under No. 311111 – Cairo Investment Commercial Registry Office, unified commercial registration number \u206611111-0003-10530\u2069, with its head office at $_addressEn.</li>
<li><b>The Platform:</b> the customer app, the driver app, the website and the admin dashboard.</li>
<li><b>Customer / Passenger:</b> anyone who registers an account or books a trip.</li>
<li><b>Route:</b> a fixed path with announced pickup and drop-off stops and schedules.</li>
<li><b>Trip:</b> a single journey on a route (outbound or return).</li>
<li><b>Trip time:</b> the pickup time announced for the passenger's pickup stop, as shown in the app.</li>
<li><b>Subscription:</b> a prepaid bundle of trips (weekly 10 trips, monthly 44 trips, as announced in the app).</li>
<li><b>Wallet:</b> the customer's balance in the BeepGo app. It is credited with refunds and with compensation granted by customer service, cannot be topped up in the app, and is used to pay for one-way and round trips.</li>
</ul>
<h3>2. Acceptance of Terms and Eligibility</h3>
<ul>
<li>The account holder must be at least 18 years old and legally able to enter into a contract.</li>
<li><b>Children:</b> a child may ride with their guardian or an accompanying adult, under that adult's full responsibility, as follows: children under 2 ride on the companion's lap without a seat and free of charge (one child per adult); from 2 to under 12, a separate seat must be booked at the full trip price; from 12 and older, they are treated as adult passengers. Anyone under 16 may not ride alone without an accompanying adult.</li>
<li>When booking in the app, the customer states the number of children aged 2 to under 12 (with seats) and children under 2 (on a lap). The app does not accept a booking of children without a seat for an adult passenger, or more than one child under 2 per adult, and a booking is only completed once the customer confirms that no passenger under 16 will ride without an accompanying adult.</li>
<li>By tapping "Agree" or completing your first booking, you are deemed to accept these terms and the Privacy Policy.</li>
<li>These terms are provided in Arabic, which is the approved version in case of any conflict with any translation.</li>
<li>If you do not agree to these terms, please do not use the platform.</li>
</ul>
<h3>3. Account and Registration</h3>
<ul>
<li>You must provide accurate and up-to-date information (full name, mobile/WhatsApp number) and update it when it changes.</li>
<li>Your account is personal and may not be shared or transferred. You are responsible for all activity on it if you fail to keep your login details confidential.</li>
<li>BeepGo may suspend or close an account if incorrect information or misuse of the platform is proven, notifying you of the reason where possible.</li>
</ul>
<h3>4. Bookings, Trips and Subscriptions</h3>
<ul>
<li>BeepGo operates fixed routes with stops and schedules announced in the app.</li>
<li><b>Legal status:</b> BeepGo carries out land passenger transport using information technology under its commercial registration, and undertakes to register in the carriers' register, to obtain and renew operating licences from the Land Transport Regulatory Authority and the competent authorities, and to ensure its vehicles and drivers are licensed and meet legal requirements.</li>
<li><b>Insurance:</b> BeepGo ensures that vehicles operating its routes are covered by compulsory insurance and passenger insurance as required by law; insurance policy details are provided to passengers who request them when needed.</li>
<li>A booking is complete when a confirmation message appears in the app showing the route, pickup stop, time and price.</li>
<li>Trip types: weekly subscription (10 trips), monthly subscription (44 trips), one way, round trip.</li>
<li>Bookings and subscriptions are personal and may not be transferred to another person.</li>
<li>The right to ride is tied to a reserved seat in the vehicle; exceeding the approved capacity is not allowed.</li>
</ul>
<h3>5. Prices and Payment</h3>
<ul>
<li>Prices are shown in Egyptian pounds in the app before booking, including all taxes and fees, with no hidden extra charges.</li>
<li>The price confirmed to you at booking does not change; any later change applies to new bookings only. The subscription price is fixed for its full duration.</li>
<li>One-way and round trips are paid in cash at boarding or from the wallet balance, depending on the options available in the app.</li>
<li><b>Subscriptions:</b> are paid by bank card only, on the payment provider's secure payment page; the wallet and cash are not accepted, and a subscription is activated only after the payment provider confirms the payment. If the payment goes through but the subscription cannot be activated (for example, seat availability changed during payment), the full amount is refunded to the card automatically.</li>
<li>Payments are processed through licensed payment providers. BeepGo does not keep your full card details.</li>
<li>If a payment fails or is declined, the booking is not confirmed.</li>
<li><b>Offers and discount codes:</b> BeepGo may offer promotions or promo codes for an announced period and on announced terms. They are personal, cannot be transferred or exchanged for cash, and may be stopped in future without affecting what has already been used.</li>
</ul>
<h4>Price changes when fuel prices increase</h4>
<ul>
<li>If the authorities raise fuel prices, BeepGo may adjust trip and subscription prices in proportion to the actual increase in operating cost, without exaggeration.</li>
<li>The change does not apply to any confirmed booking or paid subscription made before the new price takes effect; that price stays fixed until the booking or subscription ends.</li>
</ul>
<h3>6. Cancellation and Refunds</h3>
<h4>First: Subscriptions (weekly and monthly)</h4>
<ul>
<li>Subscription rides cannot be cancelled one by one; every booked ride counts against the subscription balance. Not arriving at the stop on time, after the vehicle has waited 3 minutes, counts as a used ride.</li>
<li>If BeepGo cancels a subscription ride, closes the route or is unable to operate, the ride is returned to your subscription balance.</li>
<li>If a trip was incomplete or faulty on BeepGo's side: compensation or refund depending on the case and as required by law, after deducting electronic payment gateway fees, if any.</li>
<li>You may at any time ask, through the app, for a refund of the value of the unused subscription trips, calculated as: (amount paid) minus (number of trips used multiplied by the single-trip fare announced on the route). If the result is zero or less, no refund is due. Electronic payment gateway fees, if any, are deducted from the amount due. Customer service then finance review the request, the approved amount is refunded to the card the subscription was paid with, and the subscription ends once the refund is made.</li>
</ul>
<h4>Second: One-way or round trips</h4>
<ul>
<li><b>Cancelling 3 hours or more before the trip time:</b> full refund of the trip price.</li>
<li><b>Cancelling less than 3 hours and up to 1 hour before the trip time:</b> partial refund of 50% of the trip price.</li>
<li><b>Cancelling less than 1 hour before the trip time:</b> no refund.</li>
<li>No refund if the passenger does not arrive at the stop on time, after the vehicle has waited 3 minutes from the announced time.</li>
<li>The refund is calculated automatically when you cancel in the app, and the amount due is shown before you confirm. For a round trip, each leg is refunded according to its own trip time.</li>
<li>If the booking is paid in cash at boarding, nothing is due on cancellation because nothing was paid in advance.</li>
<li>If BeepGo cancels the trip, closes the route or is unable to operate: a full refund to your wallet or a replacement trip at no charge, at your choice in the app.</li>
<li>Compensation or refund depending on the case and as required by law, if a trip was incomplete or faulty on BeepGo's side.</li>
</ul>
<h4>Third: General conditions</h4>
<ul>
<li><b>Completed trips:</b> a completed trip is never refundable, whether it was a one-way trip, a round trip or part of a subscription. A trip that was incomplete or faulty on BeepGo's side does not count as completed, and the terms above apply to it.</li>
<li>Amounts due are returned to the payment method used for the booking or subscription. If that was the wallet, a refund from a passenger cancellation is added to it immediately with no deduction. If it was a payment card, the amount is returned to it within 7 working days of approval, after deducting electronic payment gateway fees, if any; your bank may take additional time to show it on your statement.</li>
<li>Customer service receives cancellation and refund requests through the app or $supportEmail, records them and forwards them to financial review (accounts), and informs you of the result within one working day.</li>
<li>These provisions do not affect any right you have under the law.</li>
</ul>
<h3>7. Schedules, Delays and Route Changes</h3>
<ul>
<li>Announced times are approximate and may be affected by traffic, weather and unexpected operating conditions. We take reasonable care to keep to them and notify you of any significant delay through the app.</li>
<li>If a vehicle breaks down or a driver is absent, we aim to provide a replacement vehicle and driver as soon as possible.</li>
<li>BeepGo may change routes, stops or schedules for operational reasons, notifying you in advance where possible. You may cancel and get a refund if material changes do not suit you.</li>
<li>Be at the pickup stop 10 minutes before the announced time; the vehicle waits at the stop for up to 3 minutes after that time.</li>
</ul>
<h3>8. Conduct, Safety and Luggage</h3>
<ul>
<li>Respect the driver, other passengers and the BeepGo team, and follow safety instructions and the driver's instructions.</li>
<li>Fasten your seat belt where available. Smoking, drugs, alcohol, weapons, and dangerous or prohibited materials are not allowed in the vehicle.</li>
<li>Animals are not allowed in the vehicle, for safety and public health, except service and guide animals accompanying people with disabilities.</li>
<li>Passengers bear the cost of any damage they cause to the vehicle beyond normal use, including damage caused by minors accompanying them.</li>
<li>Allowed luggage is personal and reasonable, fitting in the vehicle without disturbing others.</li>
<li><b>Emergencies and accidents:</b> in case of an accident or injury, the driver must notify BeepGo immediately and call an ambulance when needed; an official report is filed, and BeepGo cooperates with the passenger and the insurance company on compensation procedures.</li>
<li><b>Lost items:</b> items left in the vehicle are handed to customer service and kept for 30 days from the date they were found, and returned to their owner after proof of ownership and identity.</li>
<li><b>Accessibility:</b> BeepGo does not discriminate and provides reasonable accommodation for people with disabilities and older passengers within the vehicle's capabilities. Please let us know when booking so we can arrange a suitable seat.</li>
<li>BeepGo or the driver may refuse boarding or end the trip in case of abusive or threatening behaviour or anything that endangers safety, without a refund for that trip.</li>
</ul>
<h3>9. Liability</h3>
<ul>
<li>BeepGo provides the service with reasonable care and in accordance with the law, and is liable for direct damage resulting from its own failure or that of the drivers and operators it works with.</li>
<li>BeepGo is not liable for delays or cancellations caused by circumstances beyond its control (traffic, weather, official decisions, force majeure), while making reasonable efforts to reduce their impact.</li>
<li>BeepGo is not liable for indirect damage (such as missing an appointment outside the trip) except as required by law.</li>
<li>Personal belongings remain the owner's responsibility, unless loss or damage is proven to result from an error by BeepGo or those it works with.</li>
<li>These terms do not limit any liability that cannot legally be excluded.</li>
</ul>
$_privacySectionEn
<h3>11. Intellectual Property, Changes and Termination</h3>
<ul>
<li>The apps, the website, the trademark and the logo are owned by BeepGo. You have a limited personal licence to use them for riding purposes only.</li>
<li><b>Acceptable use:</b> misuse of the platform is prohibited, including attempts to hack or reverse-engineer it, using automated booking software, creating fake accounts or using other people's data. BeepGo reserves the right to suspend the account and take legal action.</li>
<li>BeepGo may amend these terms. The new version is announced in the app with its effective date, and material changes are notified 20 days before they take effect. Changes do not apply to bookings or subscriptions paid before them, and if you do not agree to a change you may close your account and get a refund under the Cancellation and Refunds section.</li>
<li>You may close your account at any time and recover the value of unused subscription trips using the calculation in section 6 (Cancellation and Refunds). BeepGo may suspend any account that breaches these terms, notifying its owner of the reason.</li>
</ul>
<h3>12. Governing Law and Contact</h3>
<ul>
<li>These terms are governed by and interpreted in accordance with Egyptian law.</li>
<li>We aim to resolve any complaint amicably first through customer service, and respond within two working days.</li>
<li>These terms do not affect your rights under Consumer Protection Law No. 181 of 2018, or your right to file a complaint with the Consumer Protection Agency or the competent authorities.</li>
<li><b>Competent court:</b> the courts of Cairo have jurisdiction over any dispute not settled amicably, without prejudice to the consumer's right to go to the court of their place of residence where the law allows.</li>
$_contactEn
<li><b>Effective date:</b> 1 January 2027.</li>
<li><b>General provisions:</b> these terms, together with the Privacy Policy, are the entire agreement between you and BeepGo on the use of the platform. If any provision is invalid or unenforceable, the remaining provisions stay in force. BeepGo's tolerance in exercising any right is not a waiver of it. You may not assign your rights under these terms without written consent. The platform's electronic records (bookings, notifications and correspondence) are admissible as evidence under Electronic Signature Law No. 15 of 2004, and notices sent through the app or to your registered number/email are valid notices.</li>
</ul>
""";

  static String get _privacySectionEn => """
<h3>10. Personal Data</h3>
<ul>
<li><b>What we collect:</b> name, mobile/WhatsApp number, email if provided, pickup and drop-off stops, booking and trip data (including the number and age groups of accompanying children), your location when you allow it, payment status (without full card details), and vehicle tracking data during operation.</li>
<li><b>Why we collect it:</b> to confirm bookings, operate trips, contact you, provide customer support, process payments and improve routes.</li>
<li><b>Consent:</b> we collect your data with your explicit consent and in accordance with Personal Data Protection Law No. 151 of 2020; you may withdraw consent at any time. Promotional messages are optional and do not affect your use of the service.</li>
<li><b>Who can see it:</b> the driver (your name, pickup stop and whether a child rides on a lap, only to operate the trip), payment providers, the technical partner that runs the system, and official authorities when legally required. We do not sell your data.</li>
<li><b>Your rights:</b> to access and correct your data, request its deletion or object to its processing, via $supportEmail.</li>
<li><b>Protection and retention:</b> we apply appropriate security measures and keep data for as long as needed for the service and for legal obligations.</li>
<li><b>Data protection officer:</b> to contact us about your data or file a complaint: $supportEmail. You also have the right to file a complaint with the Personal Data Protection Center.</li>
<li><b>Transfers outside Egypt:</b> your data is not transferred outside the Arab Republic of Egypt except under the conditions and licences set by Personal Data Protection Law No. 151 of 2020 and its executive regulations.</li>
<li><b>Retention period:</b> we keep account data while the account is active and for one year after it is closed, and financial documents and invoices for the period required by law; after that the data is deleted or anything identifying you is removed.</li>
</ul>
""";

  static String get _privacyHtmlAr => """
<p>تمثل هذه الصفحة البند 10 من شروط وأحكام استخدام منصة BeepGo (الإصدار 1.3).</p>
""" + _privacySectionAr;

  static String get _privacyHtmlEn => """
<p>This page is section 10 of the BeepGo Platform Terms &amp; Conditions (version 1.3). The Arabic version prevails in case of any conflict.</p>
""" + _privacySectionEn;

  Widget displayHtml(bool isRtl) {
    final String content = _activeTab == 0
        ? (isRtl ? _termsHtmlAr : _termsHtmlEn)
        : (isRtl ? _privacyHtmlAr : _privacyHtmlEn);

    return Column(
      children: [
        // Tab Selector
        Container(
          margin: EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
          padding: EdgeInsets.all(4.r),
          decoration: BoxDecoration(
            color: const Color(0xFFEEF1F6),
            borderRadius: BorderRadius.circular(12.r),
          ),
          child: Row(
            children: [
              Expanded(
                child: GestureDetector(
                  onTap: () => setState(() => _activeTab = 0),
                  child: Container(
                    padding: EdgeInsets.symmetric(vertical: 10.h),
                    decoration: BoxDecoration(
                      color: _activeTab == 0 ? Colors.white : Colors.transparent,
                      borderRadius: BorderRadius.circular(10.r),
                    ),
                    child: Text(
                      translation(context)?.termsAndConditions ?? "Terms & Conditions",
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13.sp,
                        fontWeight: FontWeight.bold,
                        color: _activeTab == 0 ? AppTheme.primary : AppTheme.normalGrey,
                      ),
                    ),
                  ),
                ),
              ),
              Expanded(
                child: GestureDetector(
                  onTap: () => setState(() => _activeTab = 1),
                  child: Container(
                    padding: EdgeInsets.symmetric(vertical: 10.h),
                    decoration: BoxDecoration(
                      color: _activeTab == 1 ? Colors.white : Colors.transparent,
                      borderRadius: BorderRadius.circular(10.r),
                    ),
                    child: Text(
                      translation(context)?.privacyPolicy ?? "Privacy Policy",
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13.sp,
                        fontWeight: FontWeight.bold,
                        color: _activeTab == 1 ? AppTheme.primary : AppTheme.normalGrey,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),

        // Policy Content Card
        Expanded(
          child: Container(
            margin: EdgeInsets.symmetric(horizontal: 16.w, vertical: 4.h),
            padding: EdgeInsets.all(16.r),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20.r),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.02),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
              border: Border.all(color: const Color(0xFFEFF2F6)),
            ),
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              child: Html(
                data: content,
                style: {
                  "body": Style(
                    fontSize: FontSize(14.sp),
                    color: AppTheme.darkNavy,
                    lineHeight: const LineHeight(1.5),
                  ),
                  "h1": Style(
                    color: AppTheme.primary,
                    fontWeight: FontWeight.bold,
                  ),
                  "h2": Style(
                    color: AppTheme.primary,
                    fontWeight: FontWeight.bold,
                  ),
                  "h3": Style(
                    color: AppTheme.primary,
                    fontWeight: FontWeight.bold,
                  ),
                },
              ),
            ),
          ),
        ),

        // Support Footer Link
        Padding(
          padding: EdgeInsets.symmetric(vertical: 16.h),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                isRtl ? "لديك أسئلة؟ " : "Have questions? ",
                style: TextStyle(fontSize: 13.sp, color: AppTheme.normalGrey),
              ),
              GestureDetector(
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const SupportHomeScreen(),
                    ),
                  );
                },
                child: Text(
                  isRtl ? "تواصل مع الدعم" : "Contact Support",
                  style: TextStyle(
                    fontSize: 13.sp,
                    color: AppTheme.primary,
                    fontWeight: FontWeight.bold,
                    decoration: TextDecoration.underline,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final titleText = _activeTab == 0
        ? (translation(context)?.termsAndConditions ?? 'Terms & Conditions')
        : (translation(context)?.privacyPolicy ?? 'Privacy Policy');

    return Scaffold(
      backgroundColor: AppTheme.backgroundColor,
      appBar: BeepGoAppHeader(
        title: titleText,
        showBackButton: true,
      ),
      body: displayHtml(isRtl),
    );
  }
}