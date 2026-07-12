import '../models/app_language.dart';
import '../models/expense_category.dart';
import '../models/payment_source.dart';
import '../models/period_filter.dart';
import '../services/locale_service.dart';

String _t(
  AppLanguage lang,
  String en,
  String te,
  String kn,
  String ta,
  String ml,
  String hi,
  String mr,
) {
  return switch (lang) {
    AppLanguage.english => en,
    AppLanguage.telugu => te,
    AppLanguage.kannada => kn,
    AppLanguage.tamil => ta,
    AppLanguage.malayalam => ml,
    AppLanguage.hindi => hi,
    AppLanguage.marathi => mr,
  };
}

class S {
  S(this.lang);

  final AppLanguage lang;

  static S get current => S(LocaleService.instance.language);

  // Navigation
  String get navHome => _t(lang, 'Home', 'హోమ్', 'ಹೋಮ್', 'முகப்பு', 'ഹോം', 'होम', 'होम');
  String get navAdd => _t(lang, 'Add', 'జోడించు', 'ಸೇರಿಸಿ', 'சேர்', 'ചേർക്കുക', 'जोड़ें', 'जोडा');
  String get navHistory => _t(lang, 'History', 'చరిత్ర', 'ಇತಿಹಾಸ', 'வரலாறு', 'ചരിത്രം', 'इतिहास', 'इतिहास');
  String get navStatistics =>
      _t(lang, 'Statistics', 'గణాంకాలు', 'ಅಂಕಿಅಂಶಗಳು', 'புள்ளிவிவரம்', 'സ്ഥിതിവിവരം', 'आंकड़े', 'आकडेवारी');
  String get navProfile => _t(lang, 'Profile', 'ప్రొఫైల్', 'ಪ್ರೊಫೈಲ್', 'சுயவிவரம்', 'പ്രൊഫൈൽ', 'प्रोफ़ाइल', 'प्रोफाइल');

  // Common
  String get cancel => _t(lang, 'Cancel', 'రద్దు', 'ರದ್ದು', 'ரத்து', 'റദ്ദാക്കുക', 'रद्द', 'रद्द');
  String get save => _t(lang, 'Save', 'సేవ్', 'ಉಳಿಸಿ', 'சேமி', 'സേവ്', 'सेव', 'जतन');
  String get ok => _t(lang, 'OK', 'సరే', 'ಸರಿ', 'சரி', 'ശരി', 'ठीक', 'ठीक');
  String get enabled => _t(lang, 'Enabled', 'ఎనేబుల్', 'ಸಕ್ರಿಯ', 'இயக்கப்பட்டது', 'പ്രവർത്തിക്കുന്നു', 'सक्षम', 'सक्षम');
  String get notEnabled =>
      _t(lang, 'Not enabled', 'ఎనేబుల్ కాదు', 'ಸಕ್ರಿಯವಾಗಿಲ್ಲ', 'இயக்கப்படவில்லை', 'പ്രവർത്തിക്കുന്നില്ല', 'सक्षम नहीं', 'सक्षम नाही');
  String get light => _t(lang, 'Light', 'లైట్', 'ಲೈಟ್', 'ஒளி', 'ലൈറ്റ്', 'लाइट', 'लाइट');
  String get dark => _t(lang, 'Dark', 'డార్క్', 'ಡಾರ್ಕ್', 'இருள்', 'ഡാർക്ക്', 'डार्क', 'डार्क');
  String get system => _t(lang, 'System', 'సిస్టమ్', 'ಸಿಸ್ಟಮ್', 'கணினி', 'സിസ്റ്റം', 'सिस्टम', 'सिस्टम');
  String get appearance => _t(lang, 'Appearance', 'రూపం', 'ದೃಶ್ಯ', 'தோற்றம்', 'ദൃശ്യം', 'दिखावट', 'देखाव');
  String get loading => _t(lang, 'Loading...', 'లోడ్ అవుతోంది...', 'ಲೋಡ್ ಆಗುತ್ತಿದೆ...', 'ஏற்றுகிறது...', 'ലോഡ് ചെയ്യുന്നു...', 'लोड हो रहा है...', 'लोड होत आहे...');
  String get close => _t(lang, 'Close', 'మూసివేయి', 'ಮುಚ್ಚಿ', 'மூடு', 'അടയ്ക്കുക', 'बंद', 'बंद');
  String get delete => _t(lang, 'Delete', 'తొలగించు', 'ಅಳಿಸಿ', 'நீக்கு', 'ഇല്ലാതാക്കുക', 'हटाएं', 'हटवा');

  // Home / summary
  String get spent => _t(lang, 'Spent', 'ఖర్చు', 'ಖರ್ಚು', 'செலவு', 'ചെലവ്', 'खर्च', 'खर्च');
  String get received =>
      _t(lang, 'Received', 'అందిన', 'ಸ್ವೀಕರಿಸಿದ', 'பெறப்பட்ட', 'ലഭിച്ച', 'प्राप्त', 'प्राप्त');
  String get count => _t(lang, 'Count', 'లెక్క', 'ಎಣಿಕೆ', 'எண்ணிக்கை', 'എണ്ണം', 'गिनती', 'मोजणी');
  String get expenseCategories =>
      _t(lang, 'Expense Categories', 'ఖర్చు వర్గాలు', 'ಖರ್ಚು ವರ್ಗಗಳು', 'செலவு வகைகள்', 'ചെലവ് വിഭാഗങ്ങൾ', 'खर्च श्रेणियाँ', 'खर्च श्रेणी');
  String highestSpending(String category) => _t(
        lang,
        'Highest spending: $category',
        'అత్యధిక ఖర్చు: $category',
        'ಅತ್ಯಧಿಕ ಖರ್ಚು: $category',
        'அதிக செலவு: $category',
        'ഏറ്റവും കൂടുതൽ ചെലവ്: $category',
        'सबसे अधिक खर्च: $category',
        'सर्वाधिक खर्च: $category',
      );
  String get byPaymentSource =>
      _t(lang, 'By Payment Source', 'చెల్లింపు మూలం', 'ಪಾವತಿ ಮೂಲ', 'கட்டண மூலம்', 'പേയ്മെന്റ് ഉറവിടം', 'भुगतान स्रोत', 'पेमेंट स्रोत');
  String get sourceBreakdown =>
      _t(lang, 'Source Breakdown', 'మూల విభజన', 'ಮೂಲ ವಿಭಜನೆ', 'மூல பிரிவு', 'ഉറവിട വിഭജനം', 'स्रोत विवरण', 'स्रोत विभाजन');
  String get comingSoon => _t(lang, 'Coming Soon', 'త్వరలో', 'ಶೀಘ್ರದಲ್ಲೇ', 'விரைவில்', 'ഉടൻ', 'जल्द आ रहा है', 'लवकरच');
  String get upcomingFeaturesTitle =>
      _t(lang, 'Upcoming features we are working on:', 'మేము పని చేస్తున్న ఫీచర్లు:', 'ನಾವು ಕೆಲಸ ಮಾಡುತ್ತಿರುವ ವೈಶಿಷ್ಟ್ಯಗಳು:', 'நாங்கள் வேலை செய்யும் அம்சங்கள்:', 'ഞങ്ങൾ പ്രവർത്തിക്കുന്ന ഫീച്ചറുകൾ:', 'हम जिन सुविधाओं पर काम कर रहे हैं:', 'आम्ही ज्या वैशिष्ट्यांवर काम करत आहोत:');
  String get spentLegend => spent;
  String get receivedLegend => _t(lang, 'Received', 'అందిన', 'ಸ್ವೀಕರಿಸಿದ', 'பெறப்பட்ட', 'ലഭിച്ച', 'प्राप्त', 'प्राप्त');
  String get noCategorySpending =>
      _t(lang, 'No category spending yet', 'ఇంకా వర్గ ఖర్చు లేదు', 'ಇನ್ನೂ ವರ್ಗ ಖರ್ಚು ಇಲ್ಲ', 'இன்னும் வகை செலவு இல்லை', 'ഇതുവരെ വിഭാഗ ചെലവ് ഇല്ല', 'अभी कोई श्रेणी खर्च नहीं', 'अद्याप श्रेणी खर्च नाही');
  String get noSourceData =>
      _t(lang, 'No source data for this period', 'ఈ కాలానికి మూల డేటా లేదు', 'ಈ ಅವಧಿಗೆ ಮೂಲ ಡೇಟಾ ಇಲ್ಲ', 'இந்த காலத்திற்கு தரவு இல்லை', 'ഈ കാലയളവിൽ ഡാറ്റ ഇല്ല', 'इस अवधि के लिए कोई डेटा नहीं', 'या कालावधीसाठी डेटा नाही');

  String get howItWorks => _t(lang, 'How It Works', 'ఎలా పని చేస్తుంది', 'ಹೇಗೆ ಕೆಲಸ ಮಾಡುತ್ತದೆ', 'எப்படி வேலை செய்கிறது', 'എങ്ങനെ പ്രവർത്തിക്കുന്നു', 'यह कैसे काम करता है', 'हे कसे काम करते');
  String get privacySecurity =>
      _t(lang, 'Privacy & Security', 'గోప్యత & భద్రత', 'ಗೌಪ್ಯತೆ & ಭದ್ರತೆ', 'தனியுரிமை & பாதுகாப்பு', 'സ്വകാര്യത & സുരക്ഷ', 'गोपनीयता और सुरक्षा', 'गोपनीयता आणि सुरक्षा');

  String get notificationAccessBanner => _t(
        lang,
        'Enable notification access to track transactions automatically.',
        'లావాదేవీలను స్వయంచాలకంగా ట్రాక్ చేయడానికి నోటిఫికేషన్ యాక్సెస్ ఇవ్వండి.',
        'ವಹಿವಾಟುಗಳನ್ನು ಸ್ವಯಂಚಾಲಿತವಾಗಿ ಟ್ರ್ಯಾಕ್ ಮಾಡಲು ಅಧಿಸೂಚನೆ ಪ್ರವೇಶ ಸಕ್ರಿಯಗೊಳಿಸಿ.',
        'பரிவர்த்தனைகளை தானாக கண்காணிக்க அறிவிப்பு அணுகலை இயக்கவும்.',
        'ഇടപാടുകൾ സ്വയമേവ ട്രാക്ക് ചെയ്യാൻ അറിയിപ്പ് ആക്സസ് പ്രവർത്തിപ്പിക്കുക.',
        'लेनदेन स्वचालित रूप से ट्रैक करने के लिए सूचना एक्सेस सक्षम करें.',
        'व्यवहार स्वयंचलितपणे ट्रॅक करण्यासाठी सूचना प्रवेश सक्षम करा.',
      );
  String get openSettings => _t(lang, 'Open Settings', 'సెట్టింగ్స్ తెరవండి', 'ಸೆಟ್ಟಿಂಗ್ಸ್ ತೆರೆಯಿರಿ', 'அமைப்புகளை திற', 'സെറ്റിംഗ്സ് തുറക്കുക', 'सेटिंग्स खोलें', 'सेटिंग्ज उघडा');

  // Period filters
  String periodShort(PeriodFilter f) => switch (f) {
        PeriodFilter.today => _t(lang, 'Today', 'ఈరోజు', 'ಇಂದು', 'இன்று', 'ഇന്ന്', 'आज', 'आज'),
        PeriodFilter.week => _t(lang, 'Week', 'వారం', 'ವಾರ', 'வாரம்', 'ആഴ്ച', 'सप्ताह', 'आठवडा'),
        PeriodFilter.month => _t(lang, 'Month', 'నెల', 'ತಿಂಗಳು', 'மாதம்', 'മാസം', 'महीना', 'महिना'),
        PeriodFilter.quarter => _t(lang, 'Quarter', 'క్వార్టర్', 'ತ್ರೈಮಾಸಿಕ', 'காலாண்டு', 'ത്രൈമാസം', 'तिमाही', 'तिमाही'),
        PeriodFilter.year => _t(lang, 'Year', 'సంవత్సరం', 'ವರ್ಷ', 'ஆண்டு', 'വർഷം', 'वर्ष', 'वर्ष'),
      };

  String periodLabel(PeriodFilter f) => switch (f) {
        PeriodFilter.today => periodShort(f),
        PeriodFilter.week => _t(lang, 'This Week', 'ఈ వారం', 'ಈ ವಾರ', 'இந்த வாரம்', 'ഈ ആഴ്ച', 'इस सप्ताह', 'या आठवड्यात'),
        PeriodFilter.month => _t(lang, 'This Month', 'ఈ నెల', 'ಈ ತಿಂಗಳು', 'இந்த மாதம்', 'ഈ മാസം', 'इस महीने', 'या महिन्यात'),
        PeriodFilter.quarter => _t(lang, 'This Quarter', 'ఈ క్వార్టర్', 'ಈ ತ್ರೈಮಾಸಿಕ', 'இந்த காலாண்டு', 'ഈ ത്രൈമാസം', 'इस तिमाही', 'या तिमाहीत'),
        PeriodFilter.year => _t(lang, 'This Year', 'ఈ సంవత్సరం', 'ಈ ವರ್ಷ', 'இந்த ஆண்டு', 'ഈ വർഷം', 'इस वर्ष', 'या वर्षी'),
      };

  String trendLabel(PeriodFilter f) => _t(
        lang,
        '${periodLabel(f)} trend',
        '${periodLabel(f)} ట్రెండ్',
        '${periodLabel(f)} ಪ್ರವೃತ್ತಿ',
        '${periodLabel(f)} போக்கு',
        '${periodLabel(f)} പ്രവണത',
        '${periodLabel(f)} रुझान',
        '${periodLabel(f)} कल',
      );

  // Add transaction
  String get addManualTransaction =>
      _t(lang, 'Add Manual Transaction', 'మాన్యువల్ లావాదేవీ జోడించండి', 'ಮ್ಯಾನುಯಲ್ ವಹಿವಾಟು ಸೇರಿಸಿ', 'கைமுறை பரிவர்த்தனை', 'മാനുവൽ ഇടപാട്', 'मैन्युअल लेनदेन जोड़ें', 'मॅन्युअल व्यवहार जोडा');
  String get amount => _t(lang, 'Amount', 'మొత్తం', 'ಮೊತ್ತ', 'தொகை', 'തുക', 'राशि', 'रक्कम');
  String get paymentSource => _t(lang, 'Payment Source', 'చెల్లింపు మూలం', 'ಪಾವತಿ ಮೂಲ', 'கட்டண மூலம்', 'പേയ്മെന്റ് ഉറവിടം', 'भुगतान स्रोत', 'पेमेंट स्रोत');
  String get category => _t(lang, 'Category', 'వర్గం', 'ವರ್ಗ', 'வகை', 'വിഭാഗം', 'श्रेणी', 'श्रेणी');
  String get date => _t(lang, 'Date', 'తేదీ', 'ದಿನಾಂಕ', 'தேதி', 'തീയതി', 'तारीख', 'तारीख');
  String get merchantOptional =>
      _t(lang, 'Merchant / Payee', 'వ్యాపారి / గ్రహీత', 'ವ್ಯಾಪಾರಿ / ಪಾವತಿದಾರ', 'வணிகர் / பெறுநர்', 'വ്യാപാരി / получатель', 'विक्रेता / प्राप्तकर्ता', 'व्यापारी / प्राप्तकर्ता');
  String get noteOptional => _t(lang, 'Note', 'గమనిక', 'ಟಿಪ್ಪಣಿ', 'குறிப்பு', 'കുറിപ്പ്', 'नोट', 'टीप');
  String get saveTransaction =>
      _t(lang, 'Save Transaction', 'లావాదేవీ సేవ్', 'ವಹಿವಾಟು ಉಳಿಸಿ', 'பரிவர்த்தனை சேமி', 'ഇടപാട് സേവ്', 'लेनदेन सेव करें', 'व्यवहार जतन करा');
  String get enterValidAmount =>
      _t(lang, 'Enter a valid amount', 'చెల్లుబాటు అయ్యే మొత్తం ఇవ్వండి', 'ಮಾನ್ಯ ಮೊತ್ತ ನಮೂದಿಸಿ', 'செல்லுபடியான தொகை உள்ளிடவும்', 'സാധുവായ തുക നൽകുക', 'मान्य राशि दर्ज करें', 'वैध रक्कम प्रविष्ट करा');
  String get transactionAdded =>
      _t(lang, 'Transaction added to RupeeRadar', 'RupeeRadarకు జోడించబడింది', 'RupeeRadarಗೆ ಸೇರಿಸಲಾಗಿದೆ', 'RupeeRadar-ல் சேர்க்கப்பட்டது', 'RupeeRadar-ൽ ചേർത്തു', 'RupeeRadar में जोड़ा गया', 'RupeeRadar मध्ये जोडले');

  // Profile
  String get yourName => _t(lang, 'Your Name', 'మీ పేరు', 'ನಿಮ್ಮ ಹೆಸರು', 'உங்கள் பெயர்', 'നിങ്ങളുടെ പേര്', 'आपका नाम', 'तुमचे नाव');
  String get email => _t(lang, 'Email', 'ఇమెయిల్', 'ಇಮೇಲ್', 'மின்னஞ்சல்', 'ഇമെയിൽ', 'ईमेल', 'ईमेल');
  String get dateOfBirth => _t(lang, 'Date of Birth', 'పుట్టిన తేదీ', 'ಜನ್ಮ ದಿನಾಂಕ', 'பிறந்த தேதி', 'ജനന തീയതി', 'जन्म तिथि', 'जन्मतारीख');
  String get notSet => _t(lang, 'Not set', 'సెట్ చేయలేదు', 'ಹೊಂದಿಸಿಲ್ಲ', 'அமைக்கப்படவில்லை', 'സജ്ജമാക്കിയിട്ടില്ല', 'सेट नहीं', 'सेट नाही');
  String get saveProfile => _t(lang, 'Save Profile', 'ప్రొఫైల్ సేవ్', 'ಪ್ರೊಫೈಲ್ ಉಳಿಸಿ', 'சுயவிவரம் சேமி', 'പ്രൊഫൈൽ സേവ്', 'प्रोफ़ाइल सेव', 'प्रोफाइल जतन');
  String get profileUpdated =>
      _t(lang, 'Profile updated', 'ప్రొఫైల్ నవీకరించబడింది', 'ಪ್ರೊಫೈಲ್ ನವೀಕರಿಸಲಾಗಿದೆ', 'சுயவிவரம் புதுப்பிக்கப்பட்டது', 'പ്രൊഫൈൽ അപ്ഡേറ്റ്', 'प्रोफ़ाइल अपडेट', 'प्रोफाइल अपडेट');
  String get trackingSince => _t(lang, 'Tracking Since', 'ట్రాకింగ్ ప్రారంభం', 'ಟ್ರ್ಯಾಕಿಂಗ್ ಪ್ರಾರಂಭ', 'கண்காணிப்பு தொடக்கம்', 'ട്രാക്കിംഗ് ആരംഭം', 'ट्रैकिंग शुरू', 'ट्रॅकिंग सुरू');
  String get totalTransactions =>
      _t(lang, 'Total Transactions', 'మొత్తం లావాదేవీలు', 'ಒಟ್ಟು ವಹಿವಾಟುಗಳು', 'மொத்த பரிவர்த்தனைகள்', 'ആകെ ഇടപാടുകൾ', 'कुल लेनदेन', 'एकूण व्यवहार');
  String trackedCount(int n) => _t(lang, '$n tracked', '$n ట్రాక్', '$n ಟ್ರ್ಯಾಕ್', '$n கண்காணிப்பு', '$n ട്രാക്ക്', '$n ट्रैक', '$n ट्रॅक');
  String get notificationAccess =>
      _t(lang, 'Notification Access', 'నోటిఫికేషన్ యాక్సెస్', 'ಅಧಿಸೂಚನೆ ಪ್ರವೇಶ', 'அறிவிப்பு அணுகல்', 'അറിയിപ്പ് ആക്സസ്', 'सूचना एक्सेस', 'सूचना प्रवेश');
  String get paymentAppReminder => _t(
        lang,
        'Payment App Reminder',
        'పేమెంట్ యాప్ రిమైండర్',
        'ಪಾವತಿ ಆ್ಯಪ್ ಜ್ಞಾಪನೆ',
        'பேமெண்ட் ஆப் நினைவூட்டல்',
        'പേയ്മെന്റ് ആപ്പ് റിമൈൻഡർ',
        'पेमेंट ऐप रिमाइंडर',
        'पेमेंट अॅप रिमाइंडर',
      );
  String get paymentAppReminderEnabled => _t(
        lang,
        'Enabled — reminds after 30s in payment apps',
        'ఎనేబుల్ — 30s తర్వాత గుర్తు',
        'ಸಕ್ರಿಯ — 30s ನಂತರ ಜ್ಞಾಪಿಸುತ್ತದೆ',
        'இயக்கப்பட்டது — 30s க்குப் பிறகு',
        'പ്രവർത്തിക്കുന്നു — 30s ക후ി',
        'सक्षम — 30s बाद याद दिलाता है',
        'सक्षम — 30s नंतर',
      );
  String get paymentAppReminderDisabled => _t(
        lang,
        'Not enabled — tap to allow usage access',
        'ఎనేబుల్ కాదు — యాక్సెస్ ఇవ్వండి',
        'ಸಕ್ರಿಯವಾಗಿಲ್ಲ — ಪ್ರವೇಶ ನೀಡಿ',
        'இயக்கப்படவில்லை — அணுகல் அனுமதி',
        'പ്രവർത്തിക്കുന്നില്ല — ആക്സസ് അനുവദിക്കുക',
        'सक्षम नहीं — एक्सेस दें',
        'सक्षम नाही — प्रवेश द्या',
      );
  String get language => _t(lang, 'Language', 'భాష', 'ಭಾಷೆ', 'மொழி', 'ഭാഷ', 'भाषा', 'भाषा');
  String get selectLanguage =>
      _t(lang, 'Select Language', 'భాష ఎంచుకోండి', 'ಭಾಷೆ ಆಯ್ಕೆ', 'மொழி தேர்ந்தெடு', 'ഭാഷ തിരഞ്ഞെടുക്കുക', 'भाषा चुनें', 'भाषा निवडा');
  String languageSetTo(String name) => _t(
        lang,
        'Language set to $name',
        'భాష $nameకు సెట్',
        'ಭಾಷೆ $name',
        'மொழி $name',
        'ഭാഷ $name',
        'भाषा $name',
        'भाषा $name',
      );
  String get editProfile =>
      _t(lang, 'Edit Profile', 'ప్రొఫైల్ సవరించు', 'ಪ್ರೊಫೈಲ್ ಸಂಪಾದಿಸಿ', 'சுயவிவரம் திருத்து', 'പ്രൊഫൈൽ എഡിറ്റ്', 'प्रोफ़ाइल संपादित', 'प्रोफाइल संपादा');
  String get appLock => _t(lang, 'App Lock', 'యాప్ లాక్', 'ಆ್ಯಪ್ ಲಾಕ್', 'ஆப் பூட்டு', 'ആപ്പ് ലോക്ക്', 'ऐप लॉक', 'अॅप लॉक');
  String get appLockSubtitle =>
      _t(lang, 'Require PIN or fingerprint to open', 'తెరవడానికి PIN/వేలిముద్ర', 'ತೆರೆಯಲು PIN/ಬೆರಳಚ್ಚು', 'திறக்க PIN/கைரேகை', 'തുറക്കാൻ PIN/വിരലടയാളം', 'खोलने के लिए PIN/फिंगरप्रिंट', 'उघडण्यासाठी PIN/फिंगरप्रिंट');
  String get changePin => _t(lang, 'Change PIN', 'PIN మార్చు', 'PIN ಬದಲಾಯಿಸಿ', 'PIN மாற்று', 'PIN മാറ്റുക', 'PIN बदलें', 'PIN बदला');
  String get useFingerprint =>
      _t(lang, 'Use Fingerprint', 'వేలిముద్ర', 'ಬೆರಳಚ್ಚು', 'கைரேகை', 'വിരലടയാളം', 'फिंगरप्रिंट', 'फिंगरप्रिंट');
  String get fingerprintSubtitle =>
      _t(lang, 'Unlock with biometric when available', 'బయోమెట్రిక్‌తో అన్‌లాక్', 'ಬಯೋಮೆಟ್ರಿಕ್‌ನಿಂದ ಅನ್‌ಲಾಕ್', 'பயோமெட்ரிக் திறப்பு', 'ബയോമെട്രിക് അൺലോക്ക്', 'बायोमेट्रिक से अनलॉक', 'बायोमेट्रिक अनलॉक');
  String bornOn(String d) => _t(lang, 'Born $d', 'పుట్టిన $d', 'ಜನ್ಮ $d', 'பிறந்த $d', 'ജനനം $d', 'जन्म $d', 'जन्म $d');
  String get profileFooter => _t(
        lang,
        'RupeeRadar tracks only transactions after app installation. Duplicate SMS and notification entries are merged automatically.',
        'RupeeRadar ఇన్‌స్టాల్ తర్వాత లావాదేవీలను మాత్రమే ట్రాక్ చేస్తుంది. డुplicate ఎంట్రీలు విలీనం.',
        'RupeeRadar ಸ್ಥಾಪನೆಯ ನಂತರ ವಹಿವಾಟುಗಳನ್ನು ಟ್ರ್ಯಾಕ್ ಮಾಡುತ್ತದೆ.',
        'RupeeRadar நிறுவலுக்குப் பிறகு பரிவர்த்தனைகளை கண்காணிக்கிறது.',
        'RupeeRadar ഇൻസ്റ്റാൾ ചെയ്തതിന് ശേഷം ഇടപാടുകൾ ട്രാക്ക് ചെയ്യുന്നു.',
        'RupeeRadar केवल इंstallation के बाद लेनदेन ट्रैक करता है।',
        'RupeeRadar फक्त इंstallation नंतर व्यवहार ट्रॅक करते.',
      );

  // Statistics
  String get noDataPeriod =>
      _t(lang, 'No data for selected period', 'ఈ కాలానికి డేటా లేదు', 'ಈ ಅವಧಿಗೆ ಡೇಟಾ ಇಲ್ಲ', 'இந்த காலத்திற்கு தரவு இல்லை', 'ഈ കാലയളവിൽ ഡാറ്റ ഇല്ല', 'इस अवधि के लिए कोई डेटा नहीं', 'या कालावधीसाठी डेटा नाही');
  String get categoryBudgetThresholds => _t(
        lang,
        'Category Budget Thresholds',
        'వర్గ బడ్జెట్',
        'ವರ್ಗ ಬಜೆಟ್',
        'வகை பட்ஜெட்',
        'വിഭാഗ ബജറ്റ്',
        'श्रेणी बजट',
        'श्रेणी बजेट',
      );
  String get addBudget => _t(lang, 'Add', 'జోడించు', 'ಸೇರಿಸಿ', 'சேர்', 'ചേർക്കുക', 'जोड़ें', 'जोडा');
  String get noPreviousCompareWeek => _t(
        lang,
        'There is no previous week transaction to compare. This will be tracked from now.',
        'గత వారం లావాదేవీలు లేవు. ఇప్పటి నుండి ట్రాక్.',
        'ಕಳೆದ ವಾರದ ವಹಿವಾಟುಗಳಿಲ್ಲ.',
        'கடந்த வார பரிவர்த்தனை இல்லை.',
        'കഴിഞ്ഞ ആഴ്ച ഇടപാടുകൾ ഇല്ല.',
        'पिछले सप्ताह की तुलना नहीं।',
        'मागील आठवड्याची तुलना नाही.',
      );
  String get noPreviousCompareMonth => _t(
        lang,
        'There is no previous month transaction to compare. This will be tracked from now.',
        'గత నెల లావాదేవీలు లేవు.',
        'ಕಳೆದ ತಿಂಗಳ ವಹಿವಾಟುಗಳಿಲ್ಲ.',
        'கடந்த மாத பரிவர்த்தனை இல்லை.',
        'കഴിഞ്ഞ മാസം ഇടപാടുകൾ ഇല്ല.',
        'पिछले महीने की तुलना नहीं।',
        'मागील महिन्याची तुलना नाही.',
      );
  String get recurringPayments =>
      _t(lang, 'Recurring Payments', 'పునరావృత చెల్లింపులు', 'ಪುನರಾವರ್ತಿತ ಪಾವತಿಗಳು', 'திரும்பும் கட்டணங்கள்', 'ആവർത്തന പേയ്മെന്റുകൾ', 'आवर्ती भुगतान', 'आवर्ती पेमेंट');
  String paymentsCount(int n) => _t(lang, '$n payments', '$n చెల్లింపులు', '$n ಪಾವತಿಗಳು', '$n கட்டணங்கள்', '$n പേയ്മെന്റുകൾ', '$n भुगतान', '$n पेमेंट');

  // History
  String get selectTransactions =>
      _t(lang, 'Select', 'ఎంచుకోండి', 'ಆಯ್ಕೆ', 'தேர்ந்தெடு', 'തിരഞ്ഞെടുക്കുക', 'चुनें', 'निवडा');
  String get selectAll => _t(lang, 'Select all', 'అన్నీ', 'ಎಲ್ಲಾ', 'அனைத்தும்', 'എല്ലാം', 'सभी', 'सर्व');
  String get deselectAll => _t(lang, 'Deselect all', 'రద్దు', 'ರದ್ದು', 'ரத்து', 'റദ്ദാക്കുക', 'हटाएं', 'रद्द');
  String get deleteSelected =>
      _t(lang, 'Delete selected', 'తొలగించు', 'ಅಳಿಸಿ', 'நீக்கு', 'ഇല്ലാതാക്കുക', 'हटाएं', 'हटवा');
  String get noTransactions =>
      _t(lang, 'No transactions for this filter', 'ఈ ఫిల్టర్‌కు లావాదేవీలు లేవు', 'ಈ ಫಿಲ್ಟರ್‌ಗೆ ವಹಿವಾಟುಗಳಿಲ್ಲ', 'இந்த வடிகட்டிக்கு பரிவர்த்தனை இல்லை', 'ഈ ഫിൽറ്ററിന് ഇടപാടുകൾ ഇല്ല', 'इस फ़िल्टर के लिए कोई लेनदेन नहीं', 'या फिल्टरसाठी व्यवहार नाहीत');

  // Categories
  String categoryLabel(ExpenseCategory c) => switch (c) {
        ExpenseCategory.food => _t(lang, 'Food', 'ఆహారం', 'ಆಹಾರ', 'உணவு', 'ഭക്ഷണം', 'भोजन', 'अन्न'),
        ExpenseCategory.shopping => _t(lang, 'Shopping', 'షాపింగ్', 'ಶಾಪಿಂಗ್', 'ஷாப்பிங்', 'ഷോപ്പിംഗ്', 'खरीदारी', 'खरेदी'),
        ExpenseCategory.grocery => _t(lang, 'Grocery', 'కిరాణా', 'ಕಿರಾಣಿ', 'மளிகை', 'പലചരക്ക്', 'किराना', 'किराणा'),
        ExpenseCategory.transport => _t(lang, 'Transport', 'రవాణా', 'ಸಾರಿಗೆ', 'போக்குவரத்து', 'ഗതാഗതം', 'परिवहन', 'वाहतूक'),
        ExpenseCategory.bills => _t(lang, 'Bills', 'బిల్లులు', 'ಬಿಲ್ಲುಗಳು', 'பில்கள்', 'ബില്ലുകൾ', 'बिल', 'बिले'),
        ExpenseCategory.entertainment =>
            _t(lang, 'Entertainment', 'వినోదం', 'ಮನರಂಜನೆ', 'பொழுதுபோக்கு', 'വിനോദം', 'मनोरंजन', 'मनोरंजन'),
        ExpenseCategory.health => _t(lang, 'Health', 'ఆరోగ్యం', 'ಆರೋಗ್ಯ', 'ஆரோக்கியம்', 'ആരോഗ്യം', 'स्वास्थ्य', 'आरोग्य'),
        ExpenseCategory.transfer => _t(lang, 'Transfer', 'బదిలీ', 'ವರ್ಗಾವಣೆ', 'பரிமாற்றம்', 'ട്രാൻസ്ഫർ', 'ट्रांसफर', 'हस्तांतरण'),
        ExpenseCategory.salary => _t(lang, 'Salary', 'జీతం', 'ಸಂಬಳ', 'சம்பளம்', 'ശമ്പളം', 'वेतन', 'पगार'),
        ExpenseCategory.borrow => _t(lang, 'Borrow', 'అప్పు తీసుకోవడం', 'ಸಾಲ ಪಡೆಯುವುದು', 'கடன் வாங்குதல்', 'കടം വാങ്ങൽ', 'उधार लेना', 'उसने घेणे'),
        ExpenseCategory.lend => _t(lang, 'Lend', 'అప్పు ఇవ్వడం', 'ಸಾಲ ನೀಡುವುದು', 'கடன் கொடுத்தல்', 'കടം കൊടുക്കൽ', 'उधार देना', 'उसने देणे'),
        ExpenseCategory.other => _t(lang, 'Other', 'ఇతర', 'ಇತರ', 'மற்ற', 'മറ്റ്', 'अन्य', 'इतर'),
      };

  String get borrowAndLend =>
      _t(lang, 'Borrow & Lend', 'అప్పు & ఇచ్చినవి', 'ಸಾಲ ಪಡೆ/ನೀಡ', 'கடன் வாங்கு/கொடு', 'കടം വാങ്ങുക/കൊടുക്കുക', 'उधार लें व दें', 'उसने घ्या व द्या');
  String get borrowed =>
      _t(lang, 'Borrowed', 'తీసుకున్న అప్పు', 'ಪಡೆದ ಸಾಲ', 'வாங்கிய கடன்', 'വാങ്ങിയ കടം', 'उधार लिया', 'घेतलेले उधार');
  String get lent =>
      _t(lang, 'Lent', 'ఇచ్చిన అప్పు', 'ನೀಡಿದ ಸಾಲ', 'கொடுத்த கடன்', 'കൊടുത്ത കടം', 'उधार दिया', 'दिलेले उधार');
  String get borrowLendNet =>
      _t(lang, 'Net Balance', 'నికరం', 'ನಿವ್ವಳ', 'நிகரம்', 'നെറ്റ്', 'शुद्ध', 'निव्वळ');

  // Payment sources
  String paymentSourceLabel(PaymentSource s) => switch (s) {
        PaymentSource.googlePay => 'Google Pay',
        PaymentSource.phonePe => 'PhonePe',
        PaymentSource.paytm => 'Paytm',
        PaymentSource.amazonPay => 'Amazon Pay',
        PaymentSource.cred => 'CRED',
        PaymentSource.bhimUpi => _t(lang, 'BHIM', 'BHIM', 'BHIM', 'BHIM', 'BHIM', 'BHIM', 'BHIM'),
        PaymentSource.debitCard =>
            _t(lang, 'Debit Card', 'డెబిట్ కార్డ్', 'ಡೆಬಿಟ್ ಕಾರ್ಡ್', 'டெபிட் கார்டு', 'ഡെബിറ്റ് കാർഡ്', 'डेबिट कार्ड', 'डेबिट कार्ड'),
        PaymentSource.creditCard =>
            _t(lang, 'Credit Card', 'క్రెడిట్ కార్డ్', 'ಕ್ರೆಡಿಟ್ ಕಾರ್ಡ್', 'கிரெடிட் கார்டு', 'ക്രെഡിറ്റ് കാർഡ്', 'क्रेडिट कार्ड', 'क्रेडिट कार्ड'),
        PaymentSource.netBanking =>
            _t(lang, 'Net Banking', 'నెట్ బ్యాంకింగ్', 'ನೆಟ್ ಬ್ಯಾಂಕಿಂಗ್', 'நெட் பேங்கிங்', 'നെറ്റ് ബാങ്കിംഗ്', 'नेट बैंकिंग', 'नेट बँकिंग'),
        PaymentSource.bankApp =>
            _t(lang, 'Bank App', 'బ్యాంక్ యాప్', 'ಬ್ಯಾಂಕ್ ಆ್ಯಪ್', 'வங்கி ஆப்', 'ബാങ്ക് ആപ്പ്', 'बैंक ऐप', 'बँक अॅप'),
        PaymentSource.cash => _t(lang, 'Cash', 'నగదు', 'ನಗದು', 'பணம்', 'പണം', 'नकद', 'रोख'),
        PaymentSource.other => _t(lang, 'Other', 'ఇతర', 'ಇತರ', 'மற்ற', 'മറ്റ്', 'अन्य', 'इतर'),
      };
}
