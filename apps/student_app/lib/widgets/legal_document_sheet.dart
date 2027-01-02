import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../screens/testkosh_theme.dart';
import '../services/language_service.dart';

enum LegalDocumentType {
  privacyPolicy,
  termsOfUse,
}

Future<void> showLegalDocumentSheet(
  BuildContext context, {
  required LegalDocumentType type,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: context.tk.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
    ),
    builder: (_) => _LegalDocumentSheet(type: type),
  );
}

class _LegalSection {
  final String titleHi;
  final String titleEn;
  final String bodyHi;
  final String bodyEn;

  const _LegalSection({
    required this.titleHi,
    required this.titleEn,
    required this.bodyHi,
    required this.bodyEn,
  });
}

class _LegalDocumentSheet extends StatelessWidget {
  final LegalDocumentType type;

  const _LegalDocumentSheet({required this.type});

  static const String _legalBaseUrl =
      'https://sukhdev95.github.io/testkosh-legal/';

  static const List<_LegalSection> _privacySections = [
    _LegalSection(
      titleHi: '1. इस नीति के बारे में',
      titleEn: '1. About this policy',
      bodyHi:
          'TestKosh राजस्थान की प्रतियोगी परीक्षाओं की तैयारी के लिए एक मोबाइल ऐप है, जिसमें पिछले वर्षों के प्रश्न (PYQ), विषयवार टेस्ट, मॉडल पेपर और डेली करंट अफेयर्स क्विज़ मिलते हैं। यह गोपनीयता नीति बताती है कि हम कौन-सी जानकारी लेते हैं, क्यों लेते हैं और आपके पास क्या विकल्प हैं। ऐप का उपयोग करके आप इस नीति से सहमत होते हैं।',
      bodyEn:
          'TestKosh is a mobile app for practising Rajasthan competitive exams through previous-year questions, subject-wise tests, model papers and a daily current affairs quiz. This Privacy Policy explains what information we collect, why we collect it and the choices you have. By using the app you agree to this policy.',
    ),
    _LegalSection(
      titleHi: '2. हम कौन-सी जानकारी लेते हैं',
      titleEn: '2. Information we collect',
      bodyHi:
          '• खाता जानकारी: आपका नाम, ईमेल और/या मोबाइल नंबर। Google से लॉगिन करने पर Google से आपका नाम, ईमेल और प्रोफ़ाइल फ़ोटो का लिंक मिलता है।\n'
          '• टेस्ट गतिविधि: आपके दिए टेस्ट, उत्तर, स्कोर, लगा समय, बुकमार्क और डेली क्विज़ स्ट्रीक।\n'
          '• डिवाइस और तकनीकी जानकारी: पुश-नोटिफिकेशन टोकन, फ़ोन मॉडल, एंड्रॉइड और ऐप वर्ज़न।\n'
          '• सहायता संदेश: गलत प्रश्न की रिपोर्ट या मदद के लिए भेजे गए संदेश।\n\n'
          'हम आपकी सटीक लोकेशन, कॉन्टैक्ट, SMS, फ़ोटो, माइक्रोफ़ोन या कैमरा का डेटा नहीं लेते।',
      bodyEn:
          '• Account information: your name, email address and/or phone number. If you choose Google sign-in, we receive your name, email address and profile picture link from Google.\n'
          '• Test activity: the tests you attempt, answers, scores, time taken, bookmarks and daily quiz streaks.\n'
          '• Device & technical info: push-notification token, device model, Android version and app version.\n'
          '• Support messages: anything you send when reporting a question or asking for help.\n\n'
          'We do NOT collect your precise location, contacts, SMS, photos, microphone or camera data.',
    ),
    _LegalSection(
      titleHi: '3. हम जानकारी का उपयोग कैसे करते हैं',
      titleEn: '3. How we use your information',
      bodyHi:
          '• आपका खाता बनाने, लॉगिन रखने और टेस्ट देने की सुविधा के लिए।\n'
          '• रिज़ल्ट, रैंक, पर्सेंटाइल और विषयवार एनालिसिस निकालने के लिए।\n'
          '• डेली क्विज़ रिमाइंडर और नए टेस्ट की सूचना भेजने के लिए (आप फ़ोन की सेटिंग में इन्हें बंद कर सकते हैं)।\n'
          '• ऐप को सुरक्षित रखने, दुरुपयोग रोकने और त्रुटियाँ सुधारने के लिए।',
      bodyEn:
          '• To create and manage your account and let you take tests.\n'
          '• To calculate results, rank, percentile and topic-wise analysis.\n'
          '• To send notifications such as daily quiz reminders and new test alerts (you can turn these off in phone settings).\n'
          '• To keep the app secure, prevent misuse and fix errors.',
    ),
    _LegalSection(
      titleHi: '4. तृतीय-पक्ष सेवाएँ व जानकारी साझा करना',
      titleEn: '4. Third-party services & sharing',
      bodyHi:
          'हम भरोसेमंद सेवा-प्रदाताओं (Supabase — डेटाबेस व लॉगिन, Google Firebase Cloud Messaging — पुश नोटिफिकेशन, Google Play — ऐप वितरण) का उपयोग करते हैं। हम आपकी व्यक्तिगत जानकारी बेचते नहीं हैं और विज्ञापनदाताओं के साथ साझा नहीं करते।',
      bodyEn:
          'We use trusted providers (Supabase for database and login, Google Firebase Cloud Messaging for push notifications, Google Play for distribution). We do not sell your personal information and never share it with advertisers.',
    ),
    _LegalSection(
      titleHi: '5. डेटा सुरक्षा, रखना और हटाना',
      titleEn: '5. Data security, retention & deletion',
      bodyHi:
          'आपका डेटा एन्क्रिप्टेड (HTTPS) कनेक्शन से भेजा जाता है। जब तक आपका खाता सक्रिय है, हम आपका डेटा रखते हैं। आप ऐप के अंदर (प्रोफ़ाइल → खाता हटाएँ) से कभी भी अपना खाता और उससे जुड़ा डेटा हटा सकते हैं।',
      bodyEn:
          'Data is transmitted over encrypted (HTTPS) connections and stored with access controls. You can delete your account and associated data anytime from within the app (Profile → Delete Account).',
    ),
    _LegalSection(
      titleHi: '6. आपके अधिकार, बच्चे और संपर्क',
      titleEn: '6. Your rights, children & contact',
      bodyHi:
          'यह ऐप 13 वर्ष से कम आयु के बच्चों के लिए नहीं है। हम भारत के लागू कानूनों (IT Act 2000 व DPDP Act 2023) का पालन करते हैं।\n'
          'किसी भी प्रश्न या शिकायत के लिए संपर्क करें: testkosh.app@gmail.com (हम 7 कार्य-दिवसों में उत्तर देने का प्रयास करते हैं)।',
      bodyEn:
          'TestKosh is not directed to children under 13. We follow applicable Indian laws including the IT Act, 2000 and DPDP Act, 2023.\n'
          'For any privacy question or complaint, write to: testkosh.app@gmail.com (we aim to respond within 7 working days).',
    ),
  ];

  static const List<_LegalSection> _termsSections = [
    _LegalSection(
      titleHi: '1. स्वीकृति',
      titleEn: '1. Acceptance',
      bodyHi:
          'ये उपयोग की शर्तें TestKosh ऐप के आपके उपयोग पर लागू होती हैं। खाता बनाकर या ऐप का उपयोग करके आप इन शर्तों और हमारी गोपनीयता नीति से सहमत होते हैं।',
      bodyEn:
          'These Terms of Use govern your use of the TestKosh app. By creating an account or using the app you agree to these Terms and our Privacy Policy.',
    ),
    _LegalSection(
      titleHi: '2. स्वतंत्र प्लेटफ़ॉर्म और सामग्री अस्वीकरण',
      titleEn: '2. Independent platform & disclaimer',
      bodyHi:
          '• TestKosh एक स्वतंत्र परीक्षा-तैयारी ऐप है। यह RPSC, RSSB या किसी भी सरकारी संस्था से संबद्ध, संचालित या अनुमोदित नहीं है।\n'
          '• पिछले वर्षों के प्रश्न सार्वजनिक रूप से उपलब्ध आधिकारिक प्रश्न-पत्रों से अभ्यास हेतु लिए गए हैं।\n'
          '• परीक्षा तिथि, पाठ्यक्रम, पात्रता और आधिकारिक उत्तर-कुंजी हमेशा संबंधित संस्था की आधिकारिक वेबसाइट से जाँचें।\n'
          '• TestKosh के उपयोग से किसी परीक्षा में चयन या रैंक की गारंटी नहीं मिलती।',
      bodyEn:
          '• TestKosh is an independent exam-preparation app. It is NOT affiliated with, endorsed by, or operated by RPSC, RSSB, or any government body.\n'
          '• Previous-year questions are sourced from publicly available official papers for practice.\n'
          '• Always verify exam dates, syllabus, eligibility and official answer keys from the official conducting body website.\n'
          '• Using TestKosh does not guarantee selection, rank or marks in any exam.',
    ),
    _LegalSection(
      titleHi: '3. आपका खाता और स्वीकार्य उपयोग',
      titleEn: '3. Your account & acceptable use',
      bodyHi:
          '• सही जानकारी दें, अपना पासवर्ड सुरक्षित रखें और खाता साझा न करें (न्यूनतम आयु 13 वर्ष)।\n'
          '• प्रश्नों, व्याख्याओं या टेस्ट को थोक में कॉपी, स्क्रैप, रिकॉर्ड या पुनर्वितरित करना मना है।\n'
          '• बॉट, एकाधिक खाते या रैंकिंग में हेराफेरी करने पर खाता निलंबित या बंद किया जा सकता है।',
      bodyEn:
          '• Provide accurate information, keep your login safe and do not share your account (minimum age 13).\n'
          '• Do not copy, scrape, record, resell or redistribute questions, explanations or tests in bulk.\n'
          '• Using bots, multiple accounts or manipulating rankings may result in account suspension or termination.',
    ),
    _LegalSection(
      titleHi: '4. बौद्धिक संपदा व दायित्व की सीमा',
      titleEn: '4. Intellectual property & liability',
      bodyHi:
          'ऐप का डिज़ाइन, व्याख्याएँ और सॉफ़्टवेयर TestKosh के हैं; मूल परीक्षा-पत्र उनके संबंधित प्राधिकरणों के हैं। ऐप का उपयोग केवल व्यक्तिगत, गैर-व्यावसायिक तैयारी के लिए करें। ऐप "जैसा है" के आधार पर उपलब्ध है।',
      bodyEn:
          'The app design, explanations and software belong to TestKosh; original exam papers belong to their respective authorities. Use content strictly for personal, non-commercial study. The app is provided "as is".',
    ),
    _LegalSection(
      titleHi: '5. लागू कानून और संपर्क',
      titleEn: '5. Governing law & contact',
      bodyHi:
          'इन शर्तों पर भारत के कानून लागू होते हैं। किसी भी प्रश्न के लिए संपर्क करें: testkosh.app@gmail.com',
      bodyEn:
          'These Terms are governed by the laws of India. For questions, contact: testkosh.app@gmail.com',
    ),
  ];

  Future<void> _openInBrowser(BuildContext context, LanguageService language) async {
    final page = type == LegalDocumentType.privacyPolicy
        ? 'privacy-policy.html'
        : 'terms.html';
    final uri = Uri.parse('$_legalBaseUrl$page');
    try {
      final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!opened && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              language.text(
                hi: 'वेब पेज नहीं खुल पाया।',
                en: 'Could not open the web page.',
              ),
            ),
          ),
        );
      }
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              language.text(
                hi: 'वेब पेज खोलने में समस्या आई।',
                en: 'Unable to open the web page.',
              ),
            ),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final tk = context.tk;
    final language = LanguageService.of(context);
    final isPrivacy = type == LegalDocumentType.privacyPolicy;
    final sections = isPrivacy ? _privacySections : _termsSections;

    final title = isPrivacy
        ? language.text(hi: 'गोपनीयता नीति', en: 'Privacy Policy')
        : language.text(hi: 'उपयोग की शर्तें', en: 'Terms of Use');

    final updatedText = isPrivacy
        ? language.text(
            hi: 'अंतिम अपडेट: 30 दिसंबर 2026',
            en: 'Last updated: 30 December 2026',
          )
        : language.text(
            hi: 'अंतिम अपडेट: 10 दिसंबर 2026',
            en: 'Last updated: 10 December 2026',
          );

    return DraggableScrollableSheet(
      initialChildSize: 0.86,
      minChildSize: 0.55,
      maxChildSize: 0.95,
      expand: false,
      builder: (context, scrollController) {
        return Column(
          children: [
            const SizedBox(height: 10),
            Container(
              width: 42,
              height: 4,
              decoration: BoxDecoration(
                color: tk.border,
                borderRadius: BorderRadius.circular(99),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 14, 10, 12),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: tk.primary.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      isPrivacy
                          ? Icons.privacy_tip_outlined
                          : Icons.description_outlined,
                      color: tk.primary,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            color: tk.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          updatedText,
                          style: TextStyle(
                            fontSize: 11.5,
                            color: tk.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: Icon(Icons.close_rounded, color: tk.textSecondary),
                    tooltip: language.text(hi: 'बंद करें', en: 'Close'),
                  ),
                ],
              ),
            ),
            Divider(height: 1, color: tk.border),
            Expanded(
              child: ListView.separated(
                controller: scrollController,
                padding: const EdgeInsets.fromLTRB(18, 14, 18, 20),
                itemCount: sections.length + 1,
                separatorBuilder: (_, _) => const SizedBox(height: 12),
                itemBuilder: (context, index) {
                  if (index == sections.length) {
                    return Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        language.text(
                          hi: '© TestKosh — स्वतंत्र परीक्षा-तैयारी ऐप, RPSC, RSSB या किसी सरकारी संस्था से संबद्ध नहीं।',
                          en: '© TestKosh — Independent exam-preparation app, not affiliated with RPSC, RSSB or any government body.',
                        ),
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: tk.textMuted,
                          height: 1.45,
                        ),
                      ),
                    );
                  }
                  final section = sections[index];
                  return Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: tk.background,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: tk.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          language.text(
                            hi: section.titleHi,
                            en: section.titleEn,
                          ),
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: tk.primary,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          language.text(
                            hi: section.bodyHi,
                            en: section.bodyEn,
                          ),
                          style: TextStyle(
                            fontSize: 13,
                            color: tk.textPrimary,
                            height: 1.5,
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
            Divider(height: 1, color: tk.border),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
              child: Row(
                children: [
                  TextButton.icon(
                    onPressed: () => _openInBrowser(context, language),
                    icon: const Icon(Icons.open_in_new_rounded, size: 16),
                    label: Text(
                      language.text(hi: 'वेब पर खोलें', en: 'Open on Web'),
                    ),
                  ),
                  const Spacer(),
                  ElevatedButton(
                    onPressed: () => Navigator.of(context).pop(),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: tk.primary,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: Text(
                      language.text(hi: 'समझ गया / बंद करें', en: 'Close'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}
