import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AppLanguage extends ChangeNotifier {
  static final AppLanguage instance = AppLanguage._();

  AppLanguage._();

  String _language = 'Marathi';
  SharedPreferences? _preferences;

  static const supportedLocales = [
    Locale('mr'),
    Locale('hi'),
    Locale('en'),
  ];

  String get language => _language;

  Locale get locale => switch (_language) {
        'Hindi' => const Locale('hi'),
        'English' => const Locale('en'),
        _ => const Locale('mr'),
  };

  Future<void> load() async {
    _preferences = await SharedPreferences.getInstance();
    _language = _preferences!.getString('app_language') ?? 'Marathi';
  }

  Future<void> setLanguage(String value) async {
    if (value != 'Marathi' && value != 'Hindi' && value != 'English') {
      throw ArgumentError.value(value, 'value', 'Unsupported app language');
    }
    if (_language == value) return;
    _language = value;
    notifyListeners();

    _preferences ??= await SharedPreferences.getInstance();
    final saved = await _preferences!.setString('app_language', value);
    if (!saved) {
      throw StateError('Could not save the selected app language.');
    }
  }

  static final Map<String, Map<String, String>> _lookupCache = {};

  void _initLookupCache() {
    if (_lookupCache.isNotEmpty) return;
    for (final entry in _translations.entries) {
      final key = entry.key;
      final dict = entry.value;
      _lookupCache[key] = dict;
      _lookupCache[key.trim()] = dict;

      final mr = dict['mr'];
      final hi = dict['hi'];
      final en = dict['en'];

      if (mr != null) {
        _lookupCache.putIfAbsent(mr, () => dict);
        _lookupCache.putIfAbsent(mr.trim(), () => dict);
      }
      if (hi != null) {
        _lookupCache.putIfAbsent(hi, () => dict);
        _lookupCache.putIfAbsent(hi.trim(), () => dict);
      }
      if (en != null) {
        _lookupCache.putIfAbsent(en, () => dict);
        _lookupCache.putIfAbsent(en.trim(), () => dict);
      }
    }
  }

  String translate(String value) {
    if (_lookupCache.isEmpty) {
      _initLookupCache();
    }
    final dict = _lookupCache[value] ?? _lookupCache[value.trim()];
    return dict?[locale.languageCode] ?? value;
  }

  String text({
    required String mr,
    required String hi,
    required String en,
  }) {
    switch (_language) {
      case 'Hindi':
        return hi;
      case 'English':
        return en;
      default:
        return mr;
    }
  }

  static const Map<String, Map<String, String>> _translations = {
    'Severity assessment': {
      'mr': 'गंभीरता मूल्यांकन',
      'hi': 'गंभीरता आकलन',
      'en': 'Severity assessment'
    },
    'Severity score:': {
      'mr': 'गंभीरता गुण:',
      'hi': 'गंभीरता स्कोर:',
      'en': 'Severity score:'
    },
    'Some scoring factors were missing; neutral defaults were used.': {
      'mr': 'काही गुणांकन घटक अनुपलब्ध होते; तटस्थ डीफॉल्ट वापरले गेले.',
      'hi': 'कुछ स्कोरिंग कारक अनुपलब्ध थे; तटस्थ डिफ़ॉल्ट का उपयोग किया गया।',
      'en': 'Some scoring factors were missing; neutral defaults were used.'
    },
    'Calculated severity:': {
      'mr': 'गणना केलेली गंभीरता:',
      'hi': 'गणना की गई गंभीरता:',
      'en': 'Calculated severity:'
    },
    'Officer-reviewed severity:': {
      'mr': 'अधिकाऱ्याने पुनरावलोकन केलेली गंभीरता:',
      'hi': 'अधिकारी द्वारा समीक्षा की गई गंभीरता:',
      'en': 'Officer-reviewed severity:'
    },
    'Review reason:': {
      'mr': 'पुनरावलोकनाचे कारण:',
      'hi': 'समीक्षा का कारण:',
      'en': 'Review reason:'
    },
    'Reviewed by:': {
      'mr': 'पुनरावलोकन करणारे:',
      'hi': 'समीक्षा करने वाले:',
      'en': 'Reviewed by:'
    },
    'High-Severity': {
      'mr': 'उच्च गंभीरता',
      'hi': 'उच्च गंभीरता',
      'en': 'High-Severity'
    },
    'High-Priority': {
      'mr': 'उच्च प्राधान्य',
      'hi': 'उच्च प्राथमिकता',
      'en': 'High-Priority'
    },
    'Emergencies': {
      'mr': 'आपत्कालीन',
      'hi': 'आपातकालीन',
      'en': 'Emergencies'
    },
    'Pending Assignments': {
      'mr': 'प्रलंबित नियुक्त्या',
      'hi': 'लंबित नियुक्तियां',
      'en': 'Pending Assignments'
    },
    'Monthly Complaint Trend': {
      'mr': 'मासिक तक्रार कल',
      'hi': 'मासिक शिकायत प्रवृत्ति',
      'en': 'Monthly Complaint Trend'
    },
    'Resolution Statistics': {
      'mr': 'निवारण आकडेवारी',
      'hi': 'समाधान सांख्यिकी',
      'en': 'Resolution Statistics'
    },
    'Recent Complaints': {
      'mr': 'अलीकडील तक्रारी',
      'hi': 'हाल की शिकायतें',
      'en': 'Recent Complaints'
    },
    'Recent Activities': {
      'mr': 'अलीकडील क्रियाकलाप',
      'hi': 'हाल की गतिविधियां',
      'en': 'Recent Activities'
    },
    'ग्रामसक्षम': {'mr': 'ग्रामसक्षम', 'hi': 'ग्रामसक्षम', 'en': 'GramSaksham'},
    'आपले स्वागत आहे': {
      'mr': 'आपले स्वागत आहे',
      'hi': 'आपका स्वागत है',
      'en': 'Welcome'
    },
    'मोबाईल नंबर': {
      'mr': 'मोबाईल नंबर',
      'hi': 'मोबाइल नंबर',
      'en': 'Mobile number'
    },
    'पासवर्ड': {'mr': 'पासवर्ड', 'hi': 'पासवर्ड', 'en': 'Password'},
    '10 अंकी मोबाइल नंबर टाका': {
      'mr': '10 अंकी मोबाइल नंबर टाका',
      'hi': '10 अंकों का मोबाइल नंबर दर्ज करें',
      'en': 'Enter a 10-digit mobile number'
    },
    'पासवर्ड टाका': {
      'mr': 'पासवर्ड टाका',
      'hi': 'पासवर्ड दर्ज करें',
      'en': 'Enter your password'
    },
    'पासवर्ड विसरलात?': {
      'mr': 'पासवर्ड विसरलात?',
      'hi': 'पासवर्ड भूल गए?',
      'en': 'Forgot password?'
    },
    'Login': {'mr': 'लॉग इन', 'hi': 'लॉग इन', 'en': 'Login'},
    "Don't have an account?": {
      'mr': 'खाते नाही?',
      'hi': 'खाता नहीं है?',
      'en': "Don't have an account?"
    },
    'Register': {'mr': 'नोंदणी करा', 'hi': 'पंजीकरण करें', 'en': 'Register'},
    'Please register first!': {
      'mr': 'कृपया आधी नोंदणी करा!',
      'hi': 'कृपया पहले पंजीकरण करें!',
      'en': 'Please register first!'
    },
    'चुकीचा मोबाइल नंबर किंवा पासवर्ड!': {
      'mr': 'चुकीचा मोबाइल नंबर किंवा पासवर्ड!',
      'hi': 'गलत मोबाइल नंबर या पासवर्ड!',
      'en': 'Incorrect mobile number or password!'
    },
    'Password reset feature coming soon.': {
      'mr': 'पासवर्ड रीसेटची सुविधा लवकरच उपलब्ध होईल.',
      'hi': 'पासवर्ड रीसेट की सुविधा जल्द उपलब्ध होगी।',
      'en': 'Password reset feature coming soon.'
    },
    'नवीन खाते तयार करा': {
      'mr': 'नवीन खाते तयार करा',
      'hi': 'नया खाता बनाएँ',
      'en': 'Create a new account'
    },
    'ग्रामसक्षममध्ये आपले स्वागत आहे': {
      'mr': 'ग्रामसक्षममध्ये आपले स्वागत आहे',
      'hi': 'ग्रामसक्षम में आपका स्वागत है',
      'en': 'Welcome to GramSaksham'
    },
    'पूर्ण नाव': {'mr': 'पूर्ण नाव', 'hi': 'पूरा नाम', 'en': 'Full name'},
    'तुमचे पूर्ण नाव टाका': {
      'mr': 'तुमचे पूर्ण नाव टाका',
      'hi': 'अपना पूरा नाम दर्ज करें',
      'en': 'Enter your full name'
    },
    'कृपया तुमचे नाव टाका': {
      'mr': 'कृपया तुमचे नाव टाका',
      'hi': 'कृपया अपना नाम दर्ज करें',
      'en': 'Please enter your name'
    },
    '10 अंकी मोबाईल नंबर': {
      'mr': '10 अंकी मोबाईल नंबर',
      'hi': '10 अंकों का मोबाइल नंबर',
      'en': '10-digit mobile number'
    },
    'योग्य 10 अंकी मोबाईल नंबर टाका': {
      'mr': 'योग्य 10 अंकी मोबाईल नंबर टाका',
      'hi': 'सही 10 अंकों का मोबाइल नंबर दर्ज करें',
      'en': 'Enter a valid 10-digit mobile number'
    },
    'गावाचे नाव': {
      'mr': 'गावाचे नाव',
      'hi': 'गाँव का नाम',
      'en': 'Village name'
    },
    'तुमच्या गावाचे नाव टाका': {
      'mr': 'तुमच्या गावाचे नाव टाका',
      'hi': 'अपने गाँव का नाम दर्ज करें',
      'en': 'Enter your village name'
    },
    'कृपया गावाचे नाव टाका': {
      'mr': 'कृपया गावाचे नाव टाका',
      'hi': 'कृपया गाँव का नाम दर्ज करें',
      'en': 'Please enter your village name'
    },
    'पासवर्ड तयार करा': {
      'mr': 'पासवर्ड तयार करा',
      'hi': 'पासवर्ड बनाएँ',
      'en': 'Create a password'
    },
    'किमान 6 अक्षरे': {
      'mr': 'किमान 6 अक्षरे',
      'hi': 'कम से कम 6 अक्षर',
      'en': 'At least 6 characters'
    },
    'पासवर्ड किमान 6 अक्षरांचा असावा': {
      'mr': 'पासवर्ड किमान 6 अक्षरांचा असावा',
      'hi': 'पासवर्ड कम से कम 6 अक्षरों का होना चाहिए',
      'en': 'Password must be at least 6 characters'
    },
    'पासवर्ड पुन्हा टाका': {
      'mr': 'पासवर्ड पुन्हा टाका',
      'hi': 'पासवर्ड फिर से दर्ज करें',
      'en': 'Re-enter password'
    },
    'दोन्ही पासवर्ड जुळत नाहीत': {
      'mr': 'दोन्ही पासवर्ड जुळत नाहीत',
      'hi': 'दोनों पासवर्ड मेल नहीं खाते',
      'en': 'Passwords do not match'
    },
    'Register करा': {
      'mr': 'नोंदणी करा',
      'hi': 'पंजीकरण करें',
      'en': 'Register'
    },
    'आधीच खाते आहे?': {
      'mr': 'आधीच खाते आहे?',
      'hi': 'पहले से खाता है?',
      'en': 'Already have an account?'
    },
    'ग्रामसक्षम • स्मार्ट व्हिलेज सेवा': {
      'mr': 'ग्रामसक्षम • स्मार्ट व्हिलेज सेवा',
      'hi': 'ग्रामसक्षम • स्मार्ट ग्राम सेवाएँ',
      'en': 'GramSaksham • Smart Village Services'
    },
    'Registration successful!': {
      'mr': 'नोंदणी यशस्वी झाली!',
      'hi': 'पंजीकरण सफल हुआ!',
      'en': 'Registration successful!'
    },
    'Registration failed. Please try again.': {
      'mr': 'नोंदणी अयशस्वी. कृपया पुन्हा प्रयत्न करा.',
      'hi': 'पंजीकरण विफल। कृपया फिर से प्रयास करें।',
      'en': 'Registration failed. Please try again.'
    },
    'नमस्कार!': {'mr': 'नमस्कार!', 'hi': 'नमस्ते!', 'en': 'Hello!'},
    'गावातील सेवा आणि सुविधांसाठी पर्याय निवडा.': {
      'mr': 'गावातील सेवा आणि सुविधांसाठी पर्याय निवडा.',
      'hi': 'गाँव की सेवाओं और सुविधाओं के लिए विकल्प चुनें।',
      'en': 'Choose an option for village services and facilities.'
    },
    'समस्या नोंदवा': {
      'mr': 'समस्या नोंदवा',
      'hi': 'समस्या दर्ज करें',
      'en': 'Report a problem'
    },
    'माझ्या तक्रारी': {
      'mr': 'माझ्या तक्रारी',
      'hi': 'मेरी शिकायतें',
      'en': 'My complaints'
    },
    'सूचना': {'mr': 'सूचना', 'hi': 'सूचनाएँ', 'en': 'Notifications'},
    'AI सहाय्यक': {'mr': 'AI सहाय्यक', 'hi': 'AI सहायक', 'en': 'AI assistant'},
    'Report Problem': {
      'mr': 'समस्या नोंदवा',
      'hi': 'समस्या दर्ज करें',
      'en': 'Report Problem'
    },
    'My Complaints': {
      'mr': 'माझ्या तक्रारी',
      'hi': 'मेरी शिकायतें',
      'en': 'My Complaints'
    },
    'Notifications': {'mr': 'सूचना', 'hi': 'सूचनाएँ', 'en': 'Notifications'},
    'AI Assistant': {
      'mr': 'AI सहाय्यक',
      'hi': 'AI सहायक',
      'en': 'AI Assistant'
    },
    'Home': {'mr': 'मुख्यपृष्ठ', 'hi': 'होम', 'en': 'Home'},
    'Complaints': {'mr': 'तक्रारी', 'hi': 'शिकायतें', 'en': 'Complaints'},
    'Profile': {'mr': 'प्रोफाइल', 'hi': 'प्रोफ़ाइल', 'en': 'Profile'},
    'गावातील समस्या नोंदवा आणि उपलब्ध सेवांसाठी मदत मिळवा.': {
      'mr': 'गावातील समस्या नोंदवा आणि उपलब्ध सेवांसाठी मदत मिळवा.',
      'hi': 'गाँव की समस्याएँ दर्ज करें और उपलब्ध सेवाओं में सहायता पाएँ।',
      'en': 'Report village problems and get help with available services.'
    },
    'Profile लवकरच उपलब्ध होईल.': {
      'mr': 'प्रोफाइल लवकरच उपलब्ध होईल.',
      'hi': 'प्रोफ़ाइल जल्द उपलब्ध होगी।',
      'en': 'Profile will be available soon.'
    },
    'पाणी समस्या': {
      'mr': 'पाणी समस्या',
      'hi': 'पानी की समस्या',
      'en': 'Water problem'
    },
    'वीज समस्या': {
      'mr': 'वीज समस्या',
      'hi': 'बिजली की समस्या',
      'en': 'Electricity problem'
    },
    'रस्ता समस्या': {
      'mr': 'रस्ता समस्या',
      'hi': 'सड़क की समस्या',
      'en': 'Road problem'
    },
    'स्वच्छता': {'mr': 'स्वच्छता', 'hi': 'स्वच्छता', 'en': 'Cleanliness'},
    'दस्तऐवज': {'mr': 'दस्तऐवज', 'hi': 'दस्तावेज़', 'en': 'Documents'},
    'अभ्यासिका': {
      'mr': 'अभ्यासिका',
      'hi': 'अध्ययन केंद्र',
      'en': 'Study centre'
    },
    'CCTV / सुरक्षा': {
      'mr': 'CCTV / सुरक्षा',
      'hi': 'CCTV / सुरक्षा',
      'en': 'CCTV / Security'
    },
    'शेती': {'mr': 'शेती', 'hi': 'खेती', 'en': 'Farming'},
    'वैद्यकीय सेवा': {
      'mr': 'वैद्यकीय सेवा',
      'hi': 'चिकित्सा सेवा',
      'en': 'Medical services'
    },
    'इतर समस्या': {
      'mr': 'इतर समस्या',
      'hi': 'अन्य समस्या',
      'en': 'Other problem'
    },
    'Birth Certificate': {
      'mr': 'जन्म प्रमाणपत्र',
      'hi': 'जन्म प्रमाण पत्र',
      'en': 'Birth Certificate'
    },
    'Caste Certificate': {
      'mr': 'जात प्रमाणपत्र',
      'hi': 'जाति प्रमाण पत्र',
      'en': 'Caste Certificate'
    },
    'Income Certificate': {
      'mr': 'उत्पन्न प्रमाणपत्र',
      'hi': 'आय प्रमाण पत्र',
      'en': 'Income Certificate'
    },
    'Domicile Certificate': {
      'mr': 'अधिवास प्रमाणपत्र',
      'hi': 'निवास प्रमाण पत्र',
      'en': 'Domicile Certificate'
    },
    'Residence Certificate': {
      'mr': 'रहिवासी प्रमाणपत्र',
      'hi': 'निवास प्रमाण पत्र',
      'en': 'Residence Certificate'
    },
    'Death Certificate': {
      'mr': 'मृत्यू प्रमाणपत्र',
      'hi': 'मृत्यु प्रमाण पत्र',
      'en': 'Death Certificate'
    },
    'Marriage Certificate': {
      'mr': 'विवाह प्रमाणपत्र',
      'hi': 'विवाह प्रमाण पत्र',
      'en': 'Marriage Certificate'
    },
    'Ration Card': {
      'mr': 'रेशन कार्ड',
      'hi': 'राशन कार्ड',
      'en': 'Ration Card'
    },
    'Aadhaar Card Issue': {
      'mr': 'आधार कार्ड समस्या',
      'hi': 'आधार कार्ड समस्या',
      'en': 'Aadhaar Card Issue'
    },
    'Other Documents': {
      'mr': 'इतर दस्तऐवज',
      'hi': 'अन्य दस्तावेज़',
      'en': 'Other Documents'
    },
    'दस्तऐवज सेवा': {
      'mr': 'दस्तऐवज सेवा',
      'hi': 'दस्तावेज़ सेवा',
      'en': 'Document services'
    },
    'तुमचा आवश्यक दस्तऐवज निवडा': {
      'mr': 'तुमचा आवश्यक दस्तऐवज निवडा',
      'hi': 'अपना आवश्यक दस्तावेज़ चुनें',
      'en': 'Select the document you need'
    },
    'दस्तऐवज शोधा...': {
      'mr': 'दस्तऐवज शोधा...',
      'hi': 'दस्तावेज़ खोजें...',
      'en': 'Search documents...'
    },
    'दस्तऐवज सापडला नाही.': {
      'mr': 'दस्तऐवज सापडला नाही.',
      'hi': 'कोई दस्तावेज़ नहीं मिला।',
      'en': 'No documents found.'
    },
    'निवड निश्चित करा': {
      'mr': 'निवड निश्चित करा',
      'hi': 'चयन की पुष्टि करें',
      'en': 'Confirm selection'
    },
    'निवडलेला दस्तऐवज': {
      'mr': 'निवडलेला दस्तऐवज',
      'hi': 'चुना गया दस्तावेज़',
      'en': 'Selected document'
    },
    'तुमची समस्या सांगा': {
      'mr': 'तुमची समस्या सांगा',
      'hi': 'अपनी समस्या बताएँ',
      'en': 'Tell us about your problem'
    },
    'लिहा, बोलून सांगा किंवा फोटो जोडा.': {
      'mr': 'लिहा, बोलून सांगा किंवा फोटो जोडा.',
      'hi': 'लिखें, बोलकर बताएँ या फ़ोटो जोड़ें।',
      'en': 'Write, speak, or add a photo.'
    },
    '१. तक्रारीची भाषा': {
      'mr': '१. तक्रारीची भाषा',
      'hi': '१. शिकायत की भाषा',
      'en': '1. Complaint language'
    },
    '२. समस्येचा प्रकार निवडा': {
      'mr': '२. समस्येचा प्रकार निवडा',
      'hi': '२. समस्या का प्रकार चुनें',
      'en': '2. Choose a problem type'
    },
    '३. समस्येचे ठिकाण': {
      'mr': '३. समस्येचे ठिकाण',
      'hi': '३. समस्या का स्थान',
      'en': '3. Problem location'
    },
    '४. समस्येचे वर्णन': {
      'mr': '४. समस्येचे वर्णन',
      'hi': '४. समस्या का विवरण',
      'en': '4. Problem description'
    },
    '५. फोटो / व्हिडिओ जोडा': {
      'mr': '५. फोटो / व्हिडिओ जोडा',
      'hi': '५. फ़ोटो / वीडियो जोड़ें',
      'en': '5. Add a photo / video'
    },
    'भाषा निवडा': {
      'mr': 'भाषा निवडा',
      'hi': 'भाषा चुनें',
      'en': 'Select language'
    },
    'समस्येचे ठिकाण लिहा.': {
      'mr': 'समस्येचे ठिकाण लिहा.',
      'hi': 'समस्या का स्थान लिखें।',
      'en': 'Enter the problem location.'
    },
    'गाव / परिसर / ठिकाण लिहा': {
      'mr': 'गाव / परिसर / ठिकाण लिहा',
      'hi': 'गाँव / क्षेत्र / स्थान लिखें',
      'en': 'Enter village / area / location'
    },
    'गाव / परिसर / GPS coordinates': {
      'mr': 'गाव / परिसर / GPS coordinates',
      'hi': 'गाँव / क्षेत्र / GPS निर्देशांक',
      'en': 'Village / area / GPS coordinates'
    },
    'उदा. आमच्या गावात तीन दिवसांपासून पाणी आले नाही.': {
      'mr': 'उदा. आमच्या गावात तीन दिवसांपासून पाणी आले नाही.',
      'hi': 'उदा. हमारे गाँव में तीन दिनों से पानी नहीं आया है।',
      'en': 'Example: Our village has had no water for three days.'
    },
    'किमान १० अक्षरांत समस्या लिहा.': {
      'mr': 'किमान १० अक्षरांत समस्या लिहा.',
      'hi': 'समस्या कम से कम 10 अक्षरों में लिखें।',
      'en': 'Describe the problem in at least 10 characters.'
    },
    'बोलून तक्रार सांगा': {
      'mr': 'बोलून तक्रार सांगा',
      'hi': 'बोलकर शिकायत बताएँ',
      'en': 'Speak your complaint'
    },
    'फोटो निवडा': {
      'mr': 'फोटो निवडा',
      'hi': 'फ़ोटो चुनें',
      'en': 'Choose photo'
    },
    'व्हिडिओ निवडा': {
      'mr': 'व्हिडिओ निवडा',
      'hi': 'वीडियो चुनें',
      'en': 'Choose video'
    },
    'पुढे जा — तक्रार तपासा': {
      'mr': 'पुढे जा — तक्रार तपासा',
      'hi': 'आगे बढ़ें — शिकायत जाँचें',
      'en': 'Continue — review complaint'
    },
    'कृपया समस्येचा प्रकार निवडा.': {
      'mr': 'कृपया समस्येचा प्रकार निवडा.',
      'hi': 'कृपया समस्या का प्रकार चुनें।',
      'en': 'Please choose a problem type.'
    },
    'कृपया दस्तऐवजाचा प्रकार निवडा.': {
      'mr': 'कृपया दस्तऐवजाचा प्रकार निवडा.',
      'hi': 'कृपया दस्तावेज़ का प्रकार चुनें।',
      'en': 'Please choose a document type.'
    },
    'फोटो किंवा व्हिडिओ निवडता आला नाही.': {
      'mr': 'फोटो किंवा व्हिडिओ निवडता आला नाही.',
      'hi': 'फ़ोटो या वीडियो नहीं चुना जा सका।',
      'en': 'Could not select the photo or video.'
    },
    'तक्रारीचा आढावा': {
      'mr': 'तक्रारीचा आढावा',
      'hi': 'शिकायत की समीक्षा',
      'en': 'Complaint review'
    },
    'तक्रार तपासून घ्या': {
      'mr': 'तक्रार तपासून घ्या',
      'hi': 'शिकायत की जाँच करें',
      'en': 'Review your complaint'
    },
    'सबमिट करण्यापूर्वी माहिती तपासा.': {
      'mr': 'सबमिट करण्यापूर्वी माहिती तपासा.',
      'hi': 'जमा करने से पहले जानकारी जाँचें।',
      'en': 'Review the information before submitting.'
    },
    'तक्रारीचा प्रकार': {
      'mr': 'तक्रारीचा प्रकार',
      'hi': 'शिकायत का प्रकार',
      'en': 'Complaint type'
    },
    'ठिकाण': {'mr': 'ठिकाण', 'hi': 'स्थान', 'en': 'Location'},
    'ठिकाण दिलेले नाही': {
      'mr': 'ठिकाण दिलेले नाही',
      'hi': 'स्थान नहीं दिया गया',
      'en': 'Location not provided'
    },
    'तक्रारीचे वर्णन': {
      'mr': 'तक्रारीचे वर्णन',
      'hi': 'शिकायत का विवरण',
      'en': 'Complaint description'
    },
    'वर्णन दिलेले नाही': {
      'mr': 'वर्णन दिलेले नाही',
      'hi': 'विवरण नहीं दिया गया',
      'en': 'Description not provided'
    },
    'फोटो / व्हिडिओ': {
      'mr': 'फोटो / व्हिडिओ',
      'hi': 'फ़ोटो / वीडियो',
      'en': 'Photo / video'
    },
    'बदल करा': {'mr': 'बदल करा', 'hi': 'बदलें', 'en': 'Edit'},
    'सबमिट': {'mr': 'सबमिट', 'hi': 'जमा करें', 'en': 'Submit'},
    'माहिती योग्य असल्याची खात्री करा.': {
      'mr': 'माहिती योग्य असल्याची खात्री करा.',
      'hi': 'जानकारी सही होने की पुष्टि करें।',
      'en': 'Make sure the information is correct.'
    },
    'तक्रार सबमिट करायची?': {
      'mr': 'तक्रार सबमिट करायची?',
      'hi': 'शिकायत जमा करें?',
      'en': 'Submit this complaint?'
    },
    'तुम्ही दिलेली माहिती तपासून पुढे जायचे आहे का?': {
      'mr': 'तुम्ही दिलेली माहिती तपासून पुढे जायचे आहे का?',
      'hi': 'क्या आप दी गई जानकारी जाँचकर आगे बढ़ना चाहते हैं?',
      'en': 'Would you like to review the information and continue?'
    },
    'पुन्हा तपासा': {
      'mr': 'पुन्हा तपासा',
      'hi': 'फिर से जाँचें',
      'en': 'Review again'
    },
    'पुष्टी करा': {'mr': 'पुष्टी करा', 'hi': 'पुष्टि करें', 'en': 'Confirm'},
    'तक्रार सेव्ह झाली नाही:': {
      'mr': 'तक्रार सेव्ह झाली नाही:',
      'hi': 'शिकायत सहेजी नहीं गई:',
      'en': 'Complaint was not saved:'
    },
    'ऑफलाइन तक्रार जतन': {
      'mr': 'ऑफलाइन तक्रार जतन',
      'hi': 'ऑफ़लाइन शिकायत सहेजें',
      'en': 'Save complaint offline'
    },
    'तक्रार ऑफलाइन जतन झाली!': {
      'mr': 'तक्रार ऑफलाइन जतन झाली!',
      'hi': 'शिकायत ऑफ़लाइन सहेजी गई!',
      'en': 'Complaint saved offline!'
    },
    'इंटरनेट नसले तरी चिंता नाही': {
      'mr': 'इंटरनेट नसले तरी चिंता नाही',
      'hi': 'इंटरनेट न हो तो भी चिंता नहीं',
      'en': 'No internet? No problem'
    },
    'तक्रारीची माहिती तपासा आणि ऑफलाइन जतन प्रक्रिया सुरू करा.': {
      'mr': 'तक्रारीची माहिती तपासा आणि ऑफलाइन जतन प्रक्रिया सुरू करा.',
      'hi': 'शिकायत की जानकारी जाँचें और ऑफ़लाइन सहेजना शुरू करें।',
      'en': 'Review the complaint details and save it offline.'
    },
    'तक्रारीची माहिती': {
      'mr': 'तक्रारीची माहिती',
      'hi': 'शिकायत की जानकारी',
      'en': 'Complaint details'
    },
    'वर्णन': {'mr': 'वर्णन', 'hi': 'विवरण', 'en': 'Description'},
    'डेमो: जतन प्रक्रिया पूर्ण': {
      'mr': 'डेमो: जतन प्रक्रिया पूर्ण',
      'hi': 'डेमो: सहेजने की प्रक्रिया पूरी',
      'en': 'Demo: save completed'
    },
    'जतन करण्यासाठी तयार': {
      'mr': 'जतन करण्यासाठी तयार',
      'hi': 'सहेजने के लिए तैयार',
      'en': 'Ready to save'
    },
    'जतन करत आहे...': {
      'mr': 'जतन करत आहे...',
      'hi': 'सहेजा जा रहा है...',
      'en': 'Saving...'
    },
    'डेमो पूर्ण': {
      'mr': 'डेमो पूर्ण',
      'hi': 'डेमो पूरा',
      'en': 'Demo complete'
    },
    'ऑफलाइन जतन करा': {
      'mr': 'ऑफलाइन जतन करा',
      'hi': 'ऑफ़लाइन सहेजें',
      'en': 'Save offline'
    },
    'मागील स्क्रीनवर जा': {
      'mr': 'मागील स्क्रीनवर जा',
      'hi': 'पिछली स्क्रीन पर जाएँ',
      'en': 'Go to previous screen'
    },
    'समस्या नोंदवण्यासाठी समस्या नोंदवा हा पर्याय वापरा.': {
      'mr': 'गावातील समस्या नोंदवण्यासाठी समस्या नोंदवा हा पर्याय वापरा.',
      'hi': 'गाँव की समस्या दर्ज करने के लिए समस्या दर्ज करें विकल्प चुनें।',
      'en': 'Use Report a problem to report an issue in your village.'
    },
    'सूचना केंद्र': {
      'mr': 'सूचना केंद्र',
      'hi': 'सूचना केंद्र',
      'en': 'Notifications'
    },
    'ग्रामसक्षम सेवांबद्दल महत्त्वाची माहिती': {
      'mr': 'ग्रामसक्षम सेवांबद्दल महत्त्वाची माहिती',
      'hi': 'ग्रामसक्षम सेवाओं की महत्वपूर्ण जानकारी',
      'en': 'Important information about GramSaksham services'
    },
    'अलीकडील सूचना': {
      'mr': 'अलीकडील सूचना',
      'hi': 'हाल की सूचनाएँ',
      'en': 'Recent notifications'
    },
    'ग्रामसक्षममध्ये स्वागत!': {
      'mr': 'ग्रामसक्षममध्ये स्वागत!',
      'hi': 'ग्रामसक्षम में आपका स्वागत है!',
      'en': 'Welcome to GramSaksham!'
    },
    'गावातील समस्या नोंदवण्यासाठी समस्या नोंदवा हा पर्याय वापरा.': {
      'mr': 'गावातील समस्या नोंदवण्यासाठी समस्या नोंदवा हा पर्याय वापरा.',
      'hi': 'गाँव की समस्या दर्ज करने के लिए समस्या दर्ज करें विकल्प चुनें।',
      'en': 'Choose Report a problem to report an issue in your village.'
    },
    'तक्रार नोंदवण्याची सुविधा': {
      'mr': 'तक्रार नोंदवण्याची सुविधा',
      'hi': 'शिकायत दर्ज करने की सुविधा',
      'en': 'Complaint reporting'
    },
    'तुमची तक्रार सबमिट केल्यानंतर तिचा तपशील जतन करून ठेवा.': {
      'mr': 'तुमची तक्रार सबमिट केल्यानंतर तिचा तपशील जतन करून ठेवा.',
      'hi': 'शिकायत जमा करने के बाद उसका विवरण सुरक्षित रखें।',
      'en': 'Keep the details after submitting your complaint.'
    },
    'ग्रामपंचायत सेवा': {
      'mr': 'ग्रामपंचायत सेवा',
      'hi': 'ग्राम पंचायत सेवाएँ',
      'en': 'Village council services'
    },
    'सेवेसंबंधी अद्ययावत माहितीसाठी ग्रामपंचायत कार्यालयाशी संपर्क साधा.': {
      'mr':
          'सेवेसंबंधी अद्ययावत माहितीसाठी ग्रामपंचायत कार्यालयाशी संपर्क साधा.',
      'hi':
          'सेवाओं की नवीनतम जानकारी के लिए ग्राम पंचायत कार्यालय से संपर्क करें।',
      'en':
          'Contact the village council office for updated service information.'
    },
    'माहिती': {'mr': 'माहिती', 'hi': 'जानकारी', 'en': 'Info'},
    'तक्रारींचे अपडेट': {
      'mr': 'तक्रारींचे अपडेट',
      'hi': 'शिकायत अपडेट',
      'en': 'Complaint updates'
    },
    'टीप: या आवृत्तीत नमुना सूचना दाखवल्या आहेत. प्रत्यक्ष तक्रार अपडेट्स आणि मोबाइल push notifications दाखवण्यासाठी notification service/backend जोडणे आवश्यक आहे.':
        {
      'mr':
          'टीप: या आवृत्तीत नमुना सूचना दाखवल्या आहेत. प्रत्यक्ष तक्रार अपडेट्स आणि मोबाइल push notifications दाखवण्यासाठी notification service/backend जोडणे आवश्यक आहे.',
      'hi':
          'नोट: इस संस्करण में नमूना सूचनाएँ दिखाई गई हैं। वास्तविक शिकायत अपडेट और मोबाइल पुश सूचनाओं के लिए notification सेवा/backend जोड़ना होगा।',
      'en':
          'Note: This version shows sample notifications. A notification service/backend is needed for real complaint updates and mobile push notifications.'
    },
    'ग्रामसक्षम सहाय्यक': {
      'mr': 'ग्रामसक्षम सहाय्यक',
      'hi': 'ग्रामसक्षम सहायक',
      'en': 'GramSaksham assistant'
    },
    'गावातील सेवांसाठी प्राथमिक मदत': {
      'mr': 'गावातील सेवांसाठी प्राथमिक मदत',
      'hi': 'गाँव की सेवाओं के लिए प्रारंभिक सहायता',
      'en': 'Basic help for village services'
    },
    'तुमचा प्रश्न लिहा...': {
      'mr': 'तुमचा प्रश्न लिहा...',
      'hi': 'अपना प्रश्न लिखें...',
      'en': 'Type your question...'
    },
    'पाणी आले नाही': {
      'mr': 'पाणी आले नाही',
      'hi': 'पानी नहीं आया',
      'en': 'No water'
    },
    'दस्तऐवज समस्या': {
      'mr': 'दस्तऐवज समस्या',
      'hi': 'दस्तावेज़ की समस्या',
      'en': 'Document problem'
    },
    'रस्त्याची समस्या': {
      'mr': 'रस्त्याची समस्या',
      'hi': 'सड़क की समस्या',
      'en': 'Road problem'
    },
    'गावातील समस्या येथे नोंदवू शकता.': {
      'mr': 'गावातील समस्या येथे नोंदवू शकता.',
      'hi': 'आप यहाँ गाँव की समस्याएँ दर्ज कर सकते हैं।',
      'en': 'You can report village problems here.'
    },
    'Refresh': {'mr': 'रीफ्रेश', 'hi': 'रीफ़्रेश', 'en': 'Refresh'},
    'एकूण': {'mr': 'एकूण', 'hi': 'कुल', 'en': 'Total'},
    'प्रलंबित': {'mr': 'प्रलंबित', 'hi': 'लंबित', 'en': 'Pending'},
    'कार्यवाही सुरू': {
      'mr': 'कार्यवाही सुरू',
      'hi': 'कार्यवाही जारी',
      'en': 'In progress'
    },
    'निराकरण झाले': {
      'mr': 'निराकरण झाले',
      'hi': 'समाधान हुआ',
      'en': 'Resolved'
    },
    'पूर्ण': {'mr': 'पूर्ण', 'hi': 'पूर्ण', 'en': 'Completed'},
    'तक्रारींची यादी': {
      'mr': 'तक्रारींची यादी',
      'hi': 'शिकायतों की सूची',
      'en': 'Complaint list'
    },
    'पुन्हा प्रयत्न करा': {
      'mr': 'पुन्हा प्रयत्न करा',
      'hi': 'फिर से प्रयास करें',
      'en': 'Try again'
    },
    'अजून कोणतीही तक्रार सेव्ह केलेली नाही.': {
      'mr': 'अजून कोणतीही तक्रार सेव्ह केलेली नाही.',
      'hi': 'अभी तक कोई शिकायत सहेजी नहीं गई है।',
      'en': 'No complaints have been saved yet.'
    },
    'या स्थितीतील तक्रार उपलब्ध नाही.': {
      'mr': 'या स्थितीतील तक्रार उपलब्ध नाही.',
      'hi': 'इस स्थिति में कोई शिकायत उपलब्ध नहीं है।',
      'en': 'No complaints with this status.'
    },
    'नमस्कार, नागरिक!': {
      'mr': 'नमस्कार, नागरिक!',
      'hi': 'नमस्ते, नागरिक!',
      'en': 'Hello, citizen!'
    },
    'तुमच्या तक्रारींचा आढावा': {
      'mr': 'तुमच्या तक्रारींचा आढावा',
      'hi': 'आपकी शिकायतों का सारांश',
      'en': 'Your complaint summary'
    },
    'तक्रारींची स्थिती येथे तपासा.': {
      'mr': 'तक्रारींची स्थिती येथे तपासा.',
      'hi': 'शिकायतों की स्थिति यहाँ देखें।',
      'en': 'Check complaint status here.'
    },
    'Location service बंद आहे. कृपया GPS सुरू करा.': {
      'mr': 'Location service बंद आहे. कृपया GPS सुरू करा.',
      'hi': 'लोकेशन सेवा बंद है। कृपया GPS चालू करें।',
      'en': 'Location services are off. Please enable GPS.'
    },
    'GPS permission मिळाली नाही. पुन्हा प्रयत्न करा.': {
      'mr': 'GPS permission मिळाली नाही. पुन्हा प्रयत्न करा.',
      'hi': 'GPS अनुमति नहीं मिली। फिर से प्रयास करें।',
      'en': 'GPS permission was not granted. Please try again.'
    },
    'Location permission कायमची बंद आहे. Device settings मधून permission सुरू करा.':
        {
      'mr':
          'Location permission कायमची बंद आहे. Device settings मधून permission सुरू करा.',
      'hi':
          'लोकेशन अनुमति स्थायी रूप से बंद है। डिवाइस सेटिंग्स में इसे चालू करें।',
      'en':
          'Location permission is permanently denied. Enable it in device settings.'
    },
    'कृपया समस्येचे ठिकाण लिहा.': {
      'mr': 'कृपया समस्येचे ठिकाण लिहा.',
      'hi': 'कृपया समस्या का स्थान लिखें।',
      'en': 'Please enter the problem location.'
    },
    'GPS Location': {
      'mr': 'GPS स्थान',
      'hi': 'GPS स्थान',
      'en': 'GPS Location'
    },
    'तुमचे ठिकाण निश्चित करा': {
      'mr': 'तुमचे ठिकाण निश्चित करा',
      'hi': 'अपना स्थान तय करें',
      'en': 'Confirm your location'
    },
    'तक्रारीचे योग्य ठिकाण नोंदवण्यासाठी GPS location मिळवा.': {
      'mr': 'तक्रारीचे योग्य ठिकाण नोंदवण्यासाठी GPS location मिळवा.',
      'hi': 'शिकायत का सही स्थान दर्ज करने के लिए GPS लोकेशन प्राप्त करें।',
      'en': 'Get your GPS location to record the complaint accurately.'
    },
    'Current GPS Location': {
      'mr': 'सध्याचे GPS स्थान',
      'hi': 'वर्तमान GPS स्थान',
      'en': 'Current GPS location'
    },
    'GPS location शोधत आहे...': {
      'mr': 'GPS location शोधत आहे...',
      'hi': 'GPS लोकेशन खोज रहे हैं...',
      'en': 'Finding GPS location...'
    },
    'GPS location मिळाली!': {
      'mr': 'GPS location मिळाली!',
      'hi': 'GPS लोकेशन मिल गई!',
      'en': 'GPS location found!'
    },
    'Latitude': {'mr': 'अक्षांश', 'hi': 'अक्षांश', 'en': 'Latitude'},
    'Longitude': {'mr': 'रेखांश', 'hi': 'देशांतर', 'en': 'Longitude'},
    'GPS location उपलब्ध नाही.': {
      'mr': 'GPS location उपलब्ध नाही.',
      'hi': 'GPS लोकेशन उपलब्ध नहीं है।',
      'en': 'GPS location is unavailable.'
    },
    'ठिकाणाची माहिती': {
      'mr': 'ठिकाणाची माहिती',
      'hi': 'स्थान की जानकारी',
      'en': 'Location details'
    },
    'GPS मिळाली नाही तर ठिकाण स्वतः लिहू शकता.': {
      'mr': 'GPS मिळाली नाही तर ठिकाण स्वतः लिहू शकता.',
      'hi': 'GPS न मिलने पर स्थान स्वयं लिख सकते हैं।',
      'en': 'If GPS is unavailable, enter the location manually.'
    },
    'तक्रार तपासा': {
      'mr': 'तक्रार तपासा',
      'hi': 'शिकायत जाँचें',
      'en': 'Review complaint'
    },
    'तुमची तक्रार तपासा': {
      'mr': 'तुमची तक्रार तपासा',
      'hi': 'अपनी शिकायत जाँचें',
      'en': 'Review your complaint'
    },
    'पुढे जाण्यापूर्वी तक्रारीतील माहिती बरोबर आहे का ते पाहा.': {
      'mr': 'पुढे जाण्यापूर्वी तक्रारीतील माहिती बरोबर आहे का ते पाहा.',
      'hi': 'आगे बढ़ने से पहले शिकायत की जानकारी सही है या नहीं जाँचें।',
      'en': 'Check that the complaint details are correct before continuing.'
    },
    'निवडलेली भाषा': {
      'mr': 'निवडलेली भाषा',
      'hi': 'चुनी गई भाषा',
      'en': 'Selected language'
    },
    'तुमची तक्रार येथे लिहा...': {
      'mr': 'तुमची तक्रार येथे लिहा...',
      'hi': 'अपनी शिकायत यहाँ लिखें...',
      'en': 'Write your complaint here...'
    },
    'काही शब्द चुकीचे आले असतील तर वरील मजकूर बदलू शकता.': {
      'mr': 'काही शब्द चुकीचे आले असतील तर वरील मजकूर बदलू शकता.',
      'hi': 'कुछ शब्द गलत आए हों तो ऊपर का पाठ बदल सकते हैं।',
      'en': 'Edit the text above if any words were recognized incorrectly.'
    },
    'कृपया तक्रारीचे वर्णन लिहा.': {
      'mr': 'कृपया तक्रारीचे वर्णन लिहा.',
      'hi': 'कृपया शिकायत का विवरण लिखें।',
      'en': 'Please enter a complaint description.'
    },
    'तक्रार Confirm करा': {
      'mr': 'तक्रारीची पुष्टी करा',
      'hi': 'शिकायत की पुष्टि करें',
      'en': 'Confirm complaint'
    },
    'मागे जा': {'mr': 'मागे जा', 'hi': 'वापस जाएँ', 'en': 'Go back'},
    'आवाजातून तक्रार': {
      'mr': 'आवाजातून तक्रार',
      'hi': 'आवाज़ से शिकायत',
      'en': 'Voice complaint'
    },
    'तुमची समस्या बोला': {
      'mr': 'तुमची समस्या बोला',
      'hi': 'अपनी समस्या बोलें',
      'en': 'Speak about your problem'
    },
    'निवडलेली भाषा:': {
      'mr': 'निवडलेली भाषा:',
      'hi': 'चुनी गई भाषा:',
      'en': 'Selected language:'
    },
    'ओळखलेला मजकूर': {
      'mr': 'ओळखलेला मजकूर',
      'hi': 'पहचाना गया पाठ',
      'en': 'Recognized text'
    },
    'उदा. पाणी आज आले नाही.': {
      'mr': 'उदा. पाणी आज आले नाही.',
      'hi': 'उदा. आज पानी नहीं आया।',
      'en': 'Example: The water did not come today.'
    },
    'वर्णनात वापरा': {
      'mr': 'वर्णनात वापरा',
      'hi': 'विवरण में उपयोग करें',
      'en': 'Use in description'
    },
    'माइक बटण दाबून तुमची समस्या सांगा.': {
      'mr': 'माइक बटण दाबून तुमची समस्या सांगा.',
      'hi': 'माइक बटन दबाकर अपनी समस्या बताएँ।',
      'en': 'Press the microphone button and describe your problem.'
    },
    'आवाज मिळाला नाही. पुन्हा प्रयत्न करा.': {
      'mr': 'आवाज मिळाला नाही. पुन्हा प्रयत्न करा.',
      'hi': 'आवाज़ नहीं मिली। फिर से प्रयास करें।',
      'en': 'No speech detected. Please try again.'
    },
    'मजकूर मिळाला. तपासून घ्या.': {
      'mr': 'मजकूर मिळाला. तपासून घ्या.',
      'hi': 'पाठ मिल गया। कृपया जाँचें।',
      'en': 'Text captured. Please review it.'
    },
    'माइक दाबून तुमची समस्या मराठीत सांगा.': {
      'mr': 'माइक दाबून तुमची समस्या मराठीत सांगा.',
      'hi': 'माइक दबाकर अपनी समस्या हिंदी में बताएँ।',
      'en': 'Press the microphone and describe your problem in English.'
    },
    'Speech recognition उपलब्ध नाही. Google speech service तपासा.': {
      'mr': 'Speech recognition उपलब्ध नाही. Google speech service तपासा.',
      'hi': 'स्पीच पहचान उपलब्ध नहीं है। Google speech service जाँचें।',
      'en': 'Speech recognition is unavailable. Check Google speech services.'
    },
    'आता स्पष्टपणे बोला...': {
      'mr': 'आता स्पष्टपणे बोला...',
      'hi': 'अब स्पष्ट बोलें...',
      'en': 'Speak clearly now...'
    },
    'तुमचे बोलणे ऐकत आहे...': {
      'mr': 'तुमचे बोलणे ऐकत आहे...',
      'hi': 'आपकी बात सुन रहे हैं...',
      'en': 'Listening to you...'
    },
    'मजकूर मिळत आहे. बोलणे पूर्ण झाल्यावर तपासा.': {
      'mr': 'मजकूर मिळत आहे. बोलणे पूर्ण झाल्यावर तपासा.',
      'hi': 'पाठ मिल रहा है। बोलना पूरा होने पर जाँचें।',
      'en': 'Capturing text. Review it when you finish speaking.'
    },
    'कृपया आधी तुमची समस्या बोला.': {
      'mr': 'कृपया आधी तुमची समस्या बोला.',
      'hi': 'कृपया पहले अपनी समस्या बोलें।',
      'en': 'Please describe your problem first.'
    },
    'तक्रार यशस्वी': {
      'mr': 'तक्रार यशस्वी',
      'hi': 'शिकायत सफल',
      'en': 'Complaint submitted'
    },
    'तक्रार यशस्वीरीत्या नोंदवली!': {
      'mr': 'तक्रार यशस्वीरीत्या नोंदवली!',
      'hi': 'शिकायत सफलतापूर्वक दर्ज हुई!',
      'en': 'Complaint submitted successfully!'
    },
    'तुमच्या समस्येची माहिती मिळाली आहे. पुढील कार्यवाहीसाठी तक्रारीचा तपशील जतन करा.':
        {
      'mr':
          'तुमच्या समस्येची माहिती मिळाली आहे. पुढील कार्यवाहीसाठी तक्रारीचा तपशील जतन करा.',
      'hi':
          'आपकी समस्या की जानकारी मिल गई है। आगे की कार्रवाई के लिए शिकायत का विवरण सुरक्षित रखें।',
      'en':
          'Your problem has been received. Keep the complaint details for follow-up.'
    },
    'तक्रार क्रमांक': {
      'mr': 'तक्रार क्रमांक',
      'hi': 'शिकायत संख्या',
      'en': 'Complaint number'
    },
    'हा प्रोटोटाइप आहे. तक्रार क्रमांक सध्या डेमोसाठी तयार केला जातो. प्रत्यक्ष नोंदणीसाठी backend जोडणे आवश्यक आहे.':
        {
      'mr':
          'हा प्रोटोटाइप आहे. तक्रार क्रमांक सध्या डेमोसाठी तयार केला जातो. प्रत्यक्ष नोंदणीसाठी backend जोडणे आवश्यक आहे.',
      'hi':
          'यह एक प्रोटोटाइप है। शिकायत संख्या अभी डेमो के लिए बनाई जाती है। वास्तविक पंजीकरण के लिए backend जोड़ना होगा।',
      'en':
          'This is a prototype. Complaint numbers are currently generated for the demo. A backend is required for actual registration.'
    },
    'मुख्य स्क्रीनवर जा': {
      'mr': 'मुख्य स्क्रीनवर जा',
      'hi': 'मुख्य स्क्रीन पर जाएँ',
      'en': 'Go to home screen'
    },
    'तक्रार क्रमांक निवडून कॉपी करता येईल.': {
      'mr': 'तक्रार क्रमांक निवडून कॉपी करता येईल.',
      'hi': 'शिकायत संख्या चुनकर कॉपी कर सकते हैं।',
      'en': 'Select and copy the complaint number.'
    },
    'तक्रार क्रमांक जतन करा': {
      'mr': 'तक्रार क्रमांक जतन करा',
      'hi': 'शिकायत संख्या सुरक्षित रखें',
      'en': 'Save complaint number'
    },
    'माहिती उपलब्ध नाही': {
      'mr': 'माहिती उपलब्ध नाही',
      'hi': 'जानकारी उपलब्ध नहीं है',
      'en': 'Information unavailable'
    },
    'पाणीपुरवठ्याची समस्या असल्यास समस्या नोंदवा हा पर्याय निवडा. ठिकाण आणि समस्या स्पष्ट लिहा. तक्रार क्रमांक जतन करून ठेवा.':
        {
      'mr':
          'पाणीपुरवठ्याची समस्या असल्यास समस्या नोंदवा हा पर्याय निवडा. ठिकाण आणि समस्या स्पष्ट लिहा. तक्रार क्रमांक जतन करून ठेवा.',
      'hi':
          'पानी की समस्या के लिए समस्या दर्ज करें चुनें। स्थान और समस्या स्पष्ट लिखें। शिकायत संख्या सुरक्षित रखें।',
      'en':
          'For water supply problems, choose Report a problem. Describe the location and issue clearly, and keep the complaint number.'
    },
    'दस्तऐवजासाठी ग्रामपंचायत कार्यालयात आवश्यक कागदपत्रे आणि कार्यालयीन वेळ यांची पुष्टी करा. तुमची अडचण असल्यास तक्रार नोंदवा.':
        {
      'mr':
          'दस्तऐवजासाठी ग्रामपंचायत कार्यालयात आवश्यक कागदपत्रे आणि कार्यालयीन वेळ यांची पुष्टी करा. तुमची अडचण असल्यास तक्रार नोंदवा.',
      'hi':
          'दस्तावेज़ों और कार्यालय समय की जानकारी ग्राम पंचायत कार्यालय से लें। समस्या हो तो शिकायत दर्ज करें।',
      'en':
          'Confirm required documents and office hours with the village council. Report a problem if you need help.'
    },
    'रस्त्याच्या समस्येसाठी समस्या नोंदवा हा पर्याय वापरा. रस्त्याचे ठिकाण आणि समस्येचे वर्णन द्या. शक्य असल्यास फोटोही जोडा.':
        {
      'mr':
          'रस्त्याच्या समस्येसाठी समस्या नोंदवा हा पर्याय वापरा. रस्त्याचे ठिकाण आणि समस्येचे वर्णन द्या. शक्य असल्यास फोटोही जोडा.',
      'hi':
          'सड़क की समस्या के लिए समस्या दर्ज करें चुनें। सड़क का स्थान और समस्या का विवरण दें। संभव हो तो फ़ोटो भी जोड़ें।',
      'en':
          'Choose Report a problem for a road issue. Describe the location and issue, and add a photo if possible.'
    },
    'तक्रार नोंदवण्यासाठी Home screen वरील “समस्या नोंदवा” निवडा. प्रकार, ठिकाण आणि समस्येचे वर्णन भरून सबमिट करा.':
        {
      'mr':
          'तक्रार नोंदवण्यासाठी Home screen वरील “समस्या नोंदवा” निवडा. प्रकार, ठिकाण आणि समस्येचे वर्णन भरून सबमिट करा.',
      'hi':
          'शिकायत दर्ज करने के लिए होम स्क्रीन पर “समस्या दर्ज करें” चुनें। प्रकार, स्थान और विवरण भरकर जमा करें।',
      'en':
          'Choose “Report a problem” on the home screen. Enter the type, location, and description, then submit.'
    },
    'नमस्कार! 😊 गावातील कोणत्या सेवेसाठी मदत हवी आहे? पाणीपुरवठा, रस्ते, दस्तऐवज किंवा तक्रारींबद्दल विचारा.':
        {
      'mr':
          'नमस्कार! 😊 गावातील कोणत्या सेवेसाठी मदत हवी आहे? पाणीपुरवठा, रस्ते, दस्तऐवज किंवा तक्रारींबद्दल विचारा.',
      'hi':
          'नमस्ते! 😊 गाँव की किस सेवा में मदद चाहिए? पानी, सड़क, दस्तावेज़ या शिकायत के बारे में पूछें।',
      'en':
          'Hello! 😊 Which village service do you need help with? Ask about water, roads, documents, or complaints.'
    },
    'तुमचा प्रश्न समजला. कृपया समस्या कोणत्या सेवेशी संबंधित आहे ते स्पष्ट लिहा—उदा. पाणीपुरवठा, रस्ते, दस्तऐवज किंवा तक्रार. ही सध्या प्राथमिक सहाय्यक सेवा आहे.':
        {
      'mr':
          'तुमचा प्रश्न समजला. कृपया समस्या कोणत्या सेवेशी संबंधित आहे ते स्पष्ट लिहा—उदा. पाणीपुरवठा, रस्ते, दस्तऐवज किंवा तक्रार. ही सध्या प्राथमिक सहाय्यक सेवा आहे.',
      'hi':
          'आपका प्रश्न समझ आया। कृपया बताएँ कि समस्या किस सेवा से जुड़ी है—जैसे पानी, सड़क, दस्तावेज़ या शिकायत। यह प्रारंभिक सहायक सेवा है।',
      'en':
          'I understand. Please clarify which service your problem concerns, such as water, roads, documents, or complaints. This is a basic assistant service.'
    },
    'विभाग': {'mr': 'विभाग', 'hi': 'विभाग', 'en': 'Department'},
    'पाणी पुरवठा विभाग': {
      'mr': 'पाणी पुरवठा विभाग',
      'hi': 'जल आपूर्ति विभाग',
      'en': 'Water supply department'
    },
    'वीज विभाग': {
      'mr': 'वीज विभाग',
      'hi': 'बिजली विभाग',
      'en': 'Electricity department'
    },
    'बांधकाम / रस्ते विभाग': {
      'mr': 'बांधकाम / रस्ते विभाग',
      'hi': 'निर्माण / सड़क विभाग',
      'en': 'Public works / roads department'
    },
    'स्वच्छता विभाग': {
      'mr': 'स्वच्छता विभाग',
      'hi': 'स्वच्छता विभाग',
      'en': 'Sanitation department'
    },
    'ग्रामपंचायत विभाग': {
      'mr': 'ग्रामपंचायत विभाग',
      'hi': 'ग्राम पंचायत विभाग',
      'en': 'Village council department'
    },
    'शिक्षण विभाग': {
      'mr': 'शिक्षण विभाग',
      'hi': 'शिक्षा विभाग',
      'en': 'Education department'
    },
    'सुरक्षा विभाग': {
      'mr': 'सुरक्षा विभाग',
      'hi': 'सुरक्षा विभाग',
      'en': 'Security department'
    },
    'कृषी विभाग': {
      'mr': 'कृषी विभाग',
      'hi': 'कृषि विभाग',
      'en': 'Agriculture department'
    },
    'आरोग्य विभाग': {
      'mr': 'आरोग्य विभाग',
      'hi': 'स्वास्थ्य विभाग',
      'en': 'Health department'
    },
    'जन्म प्रमाणपत्र': {
      'mr': 'जन्म प्रमाणपत्र',
      'hi': 'जन्म प्रमाण पत्र',
      'en': 'Birth Certificate'
    },
    'जात प्रमाणपत्र': {
      'mr': 'जात प्रमाणपत्र',
      'hi': 'जाति प्रमाण पत्र',
      'en': 'Caste Certificate'
    },
    'उत्पन्न प्रमाणपत्र': {
      'mr': 'उत्पन्न प्रमाणपत्र',
      'hi': 'आय प्रमाण पत्र',
      'en': 'Income Certificate'
    },
    'अधिवास प्रमाणपत्र': {
      'mr': 'अधिवास प्रमाणपत्र',
      'hi': 'निवास प्रमाण पत्र',
      'en': 'Domicile Certificate'
    },
    'रहिवासी प्रमाणपत्र': {
      'mr': 'रहिवासी प्रमाणपत्र',
      'hi': 'निवास प्रमाण पत्र',
      'en': 'Residence Certificate'
    },
    'मृत्यू प्रमाणपत्र': {
      'mr': 'मृत्यू प्रमाणपत्र',
      'hi': 'मृत्यु प्रमाण पत्र',
      'en': 'Death Certificate'
    },
    'विवाह प्रमाणपत्र': {
      'mr': 'विवाह प्रमाणपत्र',
      'hi': 'विवाह प्रमाण पत्र',
      'en': 'Marriage Certificate'
    },
    'रेशन कार्ड': {'mr': 'रेशन कार्ड', 'hi': 'राशन कार्ड', 'en': 'Ration Card'},
    'आधार कार्ड समस्या': {
      'mr': 'आधार कार्ड समस्या',
      'hi': 'आधार कार्ड समस्या',
      'en': 'Aadhaar Card Issue'
    },
    'इतर दस्तऐवज': {
      'mr': 'इतर दस्तऐवज',
      'hi': 'अन्य दस्तावेज़',
      'en': 'Other Documents'
    },
    'सर्व': {'mr': 'सर्व', 'hi': 'सभी', 'en': 'All'},
    'तक्रारी लोड करता आल्या नाहीत.': {
      'mr': 'तक्रारी लोड करता आल्या नाहीत.',
      'hi': 'शिकायतें लोड नहीं हो सकीं।',
      'en': 'Could not load complaints.'
    },
    'नमस्कार! मी ग्रामसक्षम AI सहाय्यक आहे. पाणीपुरवठा, रस्ते, दस्तऐवज किंवा ग्रामपंचायत सेवांबद्दल विचारा.':
        {
      'mr':
          'नमस्कार! मी ग्रामसक्षम AI सहाय्यक आहे. पाणीपुरवठा, रस्ते, दस्तऐवज किंवा ग्रामपंचायत सेवांबद्दल विचारा.',
      'hi':
          'नमस्ते! मैं ग्रामसक्षम AI सहायक हूँ। पानी, सड़क, दस्तावेज़ या ग्राम पंचायत सेवाओं के बारे में पूछें।',
      'en':
          'Hello! I am the GramSaksham AI assistant. Ask about water, roads, documents, or village council services.'
    },
    'माइक सुरू होत आहे...': {
      'mr': 'माइक सुरू होत आहे...',
      'hi': 'माइक शुरू हो रहा है...',
      'en': 'Starting microphone...'
    },
    'निवडलेल्या भाषेचा speech locale उपलब्ध नाही.': {
      'mr': 'निवडलेल्या भाषेचा speech locale उपलब्ध नाही.',
      'hi': 'चुनी गई भाषा का speech locale उपलब्ध नहीं है।',
      'en': 'A speech locale for the selected language is unavailable.'
    },
    'माइक सुरू झाला नाही. Permission आणि speech service तपासा.': {
      'mr': 'माइक सुरू झाला नाही. Permission आणि speech service तपासा.',
      'hi': 'माइक शुरू नहीं हुआ। अनुमति और speech service जाँचें।',
      'en':
          'The microphone did not start. Check permission and speech services.'
    },
    'मजकूर मिळाला नाही. पुन्हा प्रयत्न करा.': {
      'mr': 'मजकूर मिळाला नाही. पुन्हा प्रयत्न करा.',
      'hi': 'पाठ नहीं मिला। फिर से प्रयास करें।',
      'en': 'No text captured. Please try again.'
    },
    'Speech could not start': {
      'mr': 'Speech सुरू करता आले नाही',
      'hi': 'Speech शुरू नहीं हो सका',
      'en': 'Speech could not start'
    },
    'Microphone could not start': {
      'mr': 'माइक सुरू झाला नाही',
      'hi': 'माइक शुरू नहीं हुआ',
      'en': 'Microphone could not start'
    },
    'Speech service unavailable': {
      'mr':
          'Speech service उपलब्ध नाही. Emulator मधील Google speech service तपासा.',
      'hi':
          'Speech service उपलब्ध नहीं है। Emulator में Google speech service जाँचें।',
      'en':
          'Speech service unavailable. Check Google speech services in the emulator.'
    },
    'Speech error': {
      'mr': 'Speech error',
      'hi': 'वाणी पहचान त्रुटि',
      'en': 'Speech error'
    },
    'Report': {'mr': 'अहवाल', 'hi': 'रिपोर्ट', 'en': 'Report'},
    'Citizen Feedback': {
      'mr': 'नागरिक अभिप्राय',
      'hi': 'नागरिक प्रतिक्रिया',
      'en': 'Citizen Feedback'
    },
    'Your Voice Matters!': {
      'mr': 'तुमचा आवाज महत्त्वाचा आहे!',
      'hi': 'आपकी आवाज़ महत्वपूर्ण है!',
      'en': 'Your Voice Matters!'
    },
    'Help us improve village services by sharing your experience.': {
      'mr': 'तुमचा अनुभव सांगून गावातील सेवा सुधारण्यास मदत करा.',
      'hi': 'अपना अनुभव साझा करके गाँव की सेवाओं को बेहतर बनाने में मदद करें।',
      'en': 'Help us improve village services by sharing your experience.'
    },
    'Complaint ID': {
      'mr': 'तक्रार क्रमांक',
      'hi': 'शिकायत संख्या',
      'en': 'Complaint ID'
    },
    'Service Category': {
      'mr': 'सेवेचा प्रकार',
      'hi': 'सेवा की श्रेणी',
      'en': 'Service Category'
    },
    'How would you rate our service?': {
      'mr': 'आमच्या सेवेचे मूल्यांकन कसे कराल?',
      'hi': 'आप हमारी सेवा को कितनी रेटिंग देंगे?',
      'en': 'How would you rate our service?'
    },
    'Select your rating': {
      'mr': 'रेटिंग निवडा',
      'hi': 'अपनी रेटिंग चुनें',
      'en': 'Select your rating'
    },
    'How was your experience?': {
      'mr': 'तुमचा अनुभव कसा होता?',
      'hi': 'आपका अनुभव कैसा रहा?',
      'en': 'How was your experience?'
    },
    'Very Satisfied': {
      'mr': 'अत्यंत समाधानी',
      'hi': 'बहुत संतुष्ट',
      'en': 'Very Satisfied'
    },
    'Satisfied': {'mr': 'समाधानी', 'hi': 'संतुष्ट', 'en': 'Satisfied'},
    'Neutral': {'mr': 'तटस्थ', 'hi': 'सामान्य', 'en': 'Neutral'},
    'Dissatisfied': {'mr': 'असमाधानी', 'hi': 'असंतुष्ट', 'en': 'Dissatisfied'},
    'Additional Feedback (Optional)': {
      'mr': 'अतिरिक्त अभिप्राय (ऐच्छिक)',
      'hi': 'अतिरिक्त प्रतिक्रिया (वैकल्पिक)',
      'en': 'Additional Feedback (Optional)'
    },
    'Share your suggestions...': {
      'mr': 'तुमच्या सूचना लिहा...',
      'hi': 'अपने सुझाव लिखें...',
      'en': 'Share your suggestions...'
    },
    'Submit Feedback': {
      'mr': 'अभिप्राय पाठवा',
      'hi': 'प्रतिक्रिया भेजें',
      'en': 'Submit Feedback'
    },
    'Please select a star rating.': {
      'mr': 'कृपया स्टार रेटिंग निवडा.',
      'hi': 'कृपया स्टार रेटिंग चुनें।',
      'en': 'Please select a star rating.'
    },
    'Thank You!': {'mr': 'धन्यवाद!', 'hi': 'धन्यवाद!', 'en': 'Thank You!'},
    'Done': {'mr': 'पूर्ण', 'hi': 'हो गया', 'en': 'Done'},
    'Demo mode: feedback is not saved to a database.': {
      'mr': 'डेमो मोड: अभिप्राय डेटाबेसमध्ये जतन होत नाही.',
      'hi': 'डेमो मोड: प्रतिक्रिया डेटाबेस में सहेजी नहीं जाती।',
      'en': 'Demo mode: feedback is not saved to a database.'
    },
    'Action / Repair': {
      'mr': 'कार्यवाही / दुरुस्ती',
      'hi': 'कार्रवाई / मरम्मत',
      'en': 'Action / Repair'
    },
    'Action & Repair Management': {
      'mr': 'कार्यवाही आणि दुरुस्ती व्यवस्थापन',
      'hi': 'कार्रवाई और मरम्मत प्रबंधन',
      'en': 'Action & Repair Management'
    },
    'Record the work performed and update the complaint status.': {
      'mr': 'केलेल्या कामाची नोंद करा आणि तक्रारीची स्थिती अद्ययावत करा.',
      'hi': 'किए गए काम को दर्ज करें और शिकायत की स्थिति अपडेट करें।',
      'en': 'Record the work performed and update the complaint status.'
    },
    'Complaint Category': {
      'mr': 'तक्रारीचा प्रकार',
      'hi': 'शिकायत की श्रेणी',
      'en': 'Complaint Category'
    },
    'Village / Location': {
      'mr': 'गाव / ठिकाण',
      'hi': 'गाँव / स्थान',
      'en': 'Village / Location'
    },
    'Update Work Details': {
      'mr': 'कामाचा तपशील अद्ययावत करा',
      'hi': 'कार्य विवरण अपडेट करें',
      'en': 'Update Work Details'
    },
    'Type of Action': {
      'mr': 'कार्यवाहीचा प्रकार',
      'hi': 'कार्रवाई का प्रकार',
      'en': 'Type of Action'
    },
    'Repair Work': {
      'mr': 'दुरुस्तीचे काम',
      'hi': 'मरम्मत कार्य',
      'en': 'Repair Work'
    },
    'Inspection': {'mr': 'तपासणी', 'hi': 'निरीक्षण', 'en': 'Inspection'},
    'Maintenance': {'mr': 'देखभाल', 'hi': 'रखरखाव', 'en': 'Maintenance'},
    'Replacement': {'mr': 'बदलणे', 'hi': 'बदलना', 'en': 'Replacement'},
    'Other': {'mr': 'इतर', 'hi': 'अन्य', 'en': 'Other'},
    'Action Taken': {
      'mr': 'केलेली कार्यवाही',
      'hi': 'की गई कार्रवाई',
      'en': 'Action Taken'
    },
    'Describe the work completed or started...': {
      'mr': 'पूर्ण केलेल्या किंवा सुरू केलेल्या कामाचे वर्णन करा...',
      'hi': 'पूरा किए या शुरू किए गए काम का विवरण दें...',
      'en': 'Describe the work completed or started...'
    },
    'Please enter the action taken': {
      'mr': 'कृपया केलेली कार्यवाही लिहा',
      'hi': 'कृपया की गई कार्रवाई दर्ज करें',
      'en': 'Please enter the action taken'
    },
    'Responsible Officer': {
      'mr': 'जबाबदार अधिकारी',
      'hi': 'जिम्मेदार अधिकारी',
      'en': 'Responsible Officer'
    },
    'Enter officer name': {
      'mr': 'अधिकाऱ्याचे नाव लिहा',
      'hi': 'अधिकारी का नाम दर्ज करें',
      'en': 'Enter officer name'
    },
    'Current Work Status': {
      'mr': 'कामाची सध्याची स्थिती',
      'hi': 'कार्य की वर्तमान स्थिति',
      'en': 'Current Work Status'
    },
    'Completed': {'mr': 'पूर्ण', 'hi': 'पूर्ण', 'en': 'Completed'},
    'On Hold': {'mr': 'थांबवले', 'hi': 'रोक पर', 'en': 'On Hold'},
    'Additional Remarks (Optional)': {
      'mr': 'अतिरिक्त नोंदी (ऐच्छिक)',
      'hi': 'अतिरिक्त टिप्पणी (वैकल्पिक)',
      'en': 'Additional Remarks (Optional)'
    },
    'Add any extra information...': {
      'mr': 'अतिरिक्त माहिती लिहा...',
      'hi': 'अतिरिक्त जानकारी लिखें...',
      'en': 'Add any extra information...'
    },
    'Save Action Details': {
      'mr': 'कार्यवाहीचा तपशील जतन करा',
      'hi': 'कार्रवाई का विवरण सहेजें',
      'en': 'Save Action Details'
    },
    'Action details recorded for this demo.': {
      'mr': 'डेमोसाठी कार्यवाहीचा तपशील नोंदवला.',
      'hi': 'डेमो के लिए कार्रवाई का विवरण दर्ज किया गया।',
      'en': 'Action details recorded for this demo.'
    },
    'Demo mode: details are not saved to a database.': {
      'mr': 'डेमो मोड: तपशील डेटाबेसमध्ये जतन होत नाहीत.',
      'hi': 'डेमो मोड: विवरण डेटाबेस में सहेजे नहीं जाते।',
      'en': 'Demo mode: details are not saved to a database.'
    },
    'Assign Department': {
      'mr': 'विभाग नियुक्त करा',
      'hi': 'विभाग सौंपें',
      'en': 'Assign Department'
    },
    'Complaint Assignment': {
      'mr': 'तक्रार नियुक्ती',
      'hi': 'शिकायत आवंटन',
      'en': 'Complaint Assignment'
    },
    'Review the complaint and route it to the appropriate department.': {
      'mr': 'तक्रार तपासून योग्य विभागाकडे पाठवा.',
      'hi': 'शिकायत की समीक्षा करके सही विभाग को भेजें।',
      'en': 'Review the complaint and route it to the appropriate department.'
    },
    'Category': {'mr': 'प्रकार', 'hi': 'श्रेणी', 'en': 'Category'},
    'Location': {'mr': 'ठिकाण', 'hi': 'स्थान', 'en': 'Location'},
    'Description': {'mr': 'वर्णन', 'hi': 'विवरण', 'en': 'Description'},
    'Select Department': {
      'mr': 'विभाग निवडा',
      'hi': 'विभाग चुनें',
      'en': 'Select Department'
    },
    'Select a department': {
      'mr': 'विभाग निवडा',
      'hi': 'विभाग चुनें',
      'en': 'Select a department'
    },
    'Assigned Officer Name': {
      'mr': 'नियुक्त अधिकाऱ्याचे नाव',
      'hi': 'नियुक्त अधिकारी का नाम',
      'en': 'Assigned Officer Name'
    },
    'Complaint Priority': {
      'mr': 'तक्रारीची प्राथमिकता',
      'hi': 'शिकायत की प्राथमिकता',
      'en': 'Complaint Priority'
    },
    'Priority assessment': {
      'mr': 'प्राधान्य मूल्यांकन',
      'hi': 'प्राथमिकता आकलन',
      'en': 'Priority assessment'
    },
    'Priority score:': {
      'mr': 'प्राधान्य गुण:',
      'hi': 'प्राथमिकता स्कोर:',
      'en': 'Priority score:'
    },
    'System': {'mr': 'प्रणाली', 'hi': 'प्रणाली', 'en': 'System'},
    'Complaint severity factor': {
      'mr': 'तक्रारीची गंभीरता',
      'hi': 'शिकायत की गंभीरता',
      'en': 'Complaint severity factor'
    },
    'Urgency factor': {
      'mr': 'तातडीचा घटक',
      'hi': 'तात्कालिकता कारक',
      'en': 'Urgency factor'
    },
    'Waiting time factor': {
      'mr': 'प्रतीक्षा कालावधी घटक',
      'hi': 'प्रतीक्षा समय कारक',
      'en': 'Waiting time factor'
    },
    'Some priority factors were missing; neutral defaults were used.': {
      'mr': 'काही प्राधान्य घटक उपलब्ध नव्हते; तटस्थ मूल्ये वापरली.',
      'hi': 'कुछ प्राथमिकता कारक उपलब्ध नहीं थे; तटस्थ मान उपयोग किए गए।',
      'en': 'Some priority factors were missing; neutral defaults were used.'
    },
    'View priority history': {
      'mr': 'प्राधान्य इतिहास पहा',
      'hi': 'प्राथमिकता इतिहास देखें',
      'en': 'View priority history'
    },
    'Priority history': {
      'mr': 'प्राधान्य इतिहास',
      'hi': 'प्राथमिकता इतिहास',
      'en': 'Priority history'
    },
    'No priority history recorded': {
      'mr': 'प्राधान्य इतिहास नोंदवलेला नाही',
      'hi': 'कोई प्राथमिकता इतिहास दर्ज नहीं है',
      'en': 'No priority history recorded'
    },
    'Unable to load priority history': {
      'mr': 'प्राधान्य इतिहास लोड करता आला नाही',
      'hi': 'प्राथमिकता इतिहास लोड नहीं हो सका',
      'en': 'Unable to load priority history'
    },
    'Low': {'mr': 'कमी', 'hi': 'कम', 'en': 'Low'},
    'Medium': {'mr': 'मध्यम', 'hi': 'मध्यम', 'en': 'Medium'},
    'High': {'mr': 'उच्च', 'hi': 'उच्च', 'en': 'High'},
    'Urgent': {'mr': 'तातडीचे', 'hi': 'अत्यावश्यक', 'en': 'Urgent'},
    'Select priority': {
      'mr': 'प्राथमिकता निवडा',
      'hi': 'प्राथमिकता चुनें',
      'en': 'Select priority'
    },
    'Remarks (optional)': {
      'mr': 'नोंदी (ऐच्छिक)',
      'hi': 'टिप्पणी (वैकल्पिक)',
      'en': 'Remarks (optional)'
    },
    'Add assignment instructions': {
      'mr': 'नियुक्तीच्या सूचना लिहा',
      'hi': 'आवंटन संबंधी निर्देश लिखें',
      'en': 'Add assignment instructions'
    },
    'Assign Complaint': {
      'mr': 'तक्रार नियुक्त करा',
      'hi': 'शिकायत सौंपें',
      'en': 'Assign Complaint'
    },
    'Please select department and priority.': {
      'mr': 'कृपया विभाग आणि प्राथमिकता निवडा.',
      'hi': 'कृपया विभाग और प्राथमिकता चुनें।',
      'en': 'Please select department and priority.'
    },
    'Assignment Saved': {
      'mr': 'नियुक्ती जतन झाली',
      'hi': 'आवंटन सहेजा गया',
      'en': 'Assignment Saved'
    },
    'Verification Recorded': {
      'mr': 'पडताळणी नोंदवली',
      'hi': 'सत्यापन दर्ज किया गया',
      'en': 'Verification Recorded'
    },
    'Complaint Verification': {
      'mr': 'तक्रार पडताळणी',
      'hi': 'शिकायत सत्यापन',
      'en': 'Complaint Verification'
    },
    'Verify Completed Work': {
      'mr': 'पूर्ण झालेल्या कामाची पडताळणी करा',
      'hi': 'पूरा हुआ काम सत्यापित करें',
      'en': 'Verify Completed Work'
    },
    'Review the reported work and record the verification result.': {
      'mr': 'नोंदवलेल्या कामाची तपासणी करून पडताळणीचा निकाल नोंदवा.',
      'hi': 'रिपोर्ट किए गए काम की जाँच करके सत्यापन का परिणाम दर्ज करें।',
      'en': 'Review the reported work and record the verification result.'
    },
    'Verification Checklist': {
      'mr': 'पडताळणी तपासणीसूची',
      'hi': 'सत्यापन जाँच सूची',
      'en': 'Verification Checklist'
    },
    'Action details reviewed': {
      'mr': 'कार्यवाहीचा तपशील तपासला',
      'hi': 'कार्रवाई का विवरण जाँचा',
      'en': 'Action details reviewed'
    },
    'Complaint location checked': {
      'mr': 'तक्रारीचे ठिकाण तपासले',
      'hi': 'शिकायत का स्थान जाँचा',
      'en': 'Complaint location checked'
    },
    'Resolution quality assessed': {
      'mr': 'निराकरणाची गुणवत्ता तपासली',
      'hi': 'समाधान की गुणवत्ता जाँची',
      'en': 'Resolution quality assessed'
    },
    'Verification Result': {
      'mr': 'पडताळणीचा निकाल',
      'hi': 'सत्यापन का परिणाम',
      'en': 'Verification Result'
    },
    'Verified': {'mr': 'पडताळले', 'hi': 'सत्यापित', 'en': 'Verified'},
    'Rejected': {'mr': 'नाकारले', 'hi': 'अस्वीकृत', 'en': 'Rejected'},
    'Needs Rework': {
      'mr': 'पुन्हा काम आवश्यक',
      'hi': 'दोबारा काम आवश्यक',
      'en': 'Needs Rework'
    },
    'Work is completed satisfactorily': {
      'mr': 'काम समाधानकारक पूर्ण झाले आहे',
      'hi': 'काम संतोषजनक रूप से पूरा हुआ है',
      'en': 'Work is completed satisfactorily'
    },
    'Work does not meet requirements': {
      'mr': 'काम आवश्यक निकष पूर्ण करत नाही',
      'hi': 'काम आवश्यकताओं पर खरा नहीं उतरता',
      'en': 'Work does not meet requirements'
    },
    'Additional work is required': {
      'mr': 'अतिरिक्त काम आवश्यक आहे',
      'hi': 'अतिरिक्त काम आवश्यक है',
      'en': 'Additional work is required'
    },
    'Verification Remarks': {
      'mr': 'पडताळणी नोंदी',
      'hi': 'सत्यापन टिप्पणी',
      'en': 'Verification Remarks'
    },
    'Enter observations or feedback...': {
      'mr': 'निरीक्षण किंवा अभिप्राय लिहा...',
      'hi': 'अवलोकन या प्रतिक्रिया लिखें...',
      'en': 'Enter observations or feedback...'
    },
    'Submit Verification': {
      'mr': 'पडताळणी पाठवा',
      'hi': 'सत्यापन जमा करें',
      'en': 'Submit Verification'
    },
    'Demo mode: verification is not stored permanently.': {
      'mr': 'डेमो मोड: पडताळणी कायमस्वरूपी जतन होत नाही.',
      'hi': 'डेमो मोड: सत्यापन स्थायी रूप से सहेजा नहीं जाता।',
      'en': 'Demo mode: verification is not stored permanently.'
    },
    'Officer Dashboard': {
      'mr': 'अधिकारी डॅशबोर्ड',
      'hi': 'अधिकारी डैशबोर्ड',
      'en': 'Officer Dashboard'
    },
    'GramSaksham • Smart Village': {
      'mr': 'ग्रामसक्षम • स्मार्ट व्हिलेज',
      'hi': 'ग्रामसक्षम • स्मार्ट गाँव',
      'en': 'GramSaksham • Smart Village'
    },
    'No new notifications.': {
      'mr': 'नवीन सूचना नाहीत.',
      'hi': 'कोई नई सूचनाएँ नहीं हैं।',
      'en': 'No new notifications.'
    },
    'Complaint Overview': {
      'mr': 'तक्रारींचा आढावा',
      'hi': 'शिकायतों का सारांश',
      'en': 'Complaint Overview'
    },
    'Total Complaints': {
      'mr': 'एकूण तक्रारी',
      'hi': 'कुल शिकायतें',
      'en': 'Total Complaints'
    },
    'Citizen Complaints': {
      'mr': 'नागरिकांच्या तक्रारी',
      'hi': 'नागरिकों की शिकायतें',
      'en': 'Citizen Complaints'
    },
    'records': {'mr': 'नोंदी', 'hi': 'रिकॉर्ड', 'en': 'records'},
    'Demo data is displayed. Connect a backend to manage real village complaints.':
        {
      'mr':
          'डेमो माहिती दाखवली आहे. प्रत्यक्ष गावातील तक्रारी व्यवस्थापित करण्यासाठी backend जोडा.',
      'hi':
          'डेमो डेटा दिखाया गया है। वास्तविक गाँव की शिकायतों के प्रबंधन के लिए backend जोड़ें।',
      'en':
          'Demo data is displayed. Connect a backend to manage real village complaints.'
    },
    'नमस्कार, अधिकारी!': {
      'mr': 'नमस्कार, अधिकारी!',
      'hi': 'नमस्ते, अधिकारी!',
      'en': 'Hello, officer!'
    },
    'Manage village complaints and track their progress.': {
      'mr': 'गावातील तक्रारी व्यवस्थापित करा आणि त्यांची प्रगती पाहा.',
      'hi': 'गाँव की शिकायतों का प्रबंधन करें और उनकी प्रगति देखें।',
      'en': 'Manage village complaints and track their progress.'
    },
    'Priority': {'mr': 'प्राथमिकता', 'hi': 'प्राथमिकता', 'en': 'Priority'},
    'All': {'mr': 'सर्व', 'hi': 'सभी', 'en': 'All'},
    'General': {'mr': 'सामान्य', 'hi': 'सामान्य', 'en': 'General'},
    'Location:': {'mr': 'ठिकाण:', 'hi': 'स्थान:', 'en': 'Location:'},
    'Priority:': {'mr': 'प्राथमिकता:', 'hi': 'प्राथमिकता:', 'en': 'Priority:'},
    'No complaints found': {
      'mr': 'तक्रारी आढळल्या नाहीत',
      'hi': 'कोई शिकायत नहीं मिली',
      'en': 'No complaints found'
    },
    'Try selecting a different filter.': {
      'mr': 'वेगळा फिल्टर निवडून पाहा.',
      'hi': 'कोई दूसरा फ़िल्टर चुनकर देखें।',
      'en': 'Try selecting a different filter.'
    },
    'out of 5 stars': {
      'mr': 'पैकी ५ स्टार',
      'hi': 'में से ५ स्टार',
      'en': 'out of 5 stars'
    },
    'Village image not found.\nCheck the assets/images folder.': {
      'mr': 'गावाचे चित्र सापडले नाही.\nassets/images फोल्डर तपासा.',
      'hi': 'गाँव की तस्वीर नहीं मिली।\nassets/images फ़ोल्डर जाँचें।',
      'en': 'Village image not found.\nCheck the assets/images folder.'
    },
    'Please select a verification result.': {
      'mr': 'कृपया पडताळणीचा निकाल निवडा.',
      'hi': 'कृपया सत्यापन का परिणाम चुनें।',
      'en': 'Please select a verification result.'
    },
    'OK': {'mr': 'ठीक आहे', 'hi': 'ठीक है', 'en': 'OK'},
    'Water Supply Department': {
      'mr': 'पाणी पुरवठा विभाग',
      'hi': 'जल आपूर्ति विभाग',
      'en': 'Water Supply Department'
    },
    'Electricity Department': {
      'mr': 'वीज विभाग',
      'hi': 'बिजली विभाग',
      'en': 'Electricity Department'
    },
    'Roads and Public Works': {
      'mr': 'बांधकाम / रस्ते विभाग',
      'hi': 'निर्माण / सड़क विभाग',
      'en': 'Roads and Public Works'
    },
    'Sanitation Department': {
      'mr': 'स्वच्छता विभाग',
      'hi': 'स्वच्छता विभाग',
      'en': 'Sanitation Department'
    },
    'Health Department': {
      'mr': 'आरोग्य विभाग',
      'hi': 'स्वास्थ्य विभाग',
      'en': 'Health Department'
    },
    'Gram Panchayat': {
      'mr': 'ग्रामपंचायत',
      'hi': 'ग्राम पंचायत',
      'en': 'Gram Panchayat'
    },
    'Water Supply': {
      'mr': 'पाणीपुरवठा',
      'hi': 'जल आपूर्ति',
      'en': 'Water Supply'
    },
    'Road': {'mr': 'रस्ता', 'hi': 'सड़क', 'en': 'Road'},
    'Street Light': {
      'mr': 'पथदिवा',
      'hi': 'स्ट्रीट लाइट',
      'en': 'Street Light'
    },
    'Sanitation': {'mr': 'स्वच्छता', 'hi': 'स्वच्छता', 'en': 'Sanitation'},
    'Village Location': {
      'mr': 'गावाचे ठिकाण',
      'hi': 'गाँव का स्थान',
      'en': 'Village Location'
    },
    'AI तक्रार विश्लेषण': {
      'mr': 'AI तक्रार विश्लेषण',
      'hi': 'AI शिकायत विश्लेषण',
      'en': 'AI complaint analysis'
    },
    'विश्लेषण पूर्ण!': {
      'mr': 'विश्लेषण पूर्ण!',
      'hi': 'विश्लेषण पूरा!',
      'en': 'Analysis complete!'
    },
    'AI तक्रार तपासत आहे...': {
      'mr': 'AI तक्रार तपासत आहे...',
      'hi': 'AI शिकायत की जाँच कर रहा है...',
      'en': 'AI is reviewing the complaint...'
    },
    'तक्रार पुढील टप्प्यासाठी तयार आहे.': {
      'mr': 'तक्रार पुढील टप्प्यासाठी तयार आहे.',
      'hi': 'शिकायत अगले चरण के लिए तैयार है।',
      'en': 'The complaint is ready for the next step.'
    },
    'कृपया थोडा वेळ थांबा.': {
      'mr': 'कृपया थोडा वेळ थांबा.',
      'hi': 'कृपया थोड़ी देर प्रतीक्षा करें।',
      'en': 'Please wait a moment.'
    },
    'तक्रारीची माहिती तपासत आहोत': {
      'mr': 'तक्रारीची माहिती तपासत आहोत',
      'hi': 'शिकायत की जानकारी जाँच रहे हैं',
      'en': 'Checking complaint details'
    },
    'समस्येचा प्रकार ओळखत आहोत': {
      'mr': 'समस्येचा प्रकार ओळखत आहोत',
      'hi': 'समस्या का प्रकार पहचान रहे हैं',
      'en': 'Identifying problem type'
    },
    'विभाग निश्चित करत आहोत': {
      'mr': 'विभाग निश्चित करत आहोत',
      'hi': 'विभाग तय कर रहे हैं',
      'en': 'Identifying department'
    },
    'तक्रार नोंदणीसाठी तयार करत आहोत': {
      'mr': 'तक्रार नोंदणीसाठी तयार करत आहोत',
      'hi': 'शिकायत पंजीकरण के लिए तैयार कर रहे हैं',
      'en': 'Preparing complaint for registration'
    },
    'पुढील स्क्रीन उघडत आहे...': {
      'mr': 'पुढील स्क्रीन उघडत आहे...',
      'hi': 'अगली स्क्रीन खुल रही है...',
      'en': 'Opening the next screen...'
    },
    'तक्रार ऑटो सिंक': {
      'mr': 'तक्रार ऑटो सिंक',
      'hi': 'शिकायत ऑटो सिंक',
      'en': 'Complaint auto sync'
    },
    'सिंक प्रक्रिया पूर्ण!': {
      'mr': 'सिंक प्रक्रिया पूर्ण!',
      'hi': 'सिंक प्रक्रिया पूरी!',
      'en': 'Sync complete!'
    },
    'तक्रार सिंक होत आहे...': {
      'mr': 'तक्रार सिंक होत आहे...',
      'hi': 'शिकायत सिंक हो रही है...',
      'en': 'Syncing complaint...'
    },
    'ऑटो सिंक व्यवस्थापन': {
      'mr': 'ऑटो सिंक व्यवस्थापन',
      'hi': 'ऑटो सिंक प्रबंधन',
      'en': 'Auto sync management'
    },
    'आता AI विश्लेषणाच्या पुढील टप्प्यावर जा.': {
      'mr': 'आता AI विश्लेषणाच्या पुढील टप्प्यावर जा.',
      'hi': 'अब AI विश्लेषण के अगले चरण पर जाएँ।',
      'en': 'Continue to the next AI analysis step.'
    },
    'इंटरनेट उपलब्ध असल्याचे डेमो निवडा आणि तक्रार सिंक प्रक्रिया सुरू करा.': {
      'mr':
          'इंटरनेट उपलब्ध असल्याचे डेमो निवडा आणि तक्रार सिंक प्रक्रिया सुरू करा.',
      'hi': 'इंटरनेट उपलब्ध होने का डेमो चुनें और शिकायत सिंक शुरू करें।',
      'en': 'Simulate internet availability and start complaint sync.'
    },
    'सिंक स्थिती': {
      'mr': 'सिंक स्थिती',
      'hi': 'सिंक स्थिति',
      'en': 'Sync status'
    },
    'डेमो इंटरनेट उपलब्ध': {
      'mr': 'डेमो इंटरनेट उपलब्ध',
      'hi': 'डेमो इंटरनेट उपलब्ध',
      'en': 'Demo internet available'
    },
    'इंटरनेट उपलब्ध असल्याचे डेमो': {
      'mr': 'इंटरनेट उपलब्ध असल्याचे डेमो',
      'hi': 'इंटरनेट उपलब्ध होने का डेमो',
      'en': 'Simulate internet available'
    },
    'इंटरनेट उपलब्ध नाही असे डेमो': {
      'mr': 'इंटरनेट उपलब्ध नाही असे डेमो',
      'hi': 'इंटरनेट उपलब्ध न होने का डेमो',
      'en': 'Simulate internet unavailable'
    },
    'प्राप्त': {'mr': 'प्राप्त', 'hi': 'प्राप्त', 'en': 'Received'},
    'इंटरनेट': {'mr': 'इंटरनेट', 'hi': 'इंटरनेट', 'en': 'Internet'},
    'उपलब्ध': {'mr': 'उपलब्ध', 'hi': 'उपलब्ध', 'en': 'Available'},
    'उपलब्ध नाही': {
      'mr': 'उपलब्ध नाही',
      'hi': 'उपलब्ध नहीं',
      'en': 'Unavailable'
    },
    'प्रक्रिया सुरू': {
      'mr': 'प्रक्रिया सुरू',
      'hi': 'प्रक्रिया जारी',
      'en': 'In progress'
    },
    'प्रतीक्षेत': {'mr': 'प्रतीक्षेत', 'hi': 'प्रतीक्षा में', 'en': 'Waiting'},
    'तक्रारीचा सारांश': {
      'mr': 'तक्रारीचा सारांश',
      'hi': 'शिकायत का सारांश',
      'en': 'Complaint summary'
    },
    'प्रकार': {'mr': 'प्रकार', 'hi': 'प्रकार', 'en': 'Type'},
    'सिंक पूर्ण': {
      'mr': 'सिंक पूर्ण',
      'hi': 'सिंक पूरा',
      'en': 'Sync complete'
    },
    'सिंक होत आहे...': {
      'mr': 'सिंक होत आहे...',
      'hi': 'सिंक हो रहा है...',
      'en': 'Syncing...'
    },
    'आता सिंक करा': {
      'mr': 'आता सिंक करा',
      'hi': 'अभी सिंक करें',
      'en': 'Sync now'
    },
    'पुढे जा — AI विश्लेषण': {
      'mr': 'पुढे जा — AI विश्लेषण',
      'hi': 'आगे बढ़ें — AI विश्लेषण',
      'en': 'Continue — AI analysis'
    },
    'इंटरनेट उपलब्ध झाल्यावर पुन्हा प्रयत्न करा.': {
      'mr': 'इंटरनेट उपलब्ध झाल्यावर पुन्हा प्रयत्न करा.',
      'hi': 'इंटरनेट उपलब्ध होने पर फिर से प्रयास करें।',
      'en': 'Please try again when internet is available.'
    },
    'तुमची तक्रार सबमिट केल्यानंतर स्थिती पाहण्यासाठी माझ्या तक्रारी उघडा.': {
      'mr':
          'तुमची तक्रार सबमिट केल्यानंतर स्थिती पाहण्यासाठी माझ्या तक्रारी उघडा.',
      'hi':
          'शिकायत जमा करने के बाद उसकी स्थिति देखने के लिए मेरी शिकायतें खोलें।',
      'en':
          'Open My Complaints to check the status after you submit a complaint.'
    },
    'भाषा जतन करता आली नाही.': {
      'mr': 'भाषा जतन करता आली नाही.',
      'hi': 'भाषा सहेजी नहीं जा सकी।',
      'en': 'Could not save the selected language.'
    },
    'निवडलेल्या भाषेची speech सुविधा उपलब्ध नाही.': {
      'mr': 'निवडलेल्या भाषेची speech सुविधा उपलब्ध नाही.',
      'hi': 'चुनी गई भाषा की speech सुविधा उपलब्ध नहीं है।',
      'en': 'Speech recognition is unavailable for the selected language.'
    },
    'आवाजानंतर तक्रार': {
      'mr': 'आवाजानंतर तक्रार',
      'hi': 'आवाज़ से शिकायत',
      'en': 'Voice complaint'
    },
    'वापरलेले वाक्य': {
      'mr': 'वापरलेले वाक्य',
      'hi': 'इस वाक्य का उपयोग करें',
      'en': 'Use this text'
    },

    'लॉगिन यशस्वी झाले!': {
      'mr': 'लॉगिन यशस्वी झाले!',
      'hi': 'लॉगिन सफल रहा!',
      'en': 'Login successful!',
    },
    'नमस्कार': {
      'mr': 'नमस्कार',
      'hi': 'नमस्ते',
      'en': 'Hello',
    },
    'गावातील समस्यांवर त्वरित कार्यवाही करा व स्थिती अद्ययावत ठेवा.': {
      'mr': 'गावातील समस्यांवर त्वरित कार्यवाही करा व स्थिती अद्ययावत ठेवा.',
      'hi': 'गाँव की समस्याओं पर तुरंत कार्रवाई करें और स्थिति अपडेट रखें।',
      'en': 'Take swift action on village issues and keep status updated.',
    },
    'विभाग नियुक्ती': {
      'mr': 'विभाग नियुक्ती',
      'hi': 'विभाग असाइन करें',
      'en': 'Assign Department',
    },
    'कोणतीही तक्रार आढळली नाही': {
      'mr': 'कोणतीही तक्रार आढळली नाही',
      'hi': 'कोई शिकायत नहीं मिली',
      'en': 'No complaints found',
    },
    'वेगळा फिल्टर निवडून पहा.': {
      'mr': 'वेगळा फिल्टर निवडून पहा.',
      'hi': 'अलग फ़िल्टर चुनकर देखें।',
      'en': 'Try selecting a different filter.',
    },
    'In Progress': {
      'mr': 'कार्यवाही सुरू',
      'hi': 'प्रगति पर',
      'en': 'In Progress',
    },
    'Closed': {
      'mr': 'बंद',
      'hi': 'बंद',
      'en': 'Closed',
    },
    'Escalated': {
      'mr': 'वरिष्ठांकडे वर्ग',
      'hi': 'उच्च अधिकारी को प्रेषित',
      'en': 'Escalated',
    },
    'प्राधान्य:': {
      'mr': 'प्राधान्य:',
      'hi': 'प्राथमिकता:',
      'en': 'Priority:',
    },
    'संबंधित विभाग': {
      'mr': 'संबंधित विभाग',
      'hi': 'संबंधित विभाग',
      'en': 'Concerned Department',
    },
    'प्राधान्य स्तर': {
      'mr': 'प्राधान्य स्तर',
      'hi': 'प्राथमिकता स्तर',
      'en': 'Priority Level',
    },
    'नियुक्त अधिकारी (पर्यायी)': {
      'mr': 'नियुक्त अधिकारी (पर्यायी)',
      'hi': 'नामित अधिकारी (वैकल्पिक)',
      'en': 'Assigned Officer (Optional)',
    },
    'सद्यस्थिती निवडा': {
      'mr': 'सद्यस्थिती निवडा',
      'hi': 'वर्तमान स्थिति चुनें',
      'en': 'Select Status',
    },
    'अधिकारी टिप्पणी / शेरा': {
      'mr': 'अधिकारी टिप्पणी / शेरा',
      'hi': 'अधिकारी टिप्पणी / विवरण',
      'en': 'Officer Remarks / Notes',
    },
    'AI प्रणाली तक्रारीचे विश्लेषण करत आहे': {
      'mr': 'AI प्रणाली तक्रारीचे विश्लेषण करत आहे',
      'hi': 'AI प्रणाली शिकायत का विश्लेषण कर रही है',
      'en': 'AI system is analyzing the complaint',
    },
    'स्वयंचलित वर्गीकरण, प्राधान्य आणि विभाग निश्चिती सुरू आहे...': {
      'mr': 'स्वयंचलित वर्गीकरण, प्राधान्य आणि विभाग निश्चिती सुरू आहे...',
      'hi': 'स्वचालित वर्गीकरण, प्राथमिकता और विभाग निर्धारण जारी है...',
      'en': 'Automated classification, priority and department routing in progress...',
    },
    'तक्रार नोंदणी अयशस्वी': {
      'mr': 'तक्रार नोंदणी अयशस्वी',
      'hi': 'शिकायत पंजीकरण विफल',
      'en': 'Complaint Registration Failed',
    },
    'नागरिक प्रोफाइल': {
      'mr': 'नागरिक प्रोफाइल',
      'hi': 'नागरिक प्रोफाइल',
      'en': 'Citizen Profile',
    },
    'बंद करा': {
      'mr': 'बंद करा',
      'hi': 'बंद करें',
      'en': 'Close',
    },
    'लॉगआउट': {
      'mr': 'लॉगआउट',
      'hi': 'लॉगआउट',
      'en': 'Logout',
    },
    'नाव': {
      'mr': 'नाव',
      'hi': 'नाम',
      'en': 'Name',
    },
    'ईमेल': {
      'mr': 'ईमेल',
      'hi': 'ईमेल',
      'en': 'Email',
    },
    'मोबाइल': {
      'mr': 'मोबाइल',
      'hi': 'मोबाइल',
      'en': 'Mobile',
    },
    'गाव': {
      'mr': 'गाव',
      'hi': 'गाँव',
      'en': 'Village',
    },
    'प्रणाली सूचना': {
      'mr': 'प्रणाली सूचना',
      'hi': 'सिस्टम सूचना',
      'en': 'System Notification',
    },
    'तक्रार': {
      'mr': 'तक्रार',
      'hi': 'शिकायत',
      'en': 'Complaint',
    },
    'तक्रारींचा आढावा': {
      'mr': 'तक्रारींचा आढावा',
      'hi': 'शिकायतों की समीक्षा',
      'en': 'Complaints Overview',
    },
    'एकूण तक्रारी': {
      'mr': 'एकूण तक्रारी',
      'hi': 'कुल शिकायतें',
      'en': 'Total Complaints',
    },
    'नागरिकांच्या तक्रारी': {
      'mr': 'नागरिकांच्या तक्रारी',
      'hi': 'नागरिकों की शिकायतें',
      'en': 'Citizen Complaints',
    },
    'कार्यवाही / दुरुस्ती': {
      'mr': 'कार्यवाही / दुरुस्ती',
      'hi': 'कार्रवाई / मरम्मत',
      'en': 'Action / Repair',
    },
    'स्थान:': {
      'mr': 'स्थान:',
      'hi': 'स्थान:',
      'en': 'Location:',
    },
    'ईमेल किंवा मोबाईल नंबर': {
      'mr': 'ईमेल किंवा मोबाईल नंबर',
      'hi': 'ईमेल या मोबाइल नंबर',
      'en': 'Email or Mobile Number',
    },
    'ईमेल किंवा 10 अंकी मोबाईल नंबर टाका': {
      'mr': 'ईमेल किंवा 10 अंकी मोबाईल नंबर टाका',
      'hi': 'ईमेल या 10 अंकों का मोबाइल नंबर दर्ज करें',
      'en': 'Enter email or 10-digit mobile number',
    },
    'योग्य ईमेल किंवा 10 अंकी मोबाईल नंबर टाका': {
      'mr': 'योग्य ईमेल किंवा 10 अंकी मोबाईल नंबर टाका',
      'hi': 'मान्य ईमेल या 10 अंकों का मोबाइल नंबर दर्ज करें',
      'en': 'Enter valid email or 10-digit mobile number',
    },
    'Email or Mobile Number': {
      'mr': 'ईमेल किंवा मोबाईल नंबर',
      'hi': 'ईमेल या मोबाइल नंबर',
      'en': 'Email or Mobile Number',
    },
    'ईमेल पत्ता': {
      'mr': 'ईमेल पत्ता',
      'hi': 'ईमेल पता',
      'en': 'Email Address',
    },
    'तुमचा ईमेल पत्ता टाका (उदा. user@example.com)': {
      'mr': 'तुमचा ईमेल पत्ता टाका (उदा. user@example.com)',
      'hi': 'अपना ईमेल पता दर्ज करें (उदा. user@example.com)',
      'en': 'Enter your email address (e.g. user@example.com)',
    },
    'कृपया ईमेल पत्ता टाका': {
      'mr': 'कृपया ईमेल पत्ता टाका',
      'hi': 'कृपया ईमेल पता दर्ज करें',
      'en': 'Please enter email address',
    },
    'योग्य ईमेल पत्ता टाका': {
      'mr': 'योग्य ईमेल पत्ता टाका',
      'hi': 'मान्य ईमेल पता दर्ज करें',
      'en': 'Enter a valid email address',
    },
    'जिल्ह्याचे नाव': {
      'mr': 'जिल्ह्याचे नाव',
      'hi': 'जिले का नाम',
      'en': 'District Name',
    },
    'जिल्हा निवडा': {
      'mr': 'जिल्हा निवडा',
      'hi': 'जिला चुनें',
      'en': 'Select District',
    },
    'कृपया जिल्हा निवडा': {
      'mr': 'कृपया जिल्हा निवडा',
      'hi': 'कृपया जिला चुनें',
      'en': 'Please select district',
    },
    'प्रथम जिल्हा निवडा': {
      'mr': 'प्रथम जिल्हा निवडा',
      'hi': 'पहले जिला चुनें',
      'en': 'First select district',
    },
    'तालुक्याचे नाव': {
      'mr': 'तालुक्याचे नाव',
      'hi': 'तहसील/तालुका का नाम',
      'en': 'Taluka Name',
    },
    'तालुका निवडा': {
      'mr': 'तालुका निवडा',
      'hi': 'तहसील/तालुका चुनें',
      'en': 'Select Taluka',
    },
    'कृपया तालुका निवडा': {
      'mr': 'कृपया तालुका निवडा',
      'hi': 'कृपया तालुका चुनें',
      'en': 'Please select taluka',
    },
    'प्रथम तालुका निवडा': {
      'mr': 'प्रथम तालुका निवडा',
      'hi': 'पहले तालुका चुनें',
      'en': 'First select taluka',
    },
    'गाव निवडा': {
      'mr': 'गाव निवडा',
      'hi': 'गाँव चुनें',
      'en': 'Select Village',
    },
    'कृपया गाव निवडा': {
      'mr': 'कृपया गाव निवडा',
      'hi': 'कृपया गाँव चुनें',
      'en': 'Please select village',
    },
    'खाते तयार करा': {
      'mr': 'खाते तयार करा',
      'hi': 'खाता बनाएं',
      'en': 'Create Account',
    },
    'लॉगिन करा': {
      'mr': 'लॉगिन करा',
      'hi': 'लॉग इन करें',
      'en': 'Log In',
    },
    'नोंदणी करा': {
      'mr': 'नोंदणी करा',
      'hi': 'पंजीकरण करें',
      'en': 'Register',
    },
    'Registration successful! Please login.': {
      'mr': 'नोंदणी यशस्वी झाली! कृपया लॉगिन करा.',
      'hi': 'पंजीकरण सफल! कृपया लॉगिन करें।',
      'en': 'Registration successful! Please login.',
    },
    'लॉगिन त्रुटी': {
      'mr': 'लॉगिन त्रुटी',
      'hi': 'लॉगिन त्रुटि',
      'en': 'Login Error',
    },
    'खाते नाही?': {
      'mr': 'खाते नाही?',
      'hi': 'खाता नहीं है?',
      'en': "Don't have an account?",
    },


      '6-अंकी OTP': {
      'mr': '6-अंकी OTP',
      'hi': '6-अंकीय OTP',
      'en': '6-digit OTP',
    },
    'OTP पाठवला आहे:': {
      'mr': 'OTP पाठवला आहे:',
      'hi': 'OTP भेजा गया है:',
      'en': 'OTP has been sent to:',
    },
    'OTP पाठवा': {
      'mr': 'OTP पाठवा',
      'hi': 'OTP भेजें',
      'en': 'Send OTP',
    },
    'OTP बरोबर 6 अंकांचा असावा': {
      'mr': 'OTP बरोबर 6 अंकांचा असावा',
      'hi': 'OTP ठीक 6 अंकों का होना चाहिए',
      'en': 'OTP must be exactly 6 digits',
    },
    'OTP यशस्वीरित्या पाठवला आहे.': {
      'mr': 'OTP यशस्वीरित्या पाठवला आहे.',
      'hi': 'OTP सफलतापूर्वक भेज दिया गया है।',
      'en': 'OTP has been sent successfully.',
    },
    'नवीन OTP पाठवला गेला आहे.': {
      'mr': 'नवीन OTP पाठवला गेला आहे.',
      'hi': 'नया OTP भेज दिया गया है।',
      'en': 'New OTP has been sent.',
    },
    'पुन्हा पाठवा': {
      'mr': 'पुन्हा पाठवा',
      'hi': 'पुनः भेजें',
      'en': 'Resend OTP',
    },
    'नवीन पासवर्ड': {
      'mr': 'नवीन पासवर्ड',
      'hi': 'नया पासवर्ड',
      'en': 'New Password',
    },
    'नवीन पासवर्ड सेट करा': {
      'mr': 'नवीन पासवर्ड सेट करा',
      'hi': 'नया पासवर्ड सेट करें',
      'en': 'Set New Password',
    },
    'पासवर्ड यशस्वीरित्या बदलला!': {
      'mr': 'पासवर्ड यशस्वीरित्या बदलला!',
      'hi': 'पासवर्ड सफलतापूर्वक बदला गया!',
      'en': 'Password Reset Successfully!',
    },
    'पासवर्ड यशस्वीरित्या बदलला आहे. आता आपण लॉगिन करू शकता.': {
      'mr': 'पासवर्ड यशस्वीरित्या बदलला आहे. आता आपण लॉगिन करू शकता.',
      'hi': 'पासवर्ड सफलतापूर्वक बदल गया है। अब आप लॉगिन कर सकते हैं।',
      'en': 'Password reset successfully. You can now log in.',
    },
    'पासवर्ड रीसेट करा': {
      'mr': 'पासवर्ड रीसेट करा',
      'hi': 'पासवर्ड रीसेट करें',
      'en': 'Reset Password',
    },
    'पासवर्ड किमान 8 अक्षरांचा असावा': {
      'mr': 'पासवर्ड किमान 8 अक्षरांचा असावा',
      'hi': 'पासवर्ड कम से कम 8 अक्षरों का होना चाहिए',
      'en': 'Password must be at least 8 characters',
    },
    'पासवर्ड बदला': {
      'mr': 'पासवर्ड बदला',
      'hi': 'पासवर्ड बदलें',
      'en': 'Change Password',
    },
    'किमान 8 अक्षरे': {
      'mr': 'किमान 8 अक्षरे',
      'hi': 'कम से कम 8 अक्षर',
      'en': 'At least 8 characters',
    },
    'लॉगिन पृष्ठावर परत जा': {
      'mr': 'लॉगिन पृष्ठावर परत जा',
      'hi': 'लॉगिन पृष्ठ पर वापस जाएँ',
      'en': 'Back to Login',
    },
    'ईमेल द्वारे': {
      'mr': 'ईमेल द्वारे',
      'hi': 'ईमेल द्वारा',
      'en': 'Via Email',
    },
    'मोबाईल SMS द्वारे': {
      'mr': 'मोबाईल SMS द्वारे',
      'hi': 'मोबाइल SMS द्वारा',
      'en': 'Via Mobile SMS',
    },
    'नोंदणीकृत ईमेल पत्ता': {
      'mr': 'नोंदणीकृत ईमेल पत्ता',
      'hi': 'पंजीकृत ईमेल पता',
      'en': 'Registered Email Address',
    },
    'नोंदणीकृत मोबाईल नंबर': {
      'mr': 'नोंदणीकृत मोबाईल नंबर',
      'hi': 'पंजीकृत मोबाइल नंबर',
      'en': 'Registered Mobile Number',
    },
    'उदा. citizen@example.com': {
      'mr': 'उदा. citizen@example.com',
      'hi': 'उदा. citizen@example.com',
      'en': 'e.g. citizen@example.com',
    },
    'योग्य ईमेल पत्ता प्रविष्ट करा': {
      'mr': 'योग्य ईमेल पत्ता प्रविष्ट करा',
      'hi': 'सही ईमेल पता दर्ज करें',
      'en': 'Please enter a valid email address',
    },
    'कृपया १०-अंकी मोबाईल नंबर टाका': {
      'mr': 'कृपया १०-अंकी मोबाईल नंबर टाका',
      'hi': 'कृपया १०-अंकीय मोबाइल नंबर दर्ज करें',
      'en': 'Please enter a 10-digit mobile number',
    },
    'योग्य १०-अंकी भारतीय मोबाईल नंबर प्रविष्ट करा': {
      'mr': 'योग्य १०-अंकी भारतीय मोबाईल नंबर प्रविष्ट करा',
      'hi': 'सही १०-अंकीय भारतीय मोबाइल नंबर दर्ज करें',
      'en': 'Please enter a valid 10-digit Indian mobile number',
    },
    'आपला नोंदणीकृत ईमेल किंवा मोबाईल नंबर निवडा. आम्ही पडताळणीसाठी 6-अंकी OTP पाठवू.': {
      'mr': 'आपला नोंदणीकृत ईमेल किंवा मोबाईल नंबर निवडा. आम्ही पडताळणीसाठी 6-अंकी OTP पाठवू.',
      'hi': 'अपना पंजीकृत ईमेल या मोबाइल नंबर चुनें। हम सत्यापन के लिए 6-अंकीय OTP भेजेंगे।',
      'en': 'Choose your registered email or mobile number. We will send a 6-digit OTP for verification.',
    },
    'आपल्या खात्यावर पाठवलेला 6-अंकी OTP टाका आणि नवीन पासवर्ड तयार करा.': {
      'mr': 'आपल्या खात्यावर पाठवलेला 6-अंकी OTP टाका आणि नवीन पासवर्ड तयार करा.',
      'hi': 'अपने खाते पर भेजा गया 6-अंकीय OTP दर्ज करें और नया पासवर्ड बनाएं।',
      'en': 'Enter the 6-digit OTP sent to your account and create a new password.',
    },
    'सर्व्हरशी संपर्क होऊ शकला नाही. आपले इंटरनेट कनेक्शन तपासा.': {
      'mr': 'सर्व्हरशी संपर्क होऊ शकला नाही. आपले इंटरनेट कनेक्शन तपासा.',
      'hi': 'सर्वर से संपर्क नहीं हो सका। अपना इंटरनेट कनेक्शन जांचें।',
      'en': 'Unable to connect to server. Please check your internet connection.',
    },
    'कृपया 6-अंकी OTP टाका': {
      'mr': 'कृपया 6-अंकी OTP टाका',
      'hi': 'कृपया 6-अंकीय OTP दर्ज करें',
      'en': 'Please enter 6-digit OTP',
    },
    'बदला': {
      'mr': 'बदला',
      'hi': 'बदलें',
      'en': 'Edit',
    },
    'शासकीय दाखले / प्रमाणपत्रे': {
      'mr': 'शासकीय दाखले / प्रमाणपत्रे',
      'hi': 'सरकारी प्रमाण पत्र / सेवाएँ',
      'en': 'Government Certificates',
    },
    'शासकीय दाखले व सेवा (Documents)': {
      'mr': 'शासकीय दाखले व सेवा (Documents)',
      'hi': 'सरकारी प्रमाण पत्र और सेवाएँ',
      'en': 'Government Certificates & Services',
    },
    'शासकीय सेवा व दाखले': {
      'mr': 'शासकीय सेवा व दाखले',
      'hi': 'सरकारी सेवाएँ और प्रमाण पत्र',
      'en': 'Government Services & Certificates',
    },
    'अधिकृत शासकीय प्रमाणपत्रे': {
      'mr': 'अधिकृत शासकीय प्रमाणपत्रे',
      'hi': 'अधिकृत सरकारी प्रमाण पत्र',
      'en': 'Official Government Certificates',
    },
    'आपले सरकार व ग्रामपंचायत सेवा अंतर्गत दाखल्यांसाठी थेट अर्ज करा.': {
      'mr': 'आपले सरकार व ग्रामपंचायत सेवा अंतर्गत दाखल्यांसाठी थेट अर्ज करा.',
      'hi': 'आपले सरकार और ग्राम पंचायत सेवाओं के तहत सीधे प्रमाण पत्रों के लिए आवेदन करें।',
      'en': 'Apply directly for certificates under Aaple Sarkar and Gram Panchayat services.',
    },
    'दाखला शोधा (उदा. उत्पन्न, जात, रेशन)...': {
      'mr': 'दाखला शोधा (उदा. उत्पन्न, जात, रेशन)...',
      'hi': 'प्रमाण पत्र खोजें (उदा. आय, जाति, राशन)...',
      'en': 'Search certificate (e.g. Income, Caste, Ration)...',
    },
    'कोणताही दाखला आढळला नाही.': {
      'mr': 'कोणताही दाखला आढळला नाही.',
      'hi': 'कोई प्रमाण पत्र नहीं मिला।',
      'en': 'No certificates found.',
    },
    'दाखल्यासाठी अर्ज करा (Apply Now)': {
      'mr': 'दाखल्यासाठी अर्ज करा (Apply Now)',
      'hi': 'प्रमाण पत्र के लिए आवेदन करें (Apply Now)',
      'en': 'Apply for Certificate (Apply Now)',
    },
    'शासकीय शुल्क': {
      'mr': 'शासकीय शुल्क',
      'hi': 'सरकारी शुल्क',
      'en': 'Government Fee',
    },
    'वितरण कालावधी': {
      'mr': 'वितरण कालावधी',
      'hi': 'वितरण समय',
      'en': 'Processing Time',
    },
    'फायदे व उपयोग': {
      'mr': 'फायदे व उपयोग',
      'hi': 'लाभ और उपयोग',
      'en': 'Benefits & Uses',
    },
    'पात्रता निकष': {
      'mr': 'पात्रता निकष',
      'hi': 'पात्रता मापदंड',
      'en': 'Eligibility Criteria',
    },
    'अनिवार्य कागदपत्रे': {
      'mr': 'अनिवार्य कागदपत्रे',
      'hi': 'अनिवार्य दस्तावेज़',
      'en': 'Mandatory Documents',
    },
    'पर्यायी कागदपत्रे (लागू असल्यास)': {
      'mr': 'पर्यायी कागदपत्रे (लागू असल्यास)',
      'hi': 'वैकल्पिक दस्तावेज़ (यदि लागू हो)',
      'en': 'Optional Documents (if applicable)',
    },
    'अर्ज करण्याची पद्धत': {
      'mr': 'अर्ज करण्याची पद्धत',
      'hi': 'आवेदन की प्रक्रिया',
      'en': 'Application Procedure',
    },
    'अधिकृत शासकीय पोर्टल': {
      'mr': 'अधिकृत शासकीय पोर्टल',
      'hi': 'आधिकारिक सरकारी पोर्टल',
      'en': 'Official Government Portal',
    },
    'तपासा': {
      'mr': 'तपासा',
      'hi': 'जाँचें',
      'en': 'View',
    },
    'अनिवार्य': {
      'mr': 'अनिवार्य',
      'hi': 'अनिवार्य',
      'en': 'Mandatory',
    },
    'पर्यायी': {
      'mr': 'पर्यायी',
      'hi': 'वैकल्पिक',
      'en': 'Optional',
    },
    'शासकीय पोर्टल लिंक कॉपी करा': {
      'mr': 'शासकीय पोर्टल लिंक कॉपी करा',
      'hi': 'सरकारी पोर्टल लिंक कॉपी करें',
      'en': 'Copy Government Portal Link',
    },
    'महाराष्ट्र शासनाचे अधिकृत आपले सरकार पोर्टल:': {
      'mr': 'महाराष्ट्र शासनाचे अधिकृत आपले सरकार पोर्टल:',
      'hi': 'महाराष्ट्र शासन का आधिकारिक आपले सरकार पोर्टल:',
      'en': 'Govt of Maharashtra Official Aaple Sarkar Portal:',
    },
    'लिंक कॉपी करा': {
      'mr': 'लिंक कॉपी करा',
      'hi': 'लिंक कॉपी करें',
      'en': 'Copy Link',
    },
    'पोर्टल लिंक कॉपी केली.': {
      'mr': 'पोर्टल लिंक कॉपी केली.',
      'hi': 'पोर्टल लिंक कॉपी हो गई।',
      'en': 'Portal link copied to clipboard.',
    },
    'ठीक आहे': {
      'mr': 'ठीक आहे',
      'hi': 'ठीक है',
      'en': 'OK',
    },
    'दाखल्यासाठी अर्ज': {
      'mr': 'दाखल्यासाठी अर्ज',
      'hi': 'प्रमाण पत्र आवेदन',
      'en': 'Certificate Application',
    },
    'अर्ज दाखल करा (Submit)': {
      'mr': 'अर्ज दाखल करा (Submit)',
      'hi': 'आवेदन जमा करें (Submit)',
      'en': 'Submit Application',
    },
    'पुढे चला': {
      'mr': 'पुढे चला',
      'hi': 'आगे बढ़ें',
      'en': 'Continue',
    },
    'मागे': {
      'mr': 'मागे',
      'hi': 'पीछे',
      'en': 'Back',
    },
    'काढून टाका': {
      'mr': 'काढून टाका',
      'hi': 'हटाएँ',
      'en': 'Remove',
    },
    'फाइल निवडा (Upload)': {
      'mr': 'फाइल निवडा (Upload)',
      'hi': 'फ़ाइल चुनें (Upload)',
      'en': 'Upload File',
    },
    'गॅलरीतून फोटो निवडा (JPG/PNG)': {
      'mr': 'गॅलरीतून फोटो निवडा (JPG/PNG)',
      'hi': 'गैलरी से फ़ोटो चुनें (JPG/PNG)',
      'en': 'Choose Photo from Gallery (JPG/PNG)',
    },
    'दस्तऐवज फाइल निवडा (PDF)': {
      'mr': 'दस्तऐवज फाइल निवडा (PDF)',
      'hi': 'दस्तावेज़ फ़ाइल चुनें (PDF)',
      'en': 'Select Document File (PDF)',
    },
    'फाइलचा आकार 5MB पेक्षा कमी असावा.': {
      'mr': 'फाइलचा आकार 5MB पेक्षा कमी असावा.',
      'hi': 'फ़ाइल का आकार 5MB से कम होना चाहिए।',
      'en': 'File size must be under 5MB.',
    },
    'कृपया अनिवार्य कागदपत्र अपलोड करा:': {
      'mr': 'कृपया अनिवार्य कागदपत्र अपलोड करा:',
      'hi': 'कृपया अनिवार्य दस्तावेज़ अपलोड करें:',
      'en': 'Please upload mandatory document:',
    },
    'कृपया ही माहिती भरा.': {
      'mr': 'कृपया ही माहिती भरा.',
      'hi': 'कृपया यह जानकारी भरें।',
      'en': 'Please fill in this information.',
    },
    'अर्ज यशस्वीरित्या दाखल झाला!': {
      'mr': 'अर्ज यशस्वीरित्या दाखल झाला!',
      'hi': 'आवेदन सफलतापूर्वक जमा हो गया!',
      'en': 'Application Submitted Successfully!',
    },
    'अर्ज संदर्भ क्रमांक (Ref No):': {
      'mr': 'अर्ज संदर्भ क्रमांक (Ref No):',
      'hi': 'आवेदन संदर्भ संख्या (Ref No):',
      'en': 'Application Ref No:',
    },
    'अर्ज संदर्भ क्रमांक:': {
      'mr': 'अर्ज संदर्भ क्रमांक:',
      'hi': 'आवेदन संदर्भ संख्या:',
      'en': 'Application Reference No:',
    },
    'आपला अर्ज ग्रामपंचायत व महसूल विभागाकडे पडताळणीसाठी पाठवण्यात आला आहे. आपण आपले सरकार पोर्टलवरूनही स्थिती तपासू शकता.': {
      'mr': 'आपला अर्ज ग्रामपंचायत व महसूल विभागाकडे पडताळणीसाठी पाठवण्यात आला आहे. आपण आपले सरकार पोर्टलवरूनही स्थिती तपासू शकता.',
      'hi': 'आपका आवेदन सत्यापन के लिए ग्राम पंचायत और राजस्व विभाग को भेज दिया गया है। आप आपले सरकार पोर्टल से भी स्थिति देख सकते हैं।',
      'en': 'Your application has been submitted to the Gram Panchayat and Revenue Department. You can also track status on Aaple Sarkar portal.',
    },
    'माझे अर्ज पहा (Track)': {
      'mr': 'माझे अर्ज पहा (Track)',
      'hi': 'मेरे आवेदन देखें (Track)',
      'en': 'View My Applications (Track)',
    },
    'अर्जदाराचे पूर्ण नाव': {
      'mr': 'अर्जदाराचे पूर्ण नाव',
      'hi': 'आवेदक का पूरा नाम',
      'en': 'Applicant Full Name',
    },
    'मोबाईल क्रमांक': {
      'mr': 'मोबाईल क्रमांक',
      'hi': 'मोबाइल नंबर',
      'en': 'Mobile Number',
    },
    'ईमेल (पर्यायी)': {
      'mr': 'ईमेल (पर्यायी)',
      'hi': 'ईमेल (वैकल्पिक)',
      'en': 'Email (Optional)',
    },
    'दाखल्याचे प्रयोजन (उदा. शिष्यवृत्ती / प्रवेश / रेशन कार्ड)': {
      'mr': 'दाखल्याचे प्रयोजन (उदा. शिष्यवृत्ती / प्रवेश / रेशन कार्ड)',
      'hi': 'प्रमाण पत्र का उद्देश्य (उदा. छात्रवृत्ति / प्रवेश / राशन कार्ड)',
      'en': 'Purpose of Certificate (e.g. Scholarship / Admission)',
    },
    'दाखल्याचे प्रयोजन (उदा. शैक्षणिक प्रवेश / सरकारी नोकरी)': {
      'mr': 'दाखल्याचे प्रयोजन (उदा. शैक्षणिक प्रवेश / सरकारी नोकरी)',
      'hi': 'प्रमाण पत्र का उद्देश्य (उदा. शैक्षिक प्रवेश / सरकारी नौकरी)',
      'en': 'Purpose of Certificate (e.g. Admission / Job)',
    },
    'प्रवर्ग (SC / ST / VJNT / OBC / SBC / SEBC)': {
      'mr': 'प्रवर्ग (SC / ST / VJNT / OBC / SBC / SEBC)',
      'hi': 'वर्ग (SC / ST / VJNT / OBC / SBC / SEBC)',
      'en': 'Category (SC / ST / VJNT / OBC / SBC / SEBC)',
    },
    'पोटजात / जातीचे नाव': {
      'mr': 'पोटजात / जातीचे नाव',
      'hi': 'उपजाति / जाति का नाम',
      'en': 'Sub-caste / Caste Name',
    },
    'मूळ गाव व जिल्हा (मानक दिनांकाचा पत्ता)': {
      'mr': 'मूळ गाव व जिल्हा (मानक दिनांकाचा पत्ता)',
      'hi': 'मूल गाँव और ज़िला',
      'en': 'Native Village and District',
    },
    'महाराष्ट्रात वास्तव्याची वर्षे (किमान १५ वर्षे)': {
      'mr': 'महाराष्ट्रात वास्तव्याची वर्षे (किमान १५ वर्षे)',
      'hi': 'महाराष्ट्र में निवास के वर्ष (न्यूनतम 15 वर्ष)',
      'en': 'Years of Residence in Maharashtra (Min 15 Years)',
    },
    'मुलाचे / मुलीचे पूर्ण नाव': {
      'mr': 'मुलाचे / मुलीचे पूर्ण नाव',
      'hi': 'बच्चे / बच्ची का पूरा नाम',
      'en': 'Full Name of Child',
    },
    'जन्म दिनांक (DD-MM-YYYY)': {
      'mr': 'जन्म दिनांक (DD-MM-YYYY)',
      'hi': 'जन्म तिथि (DD-MM-YYYY)',
      'en': 'Date of Birth (DD-MM-YYYY)',
    },
    'जन्माचे ठिकाण (घर / रुग्णालय)': {
      'mr': 'जन्माचे ठिकाण (घर / रुग्णालय)',
      'hi': 'जन्म स्थान (घर / अस्पताल)',
      'en': 'Place of Birth (Home / Hospital)',
    },
    'वडिलांचे पूर्ण नाव': {
      'mr': 'वडिलांचे पूर्ण नाव',
      'hi': 'पिता का पूरा नाम',
      'en': 'Father\'s Full Name',
    },
    'आईचे पूर्ण नाव': {
      'mr': 'आईचे पूर्ण नाव',
      'hi': 'माता का पूरा नाम',
      'en': 'Mother\'s Full Name',
    },
    'मयत व्यक्तीचे पूर्ण नाव': {
      'mr': 'मयत व्यक्तीचे पूर्ण नाव',
      'hi': 'मृतक का पूरा नाम',
      'en': 'Full Name of Deceased',
    },
    'मृत्यूची तारीख (DD-MM-YYYY)': {
      'mr': 'मृत्यूची तारीख (DD-MM-YYYY)',
      'hi': 'मृत्यु तिथि (DD-MM-YYYY)',
      'en': 'Date of Death (DD-MM-YYYY)',
    },
    'मृत्यूचे ठिकाण व नातेसंबंध': {
      'mr': 'मृत्यूचे ठिकाण व नातेसंबंध',
      'hi': 'मृत्यु का स्थान एवं संबंध',
      'en': 'Place of Death & Relation',
    },
    'अपेक्षित रेशन कार्ड प्रकार (BPL / APL / अंत्योदय)': {
      'mr': 'अपेक्षित रेशन कार्ड प्रकार (BPL / APL / अंत्योदय)',
      'hi': 'अपेक्षित राशन कार्ड प्रकार (BPL / APL / अंत्योदय)',
      'en': 'Desired Ration Card Type (BPL / APL / Antyodaya)',
    },
    'कुटुंबातील एकूण सदस्य संख्या': {
      'mr': 'कुटुंबातील एकूण सदस्य संख्या',
      'hi': 'परिवार में कुल सदस्यों की संख्या',
      'en': 'Total Family Members',
    },
    'कुटुंबाचे वार्षिक उत्पन्न (रुपयांत)': {
      'mr': 'कुटुंबाचे वार्षिक उत्पन्न (रुपयांत)',
      'hi': 'परिवार की वार्षिक आय (रुपयों में)',
      'en': 'Annual Family Income (in INR)',
    },
    'अर्ज तपशील / शेरा': {
      'mr': 'अर्ज तपशील / शेरा',
      'hi': 'आवेदन विवरण / टिप्पणी',
      'en': 'Application Details / Remarks',
    },
    'अर्ज दाखल केल्यानंतर ग्रामसक्षम प्रणालीवरून अधिकृत संदर्भ क्रमांक प्राप्त होईल व तो संबंधित विभागाकडे पाठवला जाईल.': {
      'mr': 'अर्ज दाखल केल्यानंतर ग्रामसक्षम प्रणालीवरून अधिकृत संदर्भ क्रमांक प्राप्त होईल व तो संबंधित विभागाकडे पाठवला जाईल.',
      'hi': 'आवेदन जमा करने के बाद ग्रामसक्षम से आधिकारिक संदर्भ संख्या प्राप्त होगी और इसे संबंधित विभाग को भेजा जाएगा।',
      'en': 'Upon submission, you will receive an official reference number and your application will be routed to the respective department.',
    },
    'माझे अर्ज': {
      'mr': 'माझे अर्ज',
      'hi': 'मेरे आवेदन',
      'en': 'My Applications',
    },
    'माझे शासकीय अर्ज (My Applications)': {
      'mr': 'माझे शासकीय अर्ज (My Applications)',
      'hi': 'मेरे सरकारी आवेदन',
      'en': 'My Government Applications',
    },
    'माझे दाखल केलेले अर्ज तपासा (Track Applications)': {
      'mr': 'माझे दाखल केलेले अर्ज तपासा (Track Applications)',
      'hi': 'मेरे जमा किए गए आवेदन ट्रैक करें',
      'en': 'Track My Submitted Applications',
    },
    'अद्याप कोणताही अर्ज दाखल केलेला नाही.': {
      'mr': 'अद्याप कोणताही अर्ज दाखल केलेला नाही.',
      'hi': 'अभी तक कोई आवेदन जमा नहीं किया गया है।',
      'en': 'No applications submitted yet.',
    },
    'दाखल दिनांक': {
      'mr': 'दाखल दिनांक',
      'hi': 'जमा तिथि',
      'en': 'Submission Date',
    },
    'जोडलेली कागदपत्रे:': {
      'mr': 'जोडलेली कागदपत्रे:',
      'hi': 'संलग्न दस्तावेज़:',
      'en': 'Attached Documents:',
    },
    'कागदपत्रे जोडलेली नाहीत.': {
      'mr': 'कागदपत्रे जोडलेली नाहीत.',
      'hi': 'कोई दस्तावेज़ संलग्न नहीं है।',
      'en': 'No documents attached.',
    },
    'प्रगती पहा': {
      'mr': 'प्रगती पहा',
      'hi': 'प्रगति देखें',
      'en': 'View Progress',
    },
    'प्रगतीचा टप्पा (Tracking Timeline)': {
      'mr': 'प्रगतीचा टप्पा (Tracking Timeline)',
      'hi': 'प्रगति का चरण (Tracking Timeline)',
      'en': 'Tracking Timeline',
    },
    'अधिकारी शेरा (Officer Remarks):': {
      'mr': 'अधिकारी शेरा (Officer Remarks):',
      'hi': 'अधिकारी टिप्पणी (Officer Remarks):',
      'en': 'Officer Remarks:',
    },
    'अधिकारी शेरा': {
      'mr': 'अधिकारी शेरा',
      'hi': 'अधिकारी टिप्पणी',
      'en': 'Officer Remarks',
    },
    'शासकीय योजना व माहिती': {
      'mr': 'शासकीय योजना व माहिती',
      'hi': 'सरकारी योजनाएं और जानकारी',
      'en': 'Government Schemes & Info',
    },
    'तक्रार सद्यस्थिती': {
      'mr': 'तक्रार सद्यस्थिती',
      'hi': 'शिकायत वर्तमान स्थिति',
      'en': 'Complaint Overview',
    },
    'सत्यापित केले आहे': {
      'mr': 'सत्यापित केले आहे',
      'hi': 'सत्यापित किया गया है',
      'en': 'Verified',
    },
    'गावातील अडचण थेट ग्रामपंचायतीला कळवा': {
      'mr': 'गावातील अडचण थेट ग्रामपंचायतीला कळवा',
      'hi': 'गाँव की समस्या सीधे ग्राम पंचायत को सूचित करें',
      'en': 'Report village issues directly to the Gram Panchayat',
    },
    'गावातील योजना, दाखले व नियमांबद्दल विचारा': {
      'mr': 'गावातील योजना, दाखले व नियमांबद्दल विचारा',
      'hi': 'गाँव की योजनाओं, प्रमाण पत्रों और नियमों के बारे में पूछें',
      'en': 'Ask about village schemes, certificates and guidelines',
    },
    'तक्रारींची स्थिती व कारवाई पहा': {
      'mr': 'तक्रारींची स्थिती व कारवाई पहा',
      'hi': 'शिकायतों की स्थिति और कार्रवाई देखें',
      'en': 'Check status and progress of complaints',
    },
    'उत्पन्न, जात, रहिवासी दाखला, रेशन कार्डसाठी थेट अर्ज करा': {
      'mr': 'उत्पन्न, जात, रहिवासी दाखला, रेशन कार्डसाठी थेट अर्ज करा',
      'hi': 'आय, जाति, निवास प्रमाण पत्र, राशन कार्ड के लिए सीधे आवेदन करें',
      'en': 'Apply directly for Income, Caste, Domicile certificates & Ration Card',
    },
    'सर्व दाखले पहा >': {
      'mr': 'सर्व दाखले पहा >',
      'hi': 'सभी प्रमाण पत्र देखें >',
      'en': 'View All Certificates >',
    },
    'सुरू करा': {
      'mr': 'सुरू करा',
      'hi': 'शुरू करें',
      'en': 'Get Started',
    },
    'स्मार्ट ग्राम पंचायत': {
      'mr': 'स्मार्ट ग्राम पंचायत',
      'hi': 'स्मार्ट ग्राम पंचायत',
      'en': 'Smart Gram Panchayat',
    },
    'नागरिक': {
      'mr': 'नागरिक',
      'hi': 'नागरिक',
      'en': 'Citizen',
    },
    'नागरीक': {
      'mr': 'नागरिक',
      'hi': 'नागरिक',
      'en': 'Citizen',
    },
    'सत्यापित नागरिक': {
      'mr': 'सत्यापित नागरिक',
      'hi': 'सत्यापित नागरिक',
      'en': 'Verified Citizen',
    },
    'नवीन सूचना': {
      'mr': 'नवीन सूचना',
      'hi': 'नई सूचनाएँ',
      'en': 'New Notifications',
    },
    'गाव जोडलेले नाही': {
      'mr': 'गाव जोडलेले नाही',
      'hi': 'गाँव जुड़ा नहीं है',
      'en': 'Village not linked',
    },
    'पीएम किसान सन्मान निधी': {
      'mr': 'पीएम किसान सन्मान निधी',
      'hi': 'पीएम किसान सम्मान निधि',
      'en': 'PM Kisan Samman Nidhi',
    },
    'कामाची खात्री नोंदवा (Verify)': {
      'mr': 'कामाची खात्री नोंदवा (Verify)',
      'hi': 'काम की पुष्टि दर्ज करें (Verify)',
      'en': 'Verify Resolution',
    },
    'तुम्ही या समस्येच्या निवारणाची खात्री दिली आहे.': {
      'mr': 'तुम्ही या समस्येच्या निवारणाची खात्री दिली आहे.',
      'hi': 'आपने इस समस्या के समाधान की पुष्टि की है।',
      'en': 'You have verified the resolution of this issue.',
    },
    'तक्रारीचा संपूर्ण तपशील': {
      'mr': 'तक्रारीचा संपूर्ण तपशील',
      'hi': 'शिकायत का संपूर्ण विवरण',
      'en': 'Complete Complaint Details',
    },
    'अधिकारी अहवाल (Resolution Note)': {
      'mr': 'अधिकारी अहवाल (Resolution Note)',
      'hi': 'अधिकारी रिपोर्ट (Resolution Note)',
      'en': 'Officer Resolution Note',
    },
    'कामाची पाहणी व खात्री करा': {
      'mr': 'कामाची पाहणी व खात्री करा',
      'hi': 'काम का निरीक्षण और सत्यापन करें',
      'en': 'Inspect and verify the completed work',
    },
    'अधिकाऱ्यांनी काम पूर्ण केले असल्याचे नोंदवले आहे. कृपया कामाचे समाधान तपासून खात्री द्या.': {
      'mr': 'अधिकाऱ्यांनी काम पूर्ण केले असल्याचे नोंदवले आहे. कृपया कामाचे समाधान तपासून खात्री द्या.',
      'hi': 'अधिकारियों ने काम पूरा होने की सूचना दी है। कृपया संतुष्टि की पुष्टि करें।',
      'en': 'The officer has marked the work complete. Please inspect and confirm resolution.',
    },
    'अधिकारी नियुक्त (Assigned)': {
      'mr': 'अधिकारी नियुक्त (Assigned)',
      'hi': 'अधिकारी नियुक्त (Assigned)',
      'en': 'Officer Assigned',
    },
    'प्रगतीपथावर': {
      'mr': 'प्रगतीपथावर',
      'hi': 'प्रगति पर',
      'en': 'In Progress',
    },
    'निवारण झाले': {
      'mr': 'निवारण झाले',
      'hi': 'समाधान हो गया',
      'en': 'Resolved',
    },
    'नागरिक सत्यापन (Citizen Verified)': {
      'mr': 'नागरिक सत्यापन (Citizen Verified)',
      'hi': 'नागरिक सत्यापन (Citizen Verified)',
      'en': 'Citizen Verified',
    },
    'समस्या निवारण पूर्ण (Resolved)': {
      'mr': 'समस्या निवारण पूर्ण (Resolved)',
      'hi': 'समस्या समाधान पूर्ण (Resolved)',
      'en': 'Issue Resolved',
    },
    'तक्रार नोंदणीकृत (Registered)': {
      'mr': 'तक्रार नोंदणीकृत (Registered)',
      'hi': 'शिकायत पंजीकृत (Registered)',
      'en': 'Complaint Registered',
    },
    'ग्रामपंचायत अधिकारी डॅशबोर्ड': {
      'mr': 'ग्रामपंचायत अधिकारी डॅशबोर्ड',
      'hi': 'ग्राम पंचायत अधिकारी डैशबोर्ड',
      'en': 'Gram Panchayat Officer Dashboard',
    },
    'विभाग वाटप': {
      'mr': 'विभाग वाटप',
      'hi': 'विभाग आवंटन',
      'en': 'Department Assignment',
    },
    'कारवाई व दुरुस्ती अहवाल': {
      'mr': 'कारवाई व दुरुस्ती अहवाल',
      'hi': 'कार्रवाई एवं मरम्मत रिपोर्ट',
      'en': 'Action & Repair Report',
    },
    'तक्रार तपशील': {
      'mr': 'तक्रार तपशील',
      'hi': 'शिकायत विवरण',
      'en': 'Complaint Details',
    },
    'दुरुस्तीचा पुरावा (फोटो)': {
      'mr': 'दुरुस्तीचा पुरावा (फोटो)',
      'hi': 'मरम्मत का प्रमाण (फ़ोटो)',
      'en': 'Proof of Repair (Photo)',
    },
    'शेरा / कामाचे वर्णन': {
      'mr': 'शेरा / कामाचे वर्णन',
      'hi': 'टिप्पणी / कार्य विवरण',
      'en': 'Remarks / Work Description',
    },
    'कारवाई नोंदवा': {
      'mr': 'कारवाई नोंदवा',
      'hi': 'कार्रवाई दर्ज करें',
      'en': 'Record Action',
    },
    'pending': {
      'mr': 'प्रलंबित',
      'hi': 'लंबित',
      'en': 'Pending',
    },
    'assigned': {
      'mr': 'नियुक्त',
      'hi': 'नियुक्त',
      'en': 'Assigned',
    },
    'in_progress': {
      'mr': 'कार्यवाही सुरू',
      'hi': 'कार्यवाही जारी',
      'en': 'In Progress',
    },
    'resolved': {
      'mr': 'निवारण झाले',
      'hi': 'समाधान हुआ',
      'en': 'Resolved',
    },
    'verified': {
      'mr': 'सत्यापित',
      'hi': 'सत्यापित',
      'en': 'Verified',
    },
    'submitted': {
      'mr': 'दाखल',
      'hi': 'जमा',
      'en': 'Submitted',
    },
    'under_review': {
      'mr': 'पडताळणी सुरू',
      'hi': 'जाँच जारी',
      'en': 'Under Review',
    },
    'approved': {
      'mr': 'मंजूर',
      'hi': 'स्वीकृत',
      'en': 'Approved',
    },
    'rejected': {
      'mr': 'नाकारले',
      'hi': 'अस्वीकृत',
      'en': 'Rejected',
    },
    'उत्पन्न दाखला': {
      'mr': 'उत्पन्न दाखला',
      'hi': 'आय प्रमाण पत्र',
      'en': 'Income Certificate',
    },
    'रहिवासी दाखला': {
      'mr': 'रहिवासी दाखला',
      'hi': 'निवास प्रमाण पत्र',
      'en': 'Domicile Certificate',
    },
    'जल जीवन मिशन': {
      'mr': 'जल जीवन मिशन',
      'hi': 'जल जीवन मिशन',
      'en': 'Jal Jeevan Mission',
    },
    'प्रत्येक ग्रामीण कुटुंबाला शुद्ध नळाचे पाणी उपलब्ध करून देणे.': {
      'mr': 'प्रत्येक ग्रामीण कुटुंबाला शुद्ध नळाचे पाणी उपलब्ध करून देणे.',
      'hi': 'प्रत्येक ग्रामीण परिवार को नल से शुद्ध जल उपलब्ध कराना।',
      'en': 'Providing safe piped tap water to every rural household.',
    },
    'शेतकऱ्यांना वार्षिक ₹६,००० थेट बँक खात्यात आर्थिक सहाय्य.': {
      'mr': 'शेतकऱ्यांना वार्षिक ₹६,००० थेट बँक खात्यात आर्थिक सहाय्य.',
      'hi': 'किसानों को वार्षिक ₹६,००० की सीधी बैंक सहायता।',
      'en': 'Annual financial assistance of ₹6,000 directly to farmers bank accounts.',
    },
    'शासकीय दाखले': {
      'mr': 'शासकीय दाखले',
      'hi': 'सरकारी प्रमाण पत्र',
      'en': 'Government Certificates',
    },
    'जमीन व मालमत्ता': {
      'mr': 'जमीन व मालमत्ता',
      'hi': 'भूमि एवं संपत्ति',
      'en': 'Land & Property',
    },
    'विकास व वित्त माहिती': {
      'mr': 'विकास व वित्त माहिती',
      'hi': 'विकास एवं वित्त जानकारी',
      'en': 'Development & Finance',
    },
    'गाव माहिती व सुविधा': {
      'mr': 'गाव माहिती व सुविधा',
      'hi': 'गाँव प्रोफ़ाइल व सुविधाएं',
      'en': 'Village Profile & Facilities',
    },
    'शासकीय योजना': {
      'mr': 'शासकीय योजना',
      'hi': 'सरकारी योजनाएं',
      'en': 'Government Schemes',
    },
    'महसूल विभाग दाखले सूचना': {
      'mr': 'महसूल विभाग दाखले सूचना',
      'hi': 'राजस्व विभाग प्रमाण पत्र सूचना',
      'en': 'Revenue Department Certificates Notice',
    },
    'उत्पन्न, जात व नॉन-क्रिमीलेअर प्रमाणपत्रे महसूल विभागाकडून (तहसीलदार / SDO) आपले सरकार पोर्टलवर मिळतात, ग्रामपंचायतीकडून नाहीत.': {
      'mr': 'उत्पन्न, जात व नॉन-क्रिमीलेअर प्रमाणपत्रे महसूल विभागाकडून (तहसीलदार / SDO) आपले सरकार पोर्टलवर मिळतात, ग्रामपंचायतीकडून नाहीत.',
      'hi': 'आय, जाति व गैर-क्रीमी लेयर प्रमाण पत्र राजस्व विभाग (तहसीलदार/SDO) द्वारा आपके सरकार पोर्टल पर मिलते हैं, ग्राम पंचायत से नहीं।',
      'en': 'Income, Caste, and Non-Creamy Layer certificates are issued by Revenue Department (Tehsildar / SDO) on Aaple Sarkar portal, NOT by Gram Panchayat.',
    },
    'आपले सरकार पोर्टल उघडा': {
      'mr': 'आपले सरकार पोर्टल उघडा',
      'hi': 'आपले सरकार पोर्टल खोलें',
      'en': 'Open Aaple Sarkar Portal',
    },
    'नमुना ८ कायदेशीर स्पष्टीकरण': {
      'mr': 'नमुना ८ कायदेशीर स्पष्टीकरण',
      'hi': 'नमूना ८ कानूनी स्पष्टीकरण',
      'en': 'Form 8 Legal Clarification',
    },
    'नमुना ८ हा केवळ कर आकारणी नोंदवही उतारा आहे. हा मालकी हक्काचा पुरावा नाही. मालकी हक्कासाठी ७/१२ किंवा सिटी सर्व्हे प्रॉपर्टी कार्ड पहावे.': {
      'mr': 'नमुना ८ हा केवळ कर आकारणी नोंदवही उतारा आहे. हा मालकी हक्काचा पुरावा नाही. मालकी हक्कासाठी ७/१२ किंवा सिटी सर्व्हे प्रॉपर्टी कार्ड पहावे.',
      'hi': 'नमूना ८ केवल कर निर्धारण रजिस्टर नकल है। यह स्वामित्व का कानूनी प्रमाण नहीं है। स्वामित्व के लिए ७/१२ या सिटी सर्वे प्रॉपर्टी कार्ड देखें।',
      'en': 'Form 8 is a tax assessment register extract. It is NOT legal proof of title or ownership. For legal ownership, refer to 7/12 extract or City Survey Property Card.',
    },
    'प्रॉपर्टी कार्ड हे भूमी अभिलेख कार्यालयाकडून (सिटी सर्व्हे) दिले जाते, ग्रामपंचायतीकडून नाही.': {
      'mr': 'प्रॉपर्टी कार्ड हे भूमी अभिलेख कार्यालयाकडून (सिटी सर्व्हे) दिले जाते, ग्रामपंचायतीकडून नाही.',
      'hi': 'प्रॉपर्टी कार्ड भूमि अभिलेख कार्यालय (सिटी सर्वे) द्वारा दिया जाता है, ग्राम पंचायत द्वारा नहीं।',
      'en': 'Property Card is issued by Land Records / City Survey Office, NOT by Gram Panchayat.',
    },
    'सध्या ही प्रत ऑनलाईन उपलब्ध नाही. कृपया ग्रामपंचायत कार्यालयाशी संपर्क साधा.': {
      'mr': 'सध्या ही प्रत ऑनलाईन उपलब्ध नाही. कृपया ग्रामपंचायत कार्यालयाशी संपर्क साधा.',
      'hi': 'वर्तमान में यह प्रति ऑनलाइन उपलब्ध नहीं है। कृपया ग्राम पंचायत कार्यालय से संपर्क करें।',
      'en': 'Currently this copy is not available online. Please contact the Gram Panchayat office.',
    },
    'नागरिकांची गोपनीयता जपण्यासाठी आधार क्रमांक, बँक खाती व फोन नंबर जाहीर केले जात नाहीत. केवळ नाव, गाव व मंजूर योजना जाहीर केली जाते.': {
      'mr': 'नागरिकांची गोपनीयता जपण्यासाठी आधार क्रमांक, बँक खाती व फोन नंबर जाहीर केले जात नाहीत. केवळ नाव, गाव व मंजूर योजना जाहीर केली जाते.',
      'hi': 'नागरिकों की गोपनीयता बनाए रखने के लिए आधार नंबर, बैंक खाते और फ़ोन नंबर सार्वजनिक नहीं किए जाते हैं। केवल नाम, गाँव और स्वीकृत योजना प्रदर्शित की जाती है।',
      'en': 'To protect citizen privacy, Aadhaar numbers, bank accounts, and phone numbers are not published. Only name, village, and sanctioned scheme are displayed.',
    },
    'सक्षम वितरण अधिकारी': {
      'mr': 'सक्षम वितरण अधिकारी',
      'hi': 'सक्षम प्राधिकारी',
      'en': 'Issuing Authority',
    },
    'भौतिक पडताळणी': {
      'mr': 'भौतिक पडताळणी',
      'hi': 'भौतिक सत्यापन',
      'en': 'Physical Verification',
    },
    'आवश्यक आहे': {
      'mr': 'आवश्यक आहे',
      'hi': 'आवश्यक है',
      'en': 'Required',
    },
    'आवश्यक नाही': {
      'mr': 'आवश्यक नाही',
      'hi': 'आवश्यक नहीं',
      'en': 'Not Required',
    },
    'ग्रामपंचायत कार्यालयाशी संपर्क साधा': {
      'mr': 'ग्रामपंचायत कार्यालयाशी संपर्क साधा',
      'hi': 'ग्राम पंचायत कार्यालय से संपर्क करें',
      'en': 'Contact Gram Panchayat Office',
    },
    'माहिती पहा': {
      'mr': 'माहिती पहा',
      'hi': 'जानकारी देखें',
      'en': 'View Details',
    },
    'एकूण लोकसंख्या': {
      'mr': 'एकूण लोकसंख्या',
      'hi': 'कुल जनसंख्या',
      'en': 'Total Population',
    },
    'एकूण कुटुंबे': {
      'mr': 'एकूण कुटुंबे',
      'hi': 'कुल परिवार',
      'en': 'Total Households',
    },
    'शेतकरी संख्या': {
      'mr': 'शेतकरी संख्या',
      'hi': 'किसान संख्या',
      'en': 'Farmers Count',
    },
    'शाळा': {
      'mr': 'शाळा',
      'hi': 'विद्यालय',
      'en': 'Schools',
    },
    'अंगणवाडी': {
      'mr': 'अंगणवाडी',
      'hi': 'आंगनवाड़ी केंद्र',
      'en': 'Anganwadis',
    },
    'पिण्याचे पाणी': {
      'mr': 'पिण्याचे पाणी',
      'hi': 'पेयजल सुविधा',
      'en': 'Drinking Water',
    },
    'रस्त्यांची स्थिती': {
      'mr': 'रस्त्यांची स्थिती',
      'hi': 'सड़क स्थिति',
      'en': 'Roads Condition',
    },
    'स्वच्छता स्थिती': {
      'mr': 'स्वच्छता स्थिती',
      'hi': 'स्वच्छता स्थिति',
      'en': 'Sanitation Status',
    },
    'वीज पुरवठा': {
      'mr': 'वीज पुरवठा',
      'hi': 'विद्युत आपूर्ति',
      'en': 'Electricity Supply',
    },
    'चालू विकासकामे': {
      'mr': 'चालू विकासकामे',
      'hi': 'चालू विकास कार्य',
      'en': 'Ongoing Development Projects',
    },
    'अधिकृत माहिती स्त्रोत': {
      'mr': 'अधिकृत माहिती स्त्रोत',
      'hi': 'आधिकारिक सूचना स्रोत',
      'en': 'Official Information Source',
    },
    'शेवटचे अद्यतन': {
      'mr': 'शेवटचे अद्यतन',
      'hi': 'अंतिम अद्यतन',
      'en': 'Last Updated',
    },
    'योजनेचे लाभ': {
      'mr': 'योजनेचे लाभ',
      'hi': 'योजना के लाभ',
      'en': 'Scheme Benefits',
    },
    'अंमलबजावणी यंत्रणा': {
      'mr': 'अंमलबजावणी यंत्रणा',
      'hi': 'कार्यान्वयन एजेंसी',
      'en': 'Implementing Agency',
    },
    'रहिवासी दाखला (ग्रामपंचायत)': {
      'mr': 'रहिवासी दाखला (ग्रामपंचायत)',
      'hi': 'निवास प्रमाण पत्र (ग्राम पंचायत)',
      'en': 'Residence Certificate (Gram Panchayat)',
    },
    'विवाह नोंदणी प्रमाणपत्र': {
      'mr': 'विवाह नोंदणी प्रमाणपत्र',
      'hi': 'विवाह पंजीकरण प्रमाण पत्र',
      'en': 'Marriage Registration Certificate',
    },
    'कुटुंब प्रमाणपत्र / कुटुंब नोंद दाखला': {
      'mr': 'कुटुंब प्रमाणपत्र / कुटुंब नोंद दाखला',
      'hi': 'परिवार प्रमाण पत्र / परिवार पंजी नकल',
      'en': 'Family Certificate (Parivar / Kutumb)',
    },
    'ग्रामपंचायत ना हरकत प्रमाणपत्र (NOC)': {
      'mr': 'ग्रामपंचायत ना हरकत प्रमाणपत्र (NOC)',
      'hi': 'ग्राम पंचायत अनापत्ति प्रमाण पत्र (NOC)',
      'en': 'Gram Panchayat No Objection Certificate (NOC)',
    },
    'घरपट्टी भरणा प्रमाणपत्र': {
      'mr': 'घरपट्टी भरणा प्रमाणपत्र',
      'hi': 'गृह कर भुगतान प्रमाण पत्र',
      'en': 'House Tax Payment Certificate',
    },
    'मालमत्ता कर पावती': {
      'mr': 'मालमत्ता कर पावती',
      'hi': 'संपत्ति कर रसीद',
      'en': 'Property Tax Payment Receipt',
    },
    'ग्रामपंचायत थकबाकी नसलेला दाखला (निरंक दाखला)': {
      'mr': 'ग्रामपंचायत थकबाकी नसलेला दाखला (निरंक दाखला)',
      'hi': 'ग्राम पंचायत बकाया रहित प्रमाण पत्र (निरंक प्रमाण पत्र)',
      'en': 'No-Dues Certificate (Nirank Dakhla)',
    },
    'नमुना ८ उतारा': {
      'mr': 'नमुना ८ उतारा',
      'hi': 'नमूना ८ नकल',
      'en': 'Form 8 Extract',
    },
    'नमुना ८ - मालमत्ता कर निर्धारण नोंदवही उतारा': {
      'mr': 'नमुना ८ - मालमत्ता कर निर्धारण नोंदवही उतारा',
      'hi': 'नमूना ८ - संपत्ति कर निर्धारण पंजी नकल',
      'en': 'Property Register Extract – Form 8 (Namuna 8)',
    },
    'घर क्रमांक / मिळकत क्रमांक दाखला': {
      'mr': 'घर क्रमांक / मिळकत क्रमांक दाखला',
      'hi': 'मकान नंबर / संपत्ति क्रमांक प्रमाण पत्र',
      'en': 'House Number Certificate',
    },
    'पाणीपट्टी भरणा पावती': {
      'mr': 'पाणीपट्टी भरणा पावती',
      'hi': 'जल कर भुगतान रसीद',
      'en': 'Water Tax Payment Receipt',
    },
    'इमारत बांधकाम परवानगी / ना हरकत प्रमाणपत्र': {
      'mr': 'इमारत बांधकाम परवानगी / ना हरकत प्रमाणपत्र',
      'hi': 'भवन निर्माण अनुमति / अनापत्ति प्रमाण पत्र',
      'en': 'Building Construction Permission / NOC',
    },
    'ग्रामपंचायत विकास आराखडा (GPDP)': {
      'mr': 'ग्रामपंचायत विकास आराखडा (GPDP)',
      'hi': 'ग्राम पंचायत विकास योजना (GPDP)',
      'en': 'Village Development Plan (GPDP)',
    },
    'वार्षिक जमा-खर्च अहवाल (ताळेबंद)': {
      'mr': 'वार्षिक जमा-खर्च अहवाल (ताळेबंद)',
      'hi': 'वार्षिक आय-व्यय रिपोर्ट (बैलेंस शीट)',
      'en': 'Annual Income and Expenditure Report',
    },
    'ग्रामपंचायत वार्षिक अर्थसंकल्प (बजेट)': {
      'mr': 'ग्रामपंचायत वार्षिक अर्थसंकल्प (बजेट)',
      'hi': 'ग्राम पंचायत वार्षिक बजट',
      'en': 'Gram Panchayat Annual Budget',
    },
    'गाव लोकसंख्या व सामाजिक माहिती': {
      'mr': 'गाव लोकसंख्या व सामाजिक माहिती',
      'hi': 'गाँव जनसंख्या एवं सामाजिक जानकारी',
      'en': 'Village Demographics Information',
    },
    'प्रधानमंत्री आवास योजना – ग्रामीण (PMAY-G)': {
      'mr': 'प्रधानमंत्री आवास योजना – ग्रामीण (PMAY-G)',
      'hi': 'प्रधानमंत्री आवास योजना – ग्रामीण (PMAY-G)',
      'en': 'Pradhan Mantri Awas Yojana – Gramin (PMAY-G)',
    },
    'रमाई आवास योजना (घरकुल)': {
      'mr': 'रमाई आवास योजना (घरकुल)',
      'hi': 'रमाई आवास योजना',
      'en': 'Ramai Awas Yojana',
    },
    'शबरी आदिवासी घरकुल योजना': {
      'mr': 'शबरी आदिवासी घरकुल योजना',
      'hi': 'शबरी आदिवासी आवास योजना',
      'en': 'Shabari Awas Yojana',
    },
    'स्वच्छ भारत मिशन – वैयक्तिक शौचालय अनुदान योजना': {
      'mr': 'स्वच्छ भारत मिशन – वैयक्तिक शौचालय अनुदान योजना',
      'hi': 'स्वच्छ भारत मिशन – व्यक्तिगत शौचालय अनुदान योजना',
      'en': 'Individual Household Latrine Scheme (Swachh Bharat)',
    },
    'जल जीवन मिशन – हर घर जल योजना': {
      'mr': 'जल जीवन मिशन – हर घर जल योजना',
      'hi': 'जल जीवन मिशन – हर घर जल योजना',
      'en': 'Jal Jeevan Mission – Har Ghar Jal',
    },
    'शासकीय योजना अधिकृत लाभार्थी यादी': {
      'mr': 'शासकीय योजना अधिकृत लाभार्थी यादी',
      'hi': 'सरकारी योजना आधिकारिक लाभार्थी सूची',
      'en': 'Government Scheme Beneficiary Lists',
    },
    'गोपनीयतेचे नियम: नागरिकांची गोपनीयता जपण्यासाठी आधार क्रमांक, बँक खाती व फोन नंबर जाहीर केले जात नाहीत.': {
      'mr': 'गोपनीयतेचे नियम: नागरिकांची गोपनीयता जपण्यासाठी आधार क्रमांक, बँक खाती व फोन नंबर जाहीर केले जात नाहीत.',
      'hi': 'गोपनीयता नियम: नागरिकों की निजता के लिए आधार नंबर, बैंक खाते और फ़ोन नंबर सार्वजनिक नहीं किए जाते हैं।',
      'en': 'Privacy Rule: To protect citizen privacy, Aadhaar, bank accounts, and phone numbers are not published.',
    },
    'अर्ज संदर्भ क्रमांक': {
      'mr': 'अर्ज संदर्भ क्रमांक',
      'hi': 'आवेदन संदर्भ संख्या',
      'en': 'Application Reference Number',
    },
    'दाखला शोधा (उदा. जन्म, मृत्यू, रहिवासी)...': {
      'mr': 'दाखला शोधा (उदा. जन्म, मृत्यू, रहिवासी)...',
      'hi': 'प्रमाण पत्र खोजें (उदा. जन्म, मृत्यु, निवास)...',
      'en': 'Search certificates (e.g. Birth, Death, Residence)...',
    },
    'अधिकृत पोर्टल पहा': {
      'mr': 'अधिकृत पोर्टल पहा',
      'hi': 'आधिकारिक पोर्टल देखें',
      'en': 'View Official Portal',
    },
    'अधिकृत शासकीय संकेतस्थळ:': {
      'mr': 'अधिकृत शासकीय संकेतस्थळ:',
      'hi': 'आधिकारिक सरकारी वेबसाइट:',
      'en': 'Official Government Website:',
    },
    'eGramSwaraj पोर्टल': {
      'mr': 'eGramSwaraj पोर्टल',
      'hi': 'ई-ग्रामस्वराज पोर्टल',
      'en': 'eGramSwaraj Portal',
    },
    '१. माहिती': {
      'mr': '१. माहिती',
      'hi': '१. जानकारी',
      'en': '1. Information',
    },
    '२. कागदपत्रे': {
      'mr': '२. कागदपत्रे',
      'hi': '२. दस्तावेज़',
      'en': '2. Documents',
    },
    '३. पुनरावलोकन': {
      'mr': '३. पुनरावलोकन',
      'hi': '३. समीक्षा',
      'en': '3. Review',
    },
    'नागरिक तपशील (आपल्या प्रोफाईलवरून घेतलेले)': {
      'mr': 'नागरिक तपशील (आपल्या प्रोफाईलवरून घेतलेले)',
      'hi': 'नागरिक विवरण (आपकी प्रोफ़ाइल से)',
      'en': 'Citizen Profile (Retrieved from profile)',
    },
    'तालुका': {
      'mr': 'तालुका',
      'hi': 'तहसील',
      'en': 'Taluka',
    },
    'जिल्हा': {
      'mr': 'जिल्हा',
      'hi': 'ज़िला',
      'en': 'District',
    },
    'दाखल्यासाठी आवश्यक माहिती': {
      'mr': 'दाखल्यासाठी आवश्यक माहिती',
      'hi': 'प्रमाण पत्र हेतु आवश्यक जानकारी',
      'en': 'Required Certificate Information',
    },
    'कुटुंबाचे वार्षिक उत्पन्न (रुपयांमध्ये)': {
      'mr': 'कुटुंबाचे वार्षिक उत्पन्न (रुपयांमध्ये)',
      'hi': 'परिवार की वार्षिक आय (रुपये में)',
      'en': 'Annual Family Income (in ₹)',
    },
    'उत्पन्नाचा मुख्य स्रोत (उदा. शेती / मजुरी / नोकरी)': {
      'mr': 'उत्पन्नाचा मुख्य स्रोत (उदा. शेती / मजुरी / नोकरी)',
      'hi': 'आय का मुख्य स्रोत (उदा. कृषि / मजदूरी / नौकरी)',
      'en': 'Primary Income Source (e.g. Agriculture / Labor / Employment)',
    },
    'जन्मतारीख (दिवस-महिना-वर्ष)': {
      'mr': 'जन्मतारीख (दिवस-महिना-वर्ष)',
      'hi': 'जन्म तिथि (दिन-माह-वर्ष)',
      'en': 'Date of Birth (DD-MM-YYYY)',
    },
    'जन्माचे ठिकाण (दवाखाना किंवा घराचा पत्ता)': {
      'mr': 'जन्माचे ठिकाण (दवाखाना किंवा घराचा पत्ता)',
      'hi': 'जन्म स्थान (अस्पताल या घर का पता)',
      'en': 'Place of Birth (Hospital or Home Address)',
    },
    'कुटुंबातील एकूण सदस्यांची संख्या': {
      'mr': 'कुटुंबातील एकूण सदस्यांची संख्या',
      'hi': 'परिवार में कुल सदस्यों की संख्या',
      'en': 'Total Family Members Count',
    },
    'गॅस जोडणी तपशील (आहे / नाही, कंपनीचे नाव)': {
      'mr': 'गॅस जोडणी तपशील (आहे / नाही, कंपनीचे नाव)',
      'hi': 'गैस कनेक्शन विवरण (हाँ / नहीं, कंपनी का नाम)',
      'en': 'LPG Gas Connection (Yes / No, Company Name)',
    },
    'आवश्यक कागदपत्रे अपलोड करा (PDF / JPG / PNG - कमाल 5MB)': {
      'mr': 'आवश्यक कागदपत्रे अपलोड करा (PDF / JPG / PNG - कमाल 5MB)',
      'hi': 'आवश्यक दस्तावेज़ अपलोड करें (PDF / JPG / PNG - अधिकतम 5MB)',
      'en': 'Upload Supporting Documents (PDF / JPG / PNG - Max 5MB)',
    },
    'आपला अर्ज ग्रामपंचायत व महसूल विभागाकडे पडताळणीसाठी पाठवण्यात आला आहे. आपण "माझे अर्ज" विभागात स्थिती तपासू शकता.': {
      'mr': 'आपला अर्ज ग्रामपंचायत व महसूल विभागाकडे पडताळणीसाठी पाठवण्यात आला आहे. आपण "माझे अर्ज" विभागात स्थिती तपासू शकता.',
      'hi': 'आपका आवेदन ग्राम पंचायत व राजस्व विभाग को सत्यापन हेतु भेज दिया गया है। आप "मेरे आवेदन" में स्थिति देख सकते हैं।',
      'en': 'Your application has been submitted to the Gram Panchayat and Revenue Department. You can track status under "My Applications".',
    },
    'अर्जाची माहिती तपासा व निश्चित करा': {
      'mr': 'अर्जाची माहिती तपासा व निश्चित करा',
      'hi': 'आवेदन जानकारी की समीक्षा करें और पुष्टि करें',
      'en': 'Review and Confirm Application Details',
    },
    'दाखला प्रकार': {
      'mr': 'दाखला प्रकार',
      'hi': 'प्रमाण पत्र प्रकार',
      'en': 'Certificate Type',
    },
    'अर्जदाराचे नाव': {
      'mr': 'अर्जदाराचे नाव',
      'hi': 'आवेदक का नाम',
      'en': "Applicant's Name",
    },
    'पत्ता / गाव': {
      'mr': 'पत्ता / गाव',
      'hi': 'पता / गाँव',
      'en': 'Address / Village',
    },
    'नोंदवलेली माहिती १': {
      'mr': 'नोंदवलेली माहिती १',
      'hi': 'दर्ज जानकारी १',
      'en': 'Entered Information 1',
    },
    'नोंदवलेली माहिती २': {
      'mr': 'नोंदवलेली माहिती २',
      'hi': 'दर्ज जानकारी २',
      'en': 'Entered Information 2',
    },
    'नोंदवलेली माहिती ३': {
      'mr': 'नोंदवलेली माहिती ३',
      'hi': 'दर्ज जानकारी ३',
      'en': 'Entered Information 3',
    },
    'जोडलेली कागदपत्रे': {
      'mr': 'जोडलेली कागदपत्रे',
      'hi': 'संलग्न दस्तावेज़',
      'en': 'Attached Documents',
    },
    'नाकारण्याचे कारण (Rejection Reason):': {
      'mr': 'नाकारण्याचे कारण (Rejection Reason):',
      'hi': 'अस्वीकृति का कारण:',
      'en': 'Rejection Reason:',
    },
    'Submitted': {
      'mr': 'दाखल केले',
      'hi': 'दाखिल किया गया',
      'en': 'Submitted',
    },
    'Under Review': {
      'mr': 'पडताळणी सुरू',
      'hi': 'समीक्षाधीन',
      'en': 'Under Review',
    },
    'Additional Documents Required': {
      'mr': 'अतिरिक्त कागदपत्रे आवश्यक',
      'hi': 'अतिरिक्त दस्तावेज़ आवश्यक',
      'en': 'Additional Documents Required',
    },
        'Refresh Data': {'mr': 'डेटा रीफ्रेश करा', 'hi': 'डेटा रीफ्रेश करें', 'en': 'Refresh Data'},
    'Administrative Menu': {'mr': 'प्रशासकीय मेनू', 'hi': 'प्रशासनिक मेनू', 'en': 'Administrative Menu'},
    'Overview': {'mr': 'स्थिती अहवाल', 'hi': 'अवलोकन', 'en': 'Overview'},
    'Analytics': {'mr': 'डेटा विश्लेषण', 'hi': 'डेटा विश्लेषण', 'en': 'Analytics'},
    'Digital Twin': {'mr': 'डिजिटल ट्विन व नकाशा', 'hi': 'डिजिटल ट्विन व मानचित्र', 'en': 'Digital Twin'},
    'Reports': {'mr': 'अहवाल व SLA', 'hi': 'रिपोर्ट्स व एसएलए', 'en': 'Reports'},
    'Pending': {'mr': 'प्रलंबित', 'hi': 'लंबित', 'en': 'Pending'},
    'Resolved': {'mr': 'निवारण झाले', 'hi': 'हल किया गया', 'en': 'Resolved'},
    'Critical Issues': {'mr': 'अति-गंभीर समस्या', 'hi': 'अति-गंभीर समस्याएं', 'en': 'Critical Issues'},
    'SLA Overdue': {'mr': 'मुदत संपलेल्या', 'hi': 'समय-सीमा समाप्त', 'en': 'SLA Overdue'},
    'Quick Operations': {'mr': 'त्वरित कार्यवाही', 'hi': 'त्वरित संचालन', 'en': 'Quick Operations'},
    'Assign Dept': {'mr': 'विभाग नेमणूक', 'hi': 'विभाग सौंपें', 'en': 'Assign Dept'},
    'Run SLA Check': {'mr': 'SLA तपासणी करा', 'hi': 'एसएलए जांच चलाएं', 'en': 'Run SLA Check'},
    'Govt Documents': {'mr': 'शासकीय दाखले', 'hi': 'सरकारी दस्तावेज', 'en': 'Govt Documents'},
    'Action Repair': {'mr': 'दुरुस्ती अहवाल', 'hi': 'मरम्मत रिपोर्ट', 'en': 'Action Repair'},
    'Officer Focus': {'mr': 'प्राधान्य कार्यसूची', 'hi': 'अधिकारी प्राथमिकता सूची', 'en': 'Officer Focus'},
    'Prioritized': {'mr': 'प्राधान्य', 'hi': 'प्राथमिकता', 'en': 'Prioritized'},
    'Complaints by Category': {'mr': 'प्रवर्गानुसार तक्रारी', 'hi': 'श्रेणी अनुसार शिकायतें', 'en': 'Complaints by Category'},
    'Village Intelligence & Analytics': {'mr': 'गाव बुद्धिमत्ता व विश्लेषण', 'hi': 'ग्राम इंटेलिजेंस और एनालिटिक्स', 'en': 'Village Intelligence & Analytics'},
    'Data-Driven Decision Support': {'mr': 'डेटा-आधारित निर्णय साहाय्य', 'hi': 'डेटा आधारित निर्णय प्रणाली', 'en': 'Data-Driven Decision Support'},
    'Status Distribution': {'mr': 'स्थितीनुसार वितरण', 'hi': 'स्थिति अनुसार वितरण', 'en': 'Status Distribution'},
    'Proportions of workflow states': {'mr': 'तक्रार निवारण टप्प्यांचे प्रमाण', 'hi': 'शिकायत निवारण चरणों का अनुपात', 'en': 'Proportions of workflow states'},
    'Department Workload Breakdown': {'mr': 'विभागवार कामाचा भार', 'hi': 'विभागवार कार्यभार', 'en': 'Department Workload Breakdown'},
    'Complaints assigned per department': {'mr': 'प्रत्येक विभागाकडे सोपविलेल्या तक्रारी', 'hi': 'प्रत्येक विभाग को सौंपी गई शिकायतें', 'en': 'Complaints assigned per department'},
    'Resolution Turnaround Performance': {'mr': 'निवारण कालावधी व कामगिरी', 'hi': 'निवारण समय व प्रदर्शन', 'en': 'Resolution Turnaround Performance'},
    'SLA timing metrics for resolved complaints': {'mr': 'निवारण झालेल्या तक्रारींची SLA वेळ', 'hi': 'हल की गई शिकायतों का एसएलए समय', 'en': 'SLA timing metrics for resolved complaints'},
    'Village Map & Digital Twin': {'mr': 'गाव नकाशा व डिजिटल ट्विन', 'hi': 'ग्राम मानचित्र और डिजिटल ट्विन', 'en': 'Village Map & Digital Twin'},
    '9-Domain Infrastructure Registry': {'mr': '९-क्षेत्रीय गाव पायाभूत सुविधा नोंदवही', 'hi': '९-डोमेन ग्रामीण अवसंरचना रजिस्ट्री', 'en': '9-Domain Infrastructure Registry'},
    'Village Governance Reports & Exports': {'mr': 'गाव प्रशासन अहवाल व निर्यात', 'hi': 'ग्राम शासन रिपोर्ट्स व निर्यात', 'en': 'Village Governance Reports & Exports'},
    'Official Administrative Records and SLA Compliance': {'mr': 'अधिकृत प्रशासकीय नोंदी व SLA पालन', 'hi': 'आधिकारिक प्रशासनिक रिकॉर्ड और एसएलए अनुपालन', 'en': 'Official Administrative Records and SLA Compliance'},
    'Export Complaints CSV': {'mr': 'तक्रारी CSV निर्यात करा', 'hi': 'शिकायतें CSV निर्यात करें', 'en': 'Export Complaints CSV'},
    'Export Governance CSV': {'mr': 'प्रशासन अहवाल CSV निर्यात करा', 'hi': 'शासन रिपोर्ट CSV निर्यात करें', 'en': 'Export Governance CSV'},
    'Accept Complaint': {'mr': 'तक्रार स्वीकारा', 'hi': 'शिकायत स्वीकार करें', 'en': 'Accept Complaint'},
    'Reject Complaint': {'mr': 'तक्रार फेटाळा', 'hi': 'शिकायत अस्वीकार करें', 'en': 'Reject Complaint'},
    'Work Order Dispatch & Tracking': {'mr': 'वर्क ऑर्डर पाठवा व ट्रॅक करा', 'hi': 'कार्य आदेश प्रेषण व ट्रैकिंग', 'en': 'Work Order Dispatch & Tracking'},
    'Accept Work Order': {'mr': 'वर्क ऑर्डर स्वीकारा', 'hi': 'कार्य आदेश स्वीकार करें', 'en': 'Accept Work Order'},
    'Reject (Wrong Dept)': {'mr': 'फेटाळा (चुकीचा विभाग)', 'hi': 'अस्वीकार (गलत विभाग)', 'en': 'Reject (Wrong Dept)'},
    'Reassign Department': {'mr': 'दुसरा विभाग नेमा', 'hi': 'दूसरा विभाग सौंपें', 'en': 'Reassign Department'},
    'Save AI Correction': {'mr': 'AI दुरुस्ती जतन करा', 'hi': 'एआई सुधार सहेजें', 'en': 'Save AI Correction'},
    'Change Language / भाषा बदला': {'mr': 'भाषा बदला', 'hi': 'भाषा बदलें', 'en': 'Change Language / भाषा बदला'},
    'Severity': {'mr': 'तीव्रता', 'hi': 'गंभीरता', 'en': 'Severity'},
    'Sort by': {'mr': 'क्रम लावा', 'hi': 'क्रमबद्ध करें', 'en': 'Sort by'},
    'Newest first': {'mr': 'नवीनतम प्रथम', 'hi': 'नवीनतम पहले', 'en': 'Newest first'},
    'Oldest first': {'mr': 'जुने प्रथम', 'hi': 'पुराने पहले', 'en': 'Oldest first'},
    'Highest priority': {'mr': 'उच्च प्राधान्य प्रथम', 'hi': 'उच्च प्राथमिकता पहले', 'en': 'Highest priority'},
    'Reset': {'mr': 'रीसेट', 'hi': 'रीसेट', 'en': 'Reset'},
    'Assign': {'mr': 'नेमणूक', 'hi': 'सौंपें', 'en': 'Assign'},
    'Manage': {'mr': 'व्यवस्थापित करा', 'hi': 'प्रबंधित करें', 'en': 'Manage'},
    'Try selecting a different filter or search term.': {'mr': 'कृपया इतर फिल्टर किंवा शोध शब्द निवडा.', 'hi': 'कृपया भिन्न फ़िल्टर या खोज शब्द चुनें।', 'en': 'Try selecting a different filter or search term.'},
    'Resolution Rate': {'mr': 'निवारण दर', 'hi': 'निवारण दर', 'en': 'Resolution Rate'},
    'SLA Escalation Check Complete': {'mr': 'SLA एस्केलेशन तपासणी पूर्ण झाली', 'hi': 'एसएलए एस्केलेशन जांच पूरी हुई', 'en': 'SLA Escalation Check Complete'},
    'Governance Summary': {'mr': 'प्रशासन सारांश', 'hi': 'शासन सारांश', 'en': 'Governance Summary'},
    'Case Details & Action': {'mr': 'प्रकरण तपशील व कार्यवाही', 'hi': 'मामला विवरण व कार्रवाई', 'en': 'Case Details & Action'},
    'Complaint Decision & Triage': {'mr': 'तक्रार निर्णय व छाननी', 'hi': 'शिकायत निर्णय व समीक्षा', 'en': 'Complaint Decision & Triage'},
    'Action Tracking & Status Update': {'mr': 'कार्यवाही ट्रॅकिंग व स्थिती बदल', 'hi': 'कार्रवाई ट्रैकिंग व स्थिति अद्यतन', 'en': 'Action Tracking & Status Update'},
    'Save Status Update': {'mr': 'स्थिती बदल जतन करा', 'hi': 'स्थिति अद्यतन सहेजें', 'en': 'Save Status Update'},
    'Officer AI Correction & Override': {'mr': 'अधिकारी AI वर्गीकरण दुरुस्ती', 'hi': 'अधिकारी एआई वर्गीकरण सुधार', 'en': 'Officer AI Correction & Override'},
    'Confirm Rejection': {'mr': 'फेटाळण्याची पुष्टी करा', 'hi': 'अस्वीकृति की पुष्टि करें', 'en': 'Confirm Rejection'},
    'Close': {'mr': 'बंद करा', 'hi': 'बंद करें', 'en': 'Close'},
    'Interval:': {'mr': 'कालावधी: ', 'hi': 'समयांतराल: ', 'en': 'Interval: '},
    'Day': {'mr': 'दिवस', 'hi': 'दिन', 'en': 'Day'},
    'Week': {'mr': 'आठवडा', 'hi': 'सप्ताह', 'en': 'Week'},
    'Month': {'mr': 'महिना', 'hi': 'महीना', 'en': 'Month'},
    'Water': {'mr': 'पाणीपुरवठा', 'hi': 'जल आपूर्ति', 'en': 'Water Supply'},
    'Roads': {'mr': 'रस्ते व वाहतूक', 'hi': 'सड़क व परिवहन', 'en': 'Roads'},
    'Electricity': {'mr': 'वीज पुरवठा', 'hi': 'बिजली आपूर्ति', 'en': 'Electricity'},
    'Healthcare': {'mr': 'आरोग्य सुविधा', 'hi': 'स्वास्थ्य सुविधाएं', 'en': 'Healthcare'},
    'Agriculture': {'mr': 'शेती व सिंचन', 'hi': 'कृषि व सिंचाई', 'en': 'Agriculture'},
    'Education': {'mr': 'शिक्षण व शाळा', 'hi': 'शिक्षा व विद्यालय', 'en': 'Education'},
    'Drainage': {'mr': 'सांडपाणी गटारे', 'hi': 'नालियां व जल निकासी', 'en': 'Drainage'},
    'Public Assets': {'mr': 'सार्वजनिक मालमत्ता', 'hi': 'सार्वजनिक संपत्ति', 'en': 'Public Assets'},
    'Welcome, Officer!': {'mr': 'नमस्कार, अधिकारी!', 'hi': 'नमस्ते, अधिकारी!', 'en': 'Welcome, Officer!'},
    'Welcome,': {'mr': 'नमस्कार,', 'hi': 'नमस्ते,', 'en': 'Welcome,'},
    'Village Officer': {'mr': 'ग्रामसेवक', 'hi': 'ग्रामसेवक', 'en': 'Village Officer'},
    'Online': {'mr': 'सक्रिय', 'hi': 'सक्रिय', 'en': 'Online'},
    'Connected': {'mr': 'जोडले आहे', 'hi': 'संबद्ध है', 'en': 'Connected'},
    'Smart Village': {'mr': 'स्मार्ट गाव', 'hi': 'स्मार्ट गाँव', 'en': 'Smart Village'},
    'Situation report': {'mr': 'स्थिती अहवाल', 'hi': 'स्थिति रिपोर्ट', 'en': 'Situation report'},
    'Updated:': {'mr': 'अद्ययावत:', 'hi': 'अद्यतित:', 'en': 'Updated:'},
    'case': {'mr': 'प्रकरण', 'hi': 'मामला', 'en': 'case'},
    'cases': {'mr': 'प्रकरणे', 'hi': 'मामले', 'en': 'cases'},
    'repeat': {'mr': 'पुनरावृत्ती', 'hi': 'दोहराव', 'en': 'repeat'},
    'repeats': {'mr': 'पुनरावृत्ती', 'hi': 'दोहराव', 'en': 'repeats'},
    'Assigned': {'mr': 'नेमलेले', 'hi': 'सौंपा गया', 'en': 'Assigned'},
    'Critical': {'mr': 'अति-गंभीर', 'hi': 'अति-गंभीर', 'en': 'Critical'},
    'categories': {'mr': 'प्रवर्ग', 'hi': 'श्रेणियां', 'en': 'categories'},
    'assets': {'mr': 'सुविधा', 'hi': 'परिसंपत्तियां', 'en': 'assets'},
    'complaints mapped on GPS': {'mr': 'GPS नकाशावर दर्शविलेल्या तक्रारी', 'hi': 'जीपीएस मानचित्र पर दर्ज शिकायतें', 'en': 'complaints mapped on GPS'},
    'complaints reported outside village boundary': {'mr': 'गाव हद्दीबाहेरील नोंदविलेल्या तक्रारी', 'hi': 'ग्राम सीमा से बाहर दर्ज शिकायतें', 'en': 'complaints reported outside village boundary'},
    'active issues': {'mr': 'सक्रिय समस्या', 'hi': 'सक्रिय समस्याएं', 'en': 'active issues'},
    'Notes:': {'mr': 'नोंदी:', 'hi': 'टिप्पणियाँ:', 'en': 'Notes:'},
    'Condition:': {'mr': 'स्थिती:', 'hi': 'स्थिति:', 'en': 'Condition:'},
    'Operational': {'mr': 'कार्यरत', 'hi': 'कार्यरत', 'en': 'Operational'},
    'Maintenance Required': {'mr': 'देखभाल आवश्यक', 'hi': 'रखरखाव आवश्यक', 'en': 'Maintenance Required'},
    'Under Repair': {'mr': 'दुरुस्ती सुरू', 'hi': 'मरम्मत जारी', 'en': 'Under Repair'},
    'Overdue complaints escalated to District/Tehsil level': {'mr': 'मुदत संपलेल्या तक्रारी तालुका/जिल्हा स्तरावर पाठविल्या', 'hi': 'समय-सीमा समाप्त शिकायतें तहसील/जिला स्तर पर प्रेषित', 'en': 'Overdue complaints escalated to District/Tehsil level'},
    'Includes timestamps, categories, wards, and SLA data': {'mr': 'वेळ, प्रवर्ग, प्रभाग आणि SLA तपशील समाविष्ट', 'hi': 'समय, श्रेणी, वार्ड और एसएलए डेटा शामिल', 'en': 'Includes timestamps, categories, wards, and SLA data'},
    'Summary of resolution rate and department performance': {'mr': 'निवारण दर व विभाग कामगिरीचा सारांश', 'hi': 'निवारण दर और विभाग प्रदर्शन का सारांश', 'en': 'Summary of resolution rate and department performance'},
    'Village Governance Summary': {'mr': 'गाव प्रशासन सारांश', 'hi': 'ग्राम शासन सारांश', 'en': 'Village Governance Summary'},
    'Total Cases Registered:': {'mr': 'एकूण दाखल प्रकरणे:', 'hi': 'कुल दर्ज मामले:', 'en': 'Total Cases Registered:'},
    'Resolved Successfully:': {'mr': 'यशस्वी निवारण:', 'hi': 'सफलतापूर्वक हल:', 'en': 'Resolved Successfully:'},
    'Resolution Compliance:': {'mr': 'निवारण प्रमाण:', 'hi': 'निवारण अनुपालन:', 'en': 'Resolution Compliance:'},
    'Active Open Queue:': {'mr': 'सक्रिय प्रलंबित तक्रारी:', 'hi': 'सक्रिय लंबित कतार:', 'en': 'Active Open Queue:'},
    'Report Generated For:': {'mr': 'अहवाल तयार केला:', 'hi': 'रिपोर्ट तैयार की गई:', 'en': 'Report Generated For:'},
    'Work order remarks / action reason...': {'mr': 'वर्क ऑर्डर शेरा / कार्यवाहीचे कारण...', 'hi': 'कार्य आदेश टिप्पणी / कार्रवाई का कारण...', 'en': 'Work order remarks / action reason...'},
    'Update Status': {'mr': 'स्थिती बदला', 'hi': 'स्थिति अद्यतन करें', 'en': 'Update Status'},
    'Action Notes / Field Inspection Remarks': {'mr': 'कार्यवाही नोंदी / क्षेत्रीय तपासणी शेरा', 'hi': 'कार्रवाई नोट्स / क्षेत्रीय निरीक्षण टिप्पणी', 'en': 'Action Notes / Field Inspection Remarks'},
    'Reason for overriding AI prediction...': {'mr': 'AI अंदाज बदलण्याचे कारण...', 'hi': 'एआई भविष्यवाणी बदलने का कारण...', 'en': 'Reason for overriding AI prediction...'},
    'Please enter override reason.': {'mr': 'कृपया दुरुस्तीचे कारण नमूद करा.', 'hi': 'कृपया सुधार का कारण दर्ज करें।', 'en': 'Please enter override reason.'},
    'Available Field Officers:': {'mr': 'उपलब्ध क्षेत्रीय अधिकारी:', 'hi': 'उपलब्ध क्षेत्रीय अधिकारी:', 'en': 'Available Field Officers:'},
    'Explain why this complaint is rejected...': {'mr': 'तक्रार फेटाळण्याचे कारण स्पष्ट करा...', 'hi': 'शिकायत अस्वीकार करने का कारण स्पष्ट करें...', 'en': 'Explain why this complaint is rejected...'},
    'Status updated to': {'mr': 'स्थिती बदलून झाली:', 'hi': 'स्थिति बदलकर की गई:', 'en': 'Status updated to'},
    'Work Order': {'mr': 'वर्क ऑर्डर', 'hi': 'कार्य आदेश', 'en': 'Work Order'},
    'successfully': {'mr': 'यशस्वीरीत्या', 'hi': 'सफलतापूर्वक', 'en': 'successfully'},
    'AI correction saved successfully.': {'mr': 'AI दुरुस्ती यशस्वीरीत्या जतन झाली.', 'hi': 'एआई सुधार सफलतापूर्वक सहेजा गया।', 'en': 'AI correction saved successfully.'},
    'Escalation Check:': {'mr': 'SLA तपासणी:', 'hi': 'एसएलए जांच:', 'en': 'Escalation Check:'},
    'overdue complaints escalated.': {'mr': 'मुदत संपलेल्या तक्रारी पाठविल्या.', 'hi': 'समय-सीमा समाप्त शिकायतें प्रेषित की गईं।', 'en': 'overdue complaints escalated.'},
    'Complaints CSV Export': {'mr': 'तक्रारी CSV निर्यात', 'hi': 'शिकायतें CSV निर्यात', 'en': 'Complaints CSV Export'},
    'Governance CSV Export': {'mr': 'प्रशासन CSV निर्यात', 'hi': 'शासन CSV निर्यात', 'en': 'Governance CSV Export'},
    'Location Unavailable': {'mr': 'स्थान अनुपलब्ध', 'hi': 'स्थान अनुपलब्ध', 'en': 'Location Unavailable'},
    'No GPS coordinates are mapped for this village.': {'mr': 'या गावासाठी कोणतेही GPS निर्देशांक नोंदवलेले नाहीत.', 'hi': 'इस गाँव के लिए कोई जीपीएस निर्देशांक दर्ज नहीं हैं।', 'en': 'No GPS coordinates are mapped for this village.'},
    'No infrastructure assets registered for this village.': {'mr': 'या गावासाठी पायाभूत सुविधांची नोंद झालेली नाही.', 'hi': 'इस गाँव के लिए कोई अवसंरचना परिसंपत्ति दर्ज नहीं है।', 'en': 'No infrastructure assets registered for this village.'},
    'Document Applications': {'mr': 'दाखले व अर्ज व्यवस्थापन', 'hi': 'दस्तावेज़ एवं आवेदन प्रबंधन', 'en': 'Document Applications'},
    'Review and approve citizen applications': {'mr': 'नागरिकांचे अर्ज तपासा व मंजूर करा', 'hi': 'नागरिक आवेदनों की समीक्षा और स्वीकृति', 'en': 'Review and approve citizen applications'},
    'Property Records': {'mr': 'नमुना ८ व मालमत्ता नोंद', 'hi': 'नमूना ८ और संपत्ति रिकॉर्ड', 'en': 'Property Records'},
    'Property tax and Namuna 8 assessment': {'mr': 'मालमत्ता कर व नमुना ८ नोंदी', 'hi': 'संपत्ति कर और नमूना ८ रिकॉर्ड', 'en': 'Property tax and Namuna 8 assessment'},
    'Village Development': {'mr': 'गाव विकास व GPDP आराखडा', 'hi': 'ग्राम विकास एवं जीपीडीपी योजना', 'en': 'Village Development'},
    'Development projects, budget and expenses': {'mr': 'विकासकामे, अंदाजपत्रक व खर्च', 'hi': 'विकास कार्य, बजट और व्यय', 'en': 'Development projects, budget and expenses'},
    'Village Profile': {'mr': 'गाव माहिती व सुविधा व्यवस्थापन', 'hi': 'गाँव विवरण एवं सुविधा प्रबंधन', 'en': 'Village Profile'},
    'Demographics, water, roads and electricity status': {'mr': 'लोकसंख्या, पाणी, रस्ते व वीज स्थिती', 'hi': 'जनसंख्या, जल, सड़क और बिजली स्थिति', 'en': 'Demographics, water, roads and electricity status'},
    'Government Schemes': {'mr': 'शासकीय योजना व लाभार्थी', 'hi': 'सरकारी योजनाएं एवं लाभार्थी', 'en': 'Government Schemes'},
    'Scheme eligibility and beneficiary lists': {'mr': 'योजना पात्रता व मंजूर लाभार्थी यादी', 'hi': 'योजना पात्रता और स्वीकृत लाभार्थी सूची', 'en': 'Scheme eligibility and beneficiary lists'},
    'Service Configuration': {'mr': 'सेवा व प्रमाणपत्र कॉन्फिगरेशन', 'hi': 'सेवा एवं प्रमाण पत्र कॉन्फ़िगरेशन', 'en': 'Service Configuration'},
    'Enable or disable Gram Panchayat services': {'mr': 'ग्रामपंचायत सेवा सुरू/बंद ठेवा', 'hi': 'ग्राम पंचायत सेवाएं सक्षम या अक्षम करें', 'en': 'Enable or disable Gram Panchayat services'},
    'Announcements': {'mr': 'गाव सूचना व जाहीर प्रकटन', 'hi': 'ग्राम सूचनाएं एवं उद्घोषणा', 'en': 'Announcements'},
    'Gram Sabha and village utility notices': {'mr': 'ग्रामसभा व पाणीपुरवठा सूचना', 'hi': 'ग्राम सभा एवं आवश्यक सेवा सूचनाएं', 'en': 'Gram Sabha and village utility notices'},
    'Action Repair Log': {'mr': 'कार्यवाही व दुरुस्ती व्यवस्थापन', 'hi': 'कार्रवाई एवं मरम्मत लॉग', 'en': 'Action Repair Log'},
    'Log complaint action and repair progress': {'mr': 'तक्रार दुरुस्ती अहवाल नोंदवा', 'hi': 'शिकायत मरम्मत रिपोर्ट दर्ज करें', 'en': 'Log complaint action and repair progress'},
    'Sign Out': {'mr': 'लॉगआउट', 'hi': 'साइन आउट', 'en': 'Sign Out'},
    'Language / भाषा': {'mr': 'भाषा निवडा', 'hi': 'भाषा चुनें', 'en': 'Language / भाषा'},
    'दाखले व अर्ज व्यवस्थापन': {'mr': 'दाखले व अर्ज व्यवस्थापन', 'hi': 'दस्तावेज़ एवं आवेदन प्रबंधन', 'en': 'Document Applications'},
    'नागरिकांचे अर्ज तपासा व मंजूर करा': {'mr': 'नागरिकांचे अर्ज तपासा व मंजूर करा', 'hi': 'नागरिक आवेदनों की समीक्षा और स्वीकृति', 'en': 'Review and approve citizen applications'},
    'नमुना ८ व मालमत्ता नोंद': {'mr': 'नमुना ८ व मालमत्ता नोंद', 'hi': 'नमूना ८ और संपत्ति रिकॉर्ड', 'en': 'Property Records'},
    'मालमत्ता कर व नमुना ८ नोंदी': {'mr': 'मालमत्ता कर व नमुना ८ नोंदी', 'hi': 'संपत्ति कर और नमूना ८ रिकॉर्ड', 'en': 'Property tax and Namuna 8 assessment'},
    'गाव विकास व GPDP आराखडा': {'mr': 'गाव विकास व GPDP आराखडा', 'hi': 'ग्राम विकास एवं जीपीडीपी योजना', 'en': 'Village Development'},
    'विकासकामे, अंदाजपत्रक व खर्च': {'mr': 'विकासकामे, अंदाजपत्रक व खर्च', 'hi': 'विकास कार्य, बजट और व्यय', 'en': 'Development projects, budget and expenses'},
    'गाव माहिती व सुविधा व्यवस्थापन': {'mr': 'गाव माहिती व सुविधा व्यवस्थापन', 'hi': 'गाँव विवरण एवं सुविधा प्रबंधन', 'en': 'Village Profile'},
    'लोकसंख्या, पाणी, रस्ते व वीज स्थिती': {'mr': 'लोकसंख्या, पाणी, रस्ते व वीज स्थिती', 'hi': 'जनसंख्या, जल, सड़क और बिजली स्थिति', 'en': 'Demographics, water, roads and electricity status'},
    'शासकीय योजना व लाभार्थी': {'mr': 'शासकीय योजना व लाभार्थी', 'hi': 'सरकारी योजनाएं एवं लाभार्थी', 'en': 'Government Schemes'},
    'योजना पात्रता व मंजूर लाभार्थी यादी': {'mr': 'योजना पात्रता व मंजूर लाभार्थी यादी', 'hi': 'योजना पात्रता और स्वीकृत लाभार्थी सूची', 'en': 'Scheme eligibility and beneficiary lists'},
    'सेवा व प्रमाणपत्र कॉन्फिगरेशन': {'mr': 'सेवा व प्रमाणपत्र कॉन्फिगरेशन', 'hi': 'सेवा एवं प्रमाण पत्र कॉन्फ़िगरेशन', 'en': 'Service Configuration'},
    'ग्रामपंचायत सेवा सुरू/बंद ठेवा': {'mr': 'ग्रामपंचायत सेवा सुरू/बंद ठेवा', 'hi': 'ग्राम पंचायत सेवाएं सक्षम या अक्षम करें', 'en': 'Enable or disable Gram Panchayat services'},
    'गाव सूचना व जाहीर प्रकटन': {'mr': 'गाव सूचना व जाहीर प्रकटन', 'hi': 'ग्राम सूचनाएं एवं उद्घोषणा', 'en': 'Announcements'},
    'ग्रामसभा व पाणीपुरवठा सूचना': {'mr': 'ग्रामसभा व पाणीपुरवठा सूचना', 'hi': 'ग्राम सभा एवं आवश्यक सेवा सूचनाएं', 'en': 'Gram Sabha and village utility notices'},
    'कार्यवाही व दुरुस्ती व्यवस्थापन': {'mr': 'कार्यवाही व दुरुस्ती व्यवस्थापन', 'hi': 'कार्रवाई एवं मरम्मत लॉग', 'en': 'Action Repair Log'},
    'तक्रार दुरुस्ती अहवाल नोंदवा': {'mr': 'तक्रार दुरुस्ती अहवाल नोंदवा', 'hi': 'शिकायत मरम्मत रिपोर्ट दर्ज करें', 'en': 'Log complaint action and repair progress'},
    'Location coordinates unavailable for this village': {'mr': 'या गावासाठी स्थान निर्देशक (GPS) उपलब्ध नाहीत', 'hi': 'इस गाँव के लिए स्थान निर्देशांक (जीपीएस) उपलब्ध नहीं हैं', 'en': 'Location coordinates unavailable for this village'},
    'GPS map will activate when village coordinates or geotagged complaints are recorded.': {'mr': 'गावाचे भौगोलिक निर्देशक किंवा GPS नोंदणीकृत तक्रारी उपलब्ध झाल्यावर नकाशा सक्रिय होईल.', 'hi': 'गाँव के निर्देशांक या जियोटैग्ड शिकायतें दर्ज होने पर जीपीएस मानचित्र सक्रिय हो जाएगा।', 'en': 'GPS map will activate when village coordinates or geotagged complaints are recorded.'},
    'Command Desk': {'mr': 'नियंत्रण कक्ष', 'hi': 'कमांड डेस्क', 'en': 'Command Desk'},
    'Session expired. Please log in again.': {'mr': 'सत्र समाप्त झाले आहे. कृपया पुन्हा लॉगिन करा.', 'hi': 'सत्र समाप्त हो गया है। कृपया पुनः लॉगिन करें।', 'en': 'Session expired. Please log in again.'},
    'Change Language': {'mr': 'भाषा बदला', 'hi': 'भाषा बदलें', 'en': 'Change Language'},
    'शासकीय योजना केंद्र': {'mr': 'शासकीय योजना केंद्र', 'hi': 'सरकारी योजना केंद्र', 'en': 'Government Schemes Centre'},
    'सर्व योजना': {'mr': 'सर्व योजना', 'hi': 'सभी योजनाएं', 'en': 'All Schemes'},
    'सर्व योजना >': {'mr': 'सर्व योजना >', 'hi': 'सभी योजनाएं >', 'en': 'All Schemes >'},
    'माझे गाव व सुविधा': {'mr': 'माझे गाव व सुविधा', 'hi': 'मेरा गाँव एवं सुविधाएं', 'en': 'My Village & Facilities'},
    'गाव माहिती': {'mr': 'गाव माहिती', 'hi': 'गाँव विवरण', 'en': 'Village Profile'},
    'सार्वजनिक सुविधा': {'mr': 'सार्वजनिक सुविधा', 'hi': 'सार्वजनिक सुविधाएं', 'en': 'Public Facilities'},
    'विकास कामे': {'mr': 'विकास कामे', 'hi': 'विकास कार्य', 'en': 'Development Projects'},
    'ग्राम नकाशा': {'mr': 'ग्राम नकाशा', 'hi': 'ग्राम मानचित्र', 'en': 'Village Map'},
    'माझे प्रोफाईल व सेटिंग्ज': {'mr': 'माझे प्रोफाईल व सेटिंग्ज', 'hi': 'मेरी प्रोफ़ाइल एवं सेटिंग्स', 'en': 'My Profile & Settings'},
    'नागरिक सहभाग व अभिप्राय': {'mr': 'नागरिक सहभाग व अभिप्राय', 'hi': 'नागरिक सहभागिता एवं प्रतिपुष्टि', 'en': 'Citizen Participation & Feedback'},
    'अभिप्राय / सूचना': {'mr': 'अभिप्राय / सूचना', 'hi': 'प्रतिपुष्टि / सुझाव', 'en': 'Feedback / Suggestions'},
    'संपर्क सूची': {'mr': 'संपर्क सूची', 'hi': 'संपर्क सूची', 'en': 'Contact Directory'},
    'नेहमीचे प्रश्न': {'mr': 'नेहमीचे प्रश्न', 'hi': 'अक्सर पूछे जाने वाले प्रश्न', 'en': 'FAQs'},
    'अधिकृत पावती व QR कोड पहा (Digital Receipt)': {'mr': 'अधिकृत पावती व QR कोड पहा (Digital Receipt)', 'hi': 'आधिकारिक रसीद और क्यूआर कोड देखें (Digital Receipt)', 'en': 'View Official Receipt & QR Code (Digital Receipt)'},
    'दाखले अर्जांची स्थिती (Applications Summary)': {'mr': 'दाखले अर्जांची स्थिती (Applications Summary)', 'hi': 'दस्तावेज़ आवेदनों की स्थिति (Applications Summary)', 'en': 'Document Applications Summary'},
    'प्रलंबित अर्ज': {'mr': 'प्रलंबित अर्ज', 'hi': 'लंबित आवेदन', 'en': 'Pending Applications'},
    'मंजूर दाखले': {'mr': 'मंजूर दाखले', 'hi': 'स्वीकृत दस्तावेज़', 'en': 'Approved Certificates'},
    'अलीकडील हालचाली (Recent Activity)': {'mr': 'अलीकडील हालचाली (Recent Activity)', 'hi': 'हालिया गतिविधियाँ (Recent Activity)', 'en': 'Recent Activity'},
    'मसुदा जतन करा': {'mr': 'मसुदा जतन करा', 'hi': 'ड्राफ्ट सहेजें', 'en': 'Save Draft'},
    'मागील अपूर्ण मसुदा उपलब्ध आहे.': {'mr': 'मागील अपूर्ण मसुदा उपलब्ध आहे.', 'hi': 'पिछला अधूरा ड्राफ्ट उपलब्ध है।', 'en': 'Previous incomplete draft is available.'},
    'पुनर्संचयित करा': {'mr': 'पुनर्संचयित करा', 'hi': 'पुनर्स्थापित करें', 'en': 'Restore'},
    'जबाबदार विभाग': {'mr': 'जबाबदार विभाग', 'hi': 'उत्तरदायी विभाग', 'en': 'Responsible Department'},
    'जवळची सार्वजनिक सुविधा निवडा (ऐच्छिक)': {'mr': 'जवळची सार्वजनिक सुविधा निवडा (ऐच्छिक)', 'hi': 'निकटतम सार्वजनिक सुविधा चुनें (वैकल्पिक)', 'en': 'Select nearby public facility (Optional)'},
    'कोणतीही सुविधा नाही': {'mr': 'कोणतीही सुविधा नाही', 'hi': 'कोई सुविधा नहीं', 'en': 'No facility'},
    'तक्रार सविस्तर लिहा, जेणेकरून अधिकाऱ्यांना त्वरीत निवारण करता येईल.': {'mr': 'तक्रार सविस्तर लिहा, जेणेकरून अधिकाऱ्यांना त्वरीत निवारण करता येईल.', 'hi': 'शिकायत विस्तार से लिखें, ताकि अधिकारी त्वरित समाधान कर सकें।', 'en': 'Please provide more details for faster resolution.'},
    'अधिकृत पावती व डिजिटल सत्यापन': {'mr': 'अधिकृत पावती व डिजिटल सत्यापन', 'hi': 'आधिकारिक रसीद एवं डिजिटल सत्यापन', 'en': 'Official Receipt & Digital Verification'},
    'पावती संदर्भ क्रमांक': {'mr': 'पावती संदर्भ क्रमांक', 'hi': 'रसीद संदर्भ संख्या', 'en': 'Receipt Reference Number'},
    'डिजिटल QR पडताळणी कोड': {'mr': 'डिजिटल QR पडताळणी कोड', 'hi': 'डिजिटल क्यूआर सत्यापन कोड', 'en': 'Digital QR Verification Code'},
    'संदर्भ क्रमांक कॉपी केला': {'mr': 'संदर्भ क्रमांक कॉपी केला', 'hi': 'संदर्भ संख्या कॉपी की गई', 'en': 'Reference number copied'},
    'पावती बंद करा': {'mr': 'पावती बंद करा', 'hi': 'रसीद बंद करें', 'en': 'Close Receipt'},
    'योजना जतन केली': {'mr': 'योजना जतन केली', 'hi': 'योजना सहेजी गई', 'en': 'Scheme bookmarked'},
    'योजना काढण्यात आली': {'mr': 'योजना काढण्यात आली', 'hi': 'योजना हटा दी गई', 'en': 'Scheme removed'},
    'कोणतीही योजना सापडली नाही.': {'mr': 'कोणतीही योजना सापडली नाही.', 'hi': 'कोई योजना नहीं मिली।', 'en': 'No schemes found.'},
    'अधिकृत पोर्टलवर माहिती पहा': {'mr': 'अधिकृत पोर्टलवर माहिती पहा', 'hi': 'आधिकारिक पोर्टल पर जानकारी देखें', 'en': 'View details on Official Portal'},
    'सार्वजनिक सुविधांची माहिती उपलब्ध नाही.': {'mr': 'सार्वजनिक सुविधांची माहिती उपलब्ध नाही.', 'hi': 'सार्वजनिक सुविधाओं की जानकारी उपलब्ध नहीं है।', 'en': 'Public facilities data is unavailable.'},
    'सध्या कोणतीही विकास कामे प्रलंबित नाहीत.': {'mr': 'सध्या कोणतीही विकास कामे प्रलंबित नाहीत.', 'hi': 'वर्तमान में कोई विकास कार्य लंबित नहीं है।', 'en': 'No development projects pending.'},
    'नागरिक गोपनीयता: फक्त सार्वजनिक सुविधा व कार्यालये दर्शविली आहेत.': {'mr': 'नागरिक गोपनीयता: फक्त सार्वजनिक सुविधा व कार्यालये दर्शविली आहेत.', 'hi': 'नागरिक गोपनीयता: केवल सार्वजनिक सुविधाएं और कार्यालय दिखाए गए हैं।', 'en': 'Citizen Privacy: Only public facilities & offices are shown.'},
    'मसुदे हटवले.': {'mr': 'मसुदे हटवले.', 'hi': 'ड्राफ्ट हटाए गए।', 'en': 'Drafts cleared.'},
    'आपला मौल्यवान अभिप्राय / सूचना ग्रामपंचायतीकडे यशस्वीरीत्या नोंदवला गेला आहे.': {'mr': 'आपला मौल्यवान अभिप्राय / सूचना ग्रामपंचायतीकडे यशस्वीरीत्या नोंदवला गेला आहे.', 'hi': 'आपकी मूल्यवान प्रतिपुष्टि / सुझाव ग्राम पंचायत में सफलतापूर्वक दर्ज कर लिया गया है।', 'en': 'Your feedback/suggestion has been successfully submitted to the Gram Panchayat.'},
    'अभिप्राय नोंदवण्यात अडचण आली. कृपया पुन्हा प्रयत्न करा.': {'mr': 'अभिप्राय नोंदवण्यात अडचण आली. कृपया पुन्हा प्रयत्न करा.', 'hi': 'प्रतिपुष्टि दर्ज करने में समस्या आई। कृपया पुनः प्रयास करें।', 'en': 'Error submitting feedback. Please try again.'},
    'गावाच्या विकासात आपले मत महत्त्वाचे': {'mr': 'गावाच्या विकासात आपले मत महत्त्वाचे', 'hi': 'गाँव के विकास में आपकी राय महत्वपूर्ण है', 'en': 'Your voice matters in village development'},
    'ग्रामपंचायतीच्या सेवांचे मूल्यांकन करा किंवा सुधारणेसाठी सूचना नोंदवा.': {'mr': 'ग्रामपंचायतीच्या सेवांचे मूल्यांकन करा किंवा सुधारणेसाठी सूचना नोंदवा.', 'hi': 'ग्राम पंचायत सेवाओं का मूल्यांकन करें या सुधार के लिए सुझाव दें।', 'en': 'Rate Gram Panchayat services or submit suggestions for improvement.'},
    'अभिप्राय प्रकार (Feedback Type)': {'mr': 'अभिप्राय प्रकार (Feedback Type)', 'hi': 'प्रतिपुष्टि प्रकार (Feedback Type)', 'en': 'Feedback Type'},
    'गाव सुधारणा सूचना': {'mr': 'गाव सुधारणा सूचना', 'hi': 'गाँव सुधार सुझाव', 'en': 'Village Improvement Suggestion'},
    'सेवा समाधान': {'mr': 'सेवा समाधान', 'hi': 'सेवा संतुष्टि', 'en': 'Service Satisfaction'},
    'समाधान रेटिंग (Overall Rating)': {'mr': 'समाधान रेटिंग (Overall Rating)', 'hi': 'संतुष्टि रेटिंग (Overall Rating)', 'en': 'Satisfaction Rating'},
    'आपली सूचना किंवा अभिप्राय तपशील (Comments)': {'mr': 'आपली सूचना किंवा अभिप्राय तपशील (Comments)', 'hi': 'आपके सुझाव या प्रतिपुष्टि विवरण (Comments)', 'en': 'Your Comments / Suggestions'},
    'अभिप्राय सादर करा (Submit Feedback)': {'mr': 'अभिप्राय सादर करा (Submit Feedback)', 'hi': 'प्रतिपुष्टि प्रस्तुत करें (Submit Feedback)', 'en': 'Submit Feedback'},
    'कृपया आपला अभिप्राय किंवा सूचना लिहा.': {'mr': 'कृपया आपला अभिप्राय किंवा सूचना लिहा.', 'hi': 'कृपया अपनी प्रतिपुष्टि या सुझाव लिखें।', 'en': 'Please enter your feedback or suggestion.'},
    'तक्रार मसुदा सुरक्षित जतन केला.': {'mr': 'तक्रार मसुदा सुरक्षित जतन केला.', 'hi': 'शिकायत का ड्राफ्ट सुरक्षित सहेज लिया गया।', 'en': 'Complaint draft saved successfully.'},
    'मसुदा यशस्वीरीत्या लोड केला.': {'mr': 'मसुदा यशस्वीरीत्या लोड केला.', 'hi': 'ड्राफ्ट सफलतापूर्वक लोड किया गया।', 'en': 'Draft loaded successfully.'},
    'आपला अपूर्ण तक्रार मसुदा जतन आहे. पूर्ण करण्यासाठी येथे दाबा.': {'mr': 'आपला अपूर्ण तक्रार मसुदा जतन आहे. पूर्ण करण्यासाठी येथे दाबा.', 'hi': 'आपका अधूरा शिकायत ड्राफ्ट सहेजा हुआ है। पूरा करने के लिए यहाँ दबाएँ।', 'en': 'You have an incomplete complaint draft. Tap here to resume.'},
    'अभिप्राय / समाधान रेटिंग नोंदवा': {'mr': 'अभिप्राय / समाधान रेटिंग नोंदवा', 'hi': 'प्रतिपुष्टि / संतुष्टि रेटिंग दर्ज करें', 'en': 'Submit Feedback / Satisfaction Rating'},
    'नागरिक व लाभार्थी निर्देशिका': {'mr': 'नागरिक व लाभार्थी निर्देशिका', 'hi': 'नागरिक एवं लाभार्थी निर्देशिका', 'en': 'Citizen & Beneficiary Directory'},
    'नोंदणीकृत नागरिक व सेवा इतिहास': {'mr': 'नोंदणीकृत नागरिक व सेवा इतिहास', 'hi': 'पंजीकृत नागरिक एवं सेवा इतिहास', 'en': 'Registered Citizens & Service History'},
    'नागरिक अभिप्राय व सहभाग कक्ष': {'mr': 'नागरिक अभिप्राय व सहभाग कक्ष', 'hi': 'नागरिक प्रतिपुष्टि एवं सहभागिता कक्ष', 'en': 'Citizen Feedback & Participation Desk'},
    'गावासाठी सूचना व सेवा अभिप्राय': {'mr': 'गावासाठी सूचना व सेवा अभिप्राय', 'hi': 'गाँव हेतु सुझाव एवं सेवा प्रतिपुष्टि', 'en': 'Village Suggestions & Service Feedback'},
    'नागरिक निर्देशिका': {'mr': 'नागरिक निर्देशिका', 'hi': 'नागरिक निर्देशिका', 'en': 'Citizens Directory'},
    'अभिप्राय कक्ष': {'mr': 'अभिप्राय कक्ष', 'hi': 'प्रतिपुष्टि कक्ष', 'en': 'Feedback Desk'},
    'अभिप्राय कृती नोंदवा': {'mr': 'अभिप्राय कृती नोंदवा', 'hi': 'प्रतिपुष्टि कार्रवाई दर्ज करें', 'en': 'Record Feedback Action'},
    'कृती स्थिती निवडा:': {'mr': 'कृती स्थिती निवडा:', 'hi': 'कार्रवाई स्थिति चुनें:', 'en': 'Select Action Status:'},
    'तपासले / विचाराधीन': {'mr': 'तपासले / विचाराधीन', 'hi': 'समीक्षित / विचाराधीन', 'en': 'Reviewed / In Consideration'},
    'मंजूर केले': {'mr': 'मंजूर केले', 'hi': 'स्वीकृत किया गया', 'en': 'Approved'},
    'अंमलात आणले': {'mr': 'अंमलात आणले', 'hi': 'लागू किया गया', 'en': 'Implemented'},
    'पूर्ण / बंद': {'mr': 'पूर्ण / बंद', 'hi': 'पूर्ण / बंद', 'en': 'Completed / Closed'},
    'अधिकाऱ्याचा शेरा / कृती नोंद:': {'mr': 'अधिकाऱ्याचा शेरा / कृती नोंद:', 'hi': 'अधिकारी की टिप्पणी / कार्रवाई नोट:', 'en': 'Officer Remarks / Action Note:'},
    'उदा. पाणी पुरवठा ऑपरेटरला सूचना दिली आहे.': {'mr': 'उदा. पाणी पुरवठा ऑपरेटरला सूचना दिली आहे.', 'hi': 'उदा. जलापूर्ति ऑपरेटर को निर्देश दिया गया है।', 'en': 'e.g. Instructed the water supply operator.'},
    'अधिकाऱ्याची कृती': {'mr': 'अधिकाऱ्याची कृती', 'hi': 'अधिकारी की कार्रवाई', 'en': 'Officer Action'},
    'कृती / शेरा नोंदवा': {'mr': 'कृती / शेरा नोंदवा', 'hi': 'कार्रवाई / टिप्पणी दर्ज करें', 'en': 'Record Action / Remarks'},
    'गावासाठी सूचना': {'mr': 'गावासाठी सूचना', 'hi': 'गाँव हेतु सुझाव', 'en': 'Village Suggestion'},
    'तक्रार निवारण अभिप्राय': {'mr': 'तक्रार निवारण अभिप्राय', 'hi': 'शिकायत निवारण प्रतिपुष्टि', 'en': 'Grievance Redressal Feedback'},
    'शासकीय सेवा अभिप्राय': {'mr': 'शासकीय सेवा अभिप्राय', 'hi': 'शासकीय सेवा प्रतिपुष्टि', 'en': 'Government Service Feedback'},
    'सर्व अभिप्राय': {'mr': 'सर्व अभिप्राय', 'hi': 'सभी प्रतिपुष्टियां', 'en': 'All Feedback'},
    'कोणताही अभिप्राय उपलब्ध नाही.': {'mr': 'कोणताही अभिप्राय उपलब्ध नाही.', 'hi': 'कोई प्रतिपुष्टि उपलब्ध नहीं है।', 'en': 'No feedback available.'},
    'एकूण नागरिक': {'mr': 'एकूण नागरिक', 'hi': 'कुल नागरिक', 'en': 'Total Citizens'},
    'दाखल तक्रारी': {'mr': 'दाखल तक्रारी', 'hi': 'दाखिल शिकायतें', 'en': 'Lodged Complaints'},
    'सेवा अर्ज': {'mr': 'सेवा अर्ज', 'hi': 'सेवा आवेदन', 'en': 'Service Applications'},
    'नागरिकाचे नाव, फोन किंवा ईमेल शोधा...': {'mr': 'नागरिकाचे नाव, फोन किंवा ईमेल शोधा...', 'hi': 'नागरिक का नाम, फोन या ईमेल खोजें...', 'en': 'Search citizen name, phone, or email...'},
    'सर्व नागरिक': {'mr': 'सर्व नागरिक', 'hi': 'सभी नागरिक', 'en': 'All Citizens'},
    'तक्रारदार नागरिक': {'mr': 'तक्रारदार नागरिक', 'hi': 'शिकायतकर्ता नागरिक', 'en': 'Complainant Citizens'},
    'दाखले अर्जदार': {'mr': 'दाखले अर्जदार', 'hi': 'प्रमाणपत्र आवेदक', 'en': 'Certificate Applicants'},
    'कोणतेही नागरिक आढळले नाहीत.': {'mr': 'कोणतेही नागरिक आढळले नाहीत.', 'hi': 'कोई नागरिक नहीं मिले।', 'en': 'No citizens found.'},
    'नोंदवलेल्या तक्रारी': {'mr': 'नोंदवलेल्या तक्रारी', 'hi': 'दर्ज शिकायतें', 'en': 'Registered Complaints'},
    'दाखले अर्ज': {'mr': 'दाखले अर्ज', 'hi': 'प्रमाणपत्र आवेदन', 'en': 'Certificate Applications'},
};
}
