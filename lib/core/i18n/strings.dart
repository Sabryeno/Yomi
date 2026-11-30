/// Minimal English / Arabic strings for Phase 0.
/// Replaced by full ARB-based localization in Phase 1.
class S {
  S(this.lang);
  final String lang;

  bool get ar => lang == 'ar';
  String _(String en, String arText) => ar ? arText : en;

  /// Inline bilingual text for screens: s.t('Save', 'حفظ').
  String t(String en, String arText) => ar ? arText : en;

  String get tabToday => _('Today', 'اليوم');
  String get tabPlan => _('Plan', 'الخطة');
  String get tabDeen => _('Deen', 'الدين');
  String get tabFamily => _('Family', 'العائلة');
  String get tabMoney => _('Money', 'المال');
  String get voice => _('Voice note', 'ملاحظة صوتية');

  String get welcome => _('Welcome to Yomi', 'أهلاً بيك في يومي');
  String get welcomeSub => _(
        'Set up your profile. Everything stays on this phone.',
        'جهّز ملفك. كل حاجة بتفضل على موبايلك.',
      );
  String get language => _('Language', 'اللغة');
  String get yourName => _('What should we call you?', 'نناديك بإيه؟');
  String get yourPeople => _('Your people', 'ناسك');
  String get yourPeopleSub => _(
        'Add the people you care for: family, parents, siblings. You can change this any time.',
        'ضيف الناس اللي بتهتم بيهم: العيلة والأهل والإخوات. تقدر تغيّرهم في أي وقت.',
      );
  String get addPerson => _('Add person', 'إضافة شخص');
  String get name => _('Name', 'الاسم');
  String get relation => _('Relation', 'صلة القرابة');
  String get city => _('City (optional)', 'المدينة (اختياري)');
  String get cancel => _('Cancel', 'إلغاء');
  String get add => _('Add', 'إضافة');
  String get start => _('Start using Yomi', 'ابدأ استخدام يومي');
  String get nameNeeded => _('Please enter your name', 'من فضلك اكتب اسمك');
  String get editSetup => _('Edit setup', 'تعديل الإعداد');
  String get phase0 => _('Phase 0 preview', 'نسخة تجريبية (المرحلة 0)');
  String get smsReader => _('Bank SMS reader', 'قارئ رسائل البنك');
  String get smsReaderSub => _(
        'Paste an ADCB message and check that Yomi reads the amount, merchant, card and time correctly.',
        'الصق رسالة من ADCB واتأكد إن يومي بيقرا المبلغ والتاجر والكارت والوقت صح.',
      );
  String get openLab => _('Open SMS parser lab', 'افتح معمل قراءة الرسائل');
  String get noPeople => _('No people added yet', 'لسه مضفتش حد');

  String greeting(String name, DateTime now) {
    final h = now.hour;
    if (ar) return h < 12 ? 'صباح الخير يا $name' : 'مساء الخير يا $name';
    if (h < 12) return 'Good morning, $name';
    if (h < 17) return 'Good afternoon, $name';
    return 'Good evening, $name';
  }
}
