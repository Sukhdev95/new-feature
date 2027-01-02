import 'package:material_ui/material_ui.dart';

import '../screens/testkosh_theme.dart';
import '../services/language_service.dart';

class _ExamGuideInfo {
  final String patternHi;
  final String patternEn;
  final String negativeHi;
  final String negativeEn;
  final String cutoffHi;
  final String cutoffEn;
  final List<String> syllabusHi;
  final List<String> syllabusEn;

  const _ExamGuideInfo({
    required this.patternHi,
    required this.patternEn,
    required this.negativeHi,
    required this.negativeEn,
    required this.cutoffHi,
    required this.cutoffEn,
    required this.syllabusHi,
    required this.syllabusEn,
  });
}

const Map<String, _ExamGuideInfo> _examGuides = {
  'cet': _ExamGuideInfo(
    patternHi: '150 प्रश्न • 300 अंक • 3 घंटे (स्नातक व 12वीं स्तर)',
    patternEn: '150 Questions • 300 Marks • 3 Hours (Graduate & 12th Level)',
    negativeHi: 'कोई नकारात्मक अंकन नहीं (RSSB पात्रता नियम अनुसार)',
    negativeEn: 'No negative marking (as per RSSB eligibility rules)',
    cutoffHi: 'न्यूनतम 40% पात्रता अंक (SC/ST: 35%)',
    cutoffEn: 'Minimum 40% qualifying marks (SC/ST: 35%)',
    syllabusHi: [
      'राजस्थान का इतिहास, कला, संस्कृति, साहित्य और भूगोल',
      'भारत व राजस्थान की राजव्यवस्था एवं अर्थव्यवस्था',
      'दैनिक विज्ञान, तर्कशक्ति व मानसिक योग्यता (Reasoning & Maths)',
      'सामान्य हिंदी, सामान्य अंग्रेजी व कंप्यूटर का आधारभूत ज्ञान',
      'समसामयिक घटनाएँ (Current Affairs)',
    ],
    syllabusEn: [
      'Rajasthan History, Art, Culture, Literature & Geography',
      'Indian & Rajasthan Polity and Economy',
      'Everyday Science, Logical Reasoning & Quantitative Aptitude',
      'General Hindi, General English & Basic Computer Knowledge',
      'Current Affairs (State, National & International)',
    ],
  ),
  'ras': _ExamGuideInfo(
    patternHi: 'प्रारंभिक (Pre): 150 प्रश्न • 200 अंक • 3 घंटे',
    patternEn: 'Prelims: 150 Questions • 200 Marks • 3 Hours',
    negativeHi: 'प्रत्येक गलत उत्तर पर 1/3 अंक की कटौती',
    negativeEn: '1/3 negative marking for each wrong answer',
    cutoffHi: 'सामान्य (Gen) संदर्भ रेंज: ~85–100 / 200 अंक',
    cutoffEn: 'General indicative range: ~85–100 / 200 marks',
    syllabusHi: [
      'राजस्थान का इतिहास, कला-संस्कृति, भूगोल, राजव्यवस्था व अर्थव्यवस्था',
      'भारत का इतिहास, भूगोल, संविधान व आर्थिक अवधारणाएँ',
      'विज्ञान एवं प्रौद्योगिकी (Science & Technology)',
      'तार्किक विवेचन एवं मानसिक योग्यता (Reasoning & Maths)',
      'राजस्थान, भारत व विश्व के समसामयिक मुद्दे',
    ],
    syllabusEn: [
      'Rajasthan History, Culture, Geography, Polity & Economy',
      'Indian History, Geography, Constitution & Economy',
      'Science & Technology',
      'Reasoning & Mental Ability',
      'State, National & International Current Affairs',
    ],
  ),
  'reet': _ExamGuideInfo(
    patternHi: '150 प्रश्न • 150 अंक • 2 घंटे 30 मिनट (पात्रता परीक्षा)',
    patternEn: '150 Questions • 150 Marks • 2h 30m (Eligibility Exam)',
    negativeHi: 'पात्रता में कोई नकारात्मक अंकन नहीं (मुख्य परीक्षा में 1/3)',
    negativeEn: 'No negative marking in Eligibility (1/3 in Mains)',
    cutoffHi: 'पात्रता: सामान्य 60% (90 अंक), आरक्षित वर्ग 55% (82.5 अंक)',
    cutoffEn: 'Qualifying: General 60% (90), Reserved 55% (82.5)',
    syllabusHi: [
      'बाल विकास एवं शिक्षाशास्त्र (CDP)',
      'भाषा-I (हिंदी/अंग्रेजी/संस्कृत) एवं भाषा-II',
      'गणित व पर्यावरण अध्ययन (Level-1) / विज्ञान-गणित या सामाजिक अध्ययन (Level-2)',
      'राजस्थान सामान्य ज्ञान व शैक्षिक परिदृश्य (मुख्य परीक्षा हेतु)',
    ],
    syllabusEn: [
      'Child Development & Pedagogy (CDP)',
      'Language-I & Language-II (Hindi / English / Sanskrit)',
      'Maths & EVS (Level-1) / Science-Maths or Social Studies (Level-2)',
      'Rajasthan GK & Educational Scenario (for Mains)',
    ],
  ),
  'rajasthan_police': _ExamGuideInfo(
    patternHi: 'कांस्टेबल: 150 प्रश्न (150 अंक) | SI: दो पेपर (400 अंक)',
    patternEn: 'Constable: 150 Qs (150 Marks) | SI: Two Papers (400 Marks)',
    negativeHi: 'कांस्टेबल: 1/4 कटौती | SI: 1/3 कटौती',
    negativeEn: 'Constable: 1/4 negative | SI: 1/3 negative marking',
    cutoffHi: 'सामान्य संदर्भ रेंज: ~65%–75% (जिला/श्रेणी अनुसार)',
    cutoffEn: 'General indicative range: ~65%–75% (varies by district/category)',
    syllabusHi: [
      'विवेचना, तार्किक योग्यता व कंप्यूटर सामान्य ज्ञान',
      'राजस्थान का इतिहास, संस्कृति, भूगोल व राजव्यवस्था',
      'सामान्य ज्ञान, सामान्य विज्ञान व समसामयिक विषय',
      'SI हेतु अलग से 200 अंकों का सामान्य हिंदी पेपर',
    ],
    syllabusEn: [
      'Reasoning, Logical Ability & Basic Computer Knowledge',
      'Rajasthan History, Culture, Geography & Polity',
      'General Knowledge, General Science & Current Affairs',
      'Dedicated 200-mark General Hindi Paper for SI',
    ],
  ),
  'patwari': _ExamGuideInfo(
    patternHi: '150 प्रश्न • 300 अंक • 3 घंटे',
    patternEn: '150 Questions • 300 Marks • 3 Hours',
    negativeHi: 'प्रत्येक गलत उत्तर पर 1/3 अंक की कटौती',
    negativeEn: '1/3 negative marking for each wrong answer',
    cutoffHi: 'सामान्य संदर्भ रेंज: ~210–225 / 300 अंक',
    cutoffEn: 'General indicative range: ~210–225 / 300 marks',
    syllabusHi: [
      'सामान्य विज्ञान, भारत का इतिहास, भूगोल, राजव्यवस्था व करंट अफेयर्स',
      'राजस्थान का भूगोल, इतिहास, संस्कृति व प्रशासनिक व्यवस्था',
      'सामान्य हिंदी व सामान्य अंग्रेजी',
      'मानसिक योग्यता, तर्कशक्ति व आधारभूत संख्यात्मक दक्षता',
      'बेसिक कंप्यूटर ज्ञान',
    ],
    syllabusEn: [
      'General Science, Indian History, Geography, Polity & Current Affairs',
      'Rajasthan Geography, History, Culture & Administration',
      'General Hindi & General English',
      'Mental Ability, Reasoning & Basic Numerical Efficiency',
      'Basic Computer Knowledge',
    ],
  ),
  'vdo': _ExamGuideInfo(
    patternHi: 'मुख्य परीक्षा: 160 प्रश्न • 200 अंक • 3 घंटे',
    patternEn: 'Mains: 160 Questions • 200 Marks • 3 Hours',
    negativeHi: 'प्रत्येक गलत उत्तर पर 1/3 अंक की कटौती',
    negativeEn: '1/3 negative marking for each wrong answer',
    cutoffHi: 'सामान्य संदर्भ रेंज: ~120–135 / 200 अंक',
    cutoffEn: 'General indicative range: ~120–135 / 200 marks',
    syllabusHi: [
      'भाषा ज्ञान (सामान्य हिंदी एवं अंग्रेजी) व गणित',
      'सामान्य ज्ञान, समसामयिक घटनाएँ व सामान्य विज्ञान',
      'राजस्थान व भारत का भूगोल, प्राकृतिक संसाधन एवं कृषि-आर्थिक विकास',
      'राजस्थान का इतिहास और संस्कृति',
    ],
    syllabusEn: [
      'Language Knowledge (Hindi & English) and Mathematics',
      'General Knowledge, Current Affairs & General Science',
      'Geography, Natural Resources & Agro-Economic Development',
      'History and Culture of Rajasthan',
    ],
  ),
  'suchna_sahayak': _ExamGuideInfo(
    patternHi: '150 प्रश्न • 100 अंक • 3 घंटे (+ टाइपिंग परीक्षा)',
    patternEn: '150 Questions • 100 Marks • 3 Hours (+ Typing Test)',
    negativeHi: 'RSSB की नवीनतम अधिसूचना अनुसार (2023 में शून्य कटौती)',
    negativeEn: 'As per latest RSSB notification (no negative in 2023)',
    cutoffHi: 'सामान्य संदर्भ रेंज: ~62–72 / 100 अंक',
    cutoffEn: 'General indicative range: ~62–72 / 100 marks',
    syllabusHi: [
      'कंप्यूटर आर्किटेक्चर, OS, MS Office, DBMS व नेटवर्किंग',
      'इंटरनेट टेक्नोलॉजी, साइबर सुरक्षा व वेब डेवलपमेंट (HTML/CSS/JS)',
      'प्रोग्रामिंग फंडामेंटल्स (C, C++, Java, OOPs, DSA)',
      'राजस्थान व भारत का सामान्य ज्ञान और रीजनिंग/अभियोग्यता',
    ],
    syllabusEn: [
      'Computer Architecture, OS, MS Office, DBMS & Networking',
      'Internet Tech, Cyber Security & Web Fundamentals',
      'Programming Fundamentals (C, C++, Java, OOPs, DSA)',
      'Rajasthan & India GK plus Aptitude & Reasoning',
    ],
  ),
  'ldc': _ExamGuideInfo(
    patternHi: '2 पेपर • प्रत्येक 150 प्रश्न (100 अंक) • 3-3 घंटे',
    patternEn: '2 Papers • 150 Questions (100 Marks) each • 3 Hours each',
    negativeHi: 'प्रत्येक गलत उत्तर पर 1/3 अंक की कटौती',
    negativeEn: '1/3 negative marking for each wrong answer',
    cutoffHi: 'सामान्य संदर्भ रेंज: ~135–155 / 200 अंक (टाइपिंग हेतु)',
    cutoffEn: 'General indicative range: ~135–155 / 200 (for Typing)',
    syllabusHi: [
      'पेपर-1: सामान्य ज्ञान (राजस्थान GK), दैनिक विज्ञान व गणित',
      'पेपर-2: सामान्य हिंदी (75 प्रश्न) एवं सामान्य अंग्रेजी (75 प्रश्न)',
      'चरण-2: हिंदी व अंग्रेजी कंप्यूटर टाइपिंग एवं दक्षता परीक्षा',
    ],
    syllabusEn: [
      'Paper-1: General Knowledge (Rajasthan GK), Everyday Science & Maths',
      'Paper-2: General Hindi (75 Qs) & General English (75 Qs)',
      'Phase-2: Hindi & English Computer Typing & Efficiency Test',
    ],
  ),
  'bstc_ptet': _ExamGuideInfo(
    patternHi: '200 प्रश्न • 600 अंक • 3 घंटे',
    patternEn: '200 Questions • 600 Marks • 3 Hours',
    negativeHi: 'कोई नकारात्मक अंकन नहीं',
    negativeEn: 'No negative marking',
    cutoffHi: 'सरकारी/अच्छे कॉलेज हेतु सामान्य रेंज: ~390–430 / 600',
    cutoffEn: 'General indicative range for top colleges: ~390–430 / 600',
    syllabusHi: [
      'मानसिक योग्यता (Mental Ability — 50 प्रश्न)',
      'राजस्थान सामान्य ज्ञान (BSTC) / सामान्य जागरूकता (PTET — 50 प्रश्न)',
      'शिक्षण अभिक्षमता (Teaching Aptitude — 50 प्रश्न)',
      'भाषा योग्यता: अंग्रेजी + हिंदी/संस्कृत (50 प्रश्न)',
    ],
    syllabusEn: [
      'Mental Ability & Reasoning (50 Questions)',
      'Rajasthan GK (BSTC) / General Awareness (PTET — 50 Questions)',
      'Teaching Aptitude (50 Questions)',
      'Language Proficiency: English + Hindi/Sanskrit (50 Questions)',
    ],
  ),
  'rpsc_grade': _ExamGuideInfo(
    patternHi: '2nd Grade: GK (200 अंक) + विषय (300 अंक) | 1st Grade: GK (150) + विषय (300)',
    patternEn: '2nd Grade: GK (200) + Subject (300) | 1st Grade: GK (150) + Subject (300)',
    negativeHi: 'प्रत्येक गलत उत्तर पर 1/3 अंक की कटौती (न्यूनतम 40% प्रत्येक पेपर)',
    negativeEn: '1/3 negative marking (min 40% required in each paper)',
    cutoffHi: 'विषय के अनुसार ~60%–72% (सामान्य वर्ग)',
    cutoffEn: 'Varies by subject: typically ~60%–72% (General)',
    syllabusHi: [
      'राजस्थान का भूगोल, इतिहास, संस्कृति, राजव्यवस्था व करंट अफेयर्स',
      'भारत व विश्व का सामान्य ज्ञान एवं शैक्षिक मनोविज्ञान',
      'संबंधित विषय का स्नातक/स्नातकोत्तर स्तर का पाठ्यक्रम व शिक्षण विधियाँ',
    ],
    syllabusEn: [
      'Rajasthan Geography, History, Culture, Polity & Current Affairs',
      'India & World GK plus Educational Psychology',
      'Subject-specific Graduation/PG Syllabus & Teaching Methods',
    ],
  ),
  'computer_exams': _ExamGuideInfo(
    patternHi: 'कंप्यूटर अनुदेशक: पेपर-1 (100 अंक) + पेपर-2 कंप्यूटर (100 अंक)',
    patternEn: 'Computer Instructor: Paper-1 (100) + Paper-2 Computer (100)',
    negativeHi: 'प्रत्येक गलत उत्तर पर 1/3 अंक की कटौती (न्यूनतम 40% अनिवार्य)',
    negativeEn: '1/3 negative marking (min 40% qualifying)',
    cutoffHi: 'सामान्य संदर्भ रेंज: ~100–115 / 200 अंक',
    cutoffEn: 'General indicative range: ~100–115 / 200 marks',
    syllabusHi: [
      'पेपर-1: राजस्थान कला-संस्कृति, इतिहास, भूगोल, सामान्य विज्ञान व रीजनिंग',
      'पेपर-2: DSA, कंप्यूटर ऑर्गेनाइजेशन, OS, DBMS, नेटवर्किंग, OOPs व सुरक्षा',
    ],
    syllabusEn: [
      'Paper-1: Rajasthan Art-Culture, History, Geography, Science & Reasoning',
      'Paper-2: DSA, Computer Organization, OS, DBMS, Networking, OOPs & Security',
    ],
  ),
};

const _ExamGuideInfo _defaultGuide = _ExamGuideInfo(
  patternHi: '100–150 वस्तुनिष्ठ प्रश्न • 2 से 3 घंटे (RPSC / RSSB पैटर्न)',
  patternEn: '100–150 Objective Questions • 2 to 3 Hours (RPSC / RSSB Pattern)',
  negativeHi: 'सामान्यतः 1/3 अंक नकारात्मक अंकन (अधिसूचना अनुसार)',
  negativeEn: 'Typically 1/3 negative marking (as per official notification)',
  cutoffHi: 'प्रतियोगिता स्तर अनुसार ~60%–75% सामान्य संदर्भ रेंज',
  cutoffEn: 'Indicative General range: ~60%–75% depending on exam difficulty',
  syllabusHi: [
    'राजस्थान का इतिहास, कला, संस्कृति, भूगोल और प्रशासनिक व्यवस्था',
    'सामान्य विज्ञान, गणित एवं तार्किक योग्यता',
    'सामान्य हिंदी, अंग्रेजी व कंप्यूटर का आधारभूत ज्ञान',
    'समसामयिक घटनाएँ (राजस्थान व भारत)',
  ],
  syllabusEn: [
    'Rajasthan History, Art, Culture, Geography & Administration',
    'General Science, Mathematics & Logical Reasoning',
    'General Hindi, English & Basic Computer Knowledge',
    'Current Affairs (Rajasthan & India)',
  ],
);

Future<void> showExamSyllabusSheet(
  BuildContext context, {
  required String examKey,
  required String examLabel,
}) {
  final language = LanguageService.of(context);
  final tk = context.tk;
  final guide = _examGuides[examKey] ?? _defaultGuide;
  final topics = language.isHindi ? guide.syllabusHi : guide.syllabusEn;

  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: tk.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (sheetContext) {
      return SafeArea(
        child: DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.68,
          minChildSize: 0.45,
          maxChildSize: 0.9,
          builder: (_, scrollController) {
            return ListView(
              controller: scrollController,
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: tk.border,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: tk.primarySoft,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(Icons.menu_book_rounded, color: tk.primary),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            examLabel,
                            style: TextStyle(
                              color: tk.primary,
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            language.text(
                              hi: 'परीक्षा पैटर्न, सिलेबस और संदर्भ कट-ऑफ',
                              en: 'Exam Pattern, Syllabus & Reference Cut-Off',
                            ),
                            style: TextStyle(
                              color: tk.textSecondary,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                _infoRow(
                  tk: tk,
                  icon: Icons.assignment_outlined,
                  label: language.text(hi: 'परीक्षा पैटर्न', en: 'Exam Pattern'),
                  value: language.text(hi: guide.patternHi, en: guide.patternEn),
                ),
                const SizedBox(height: 10),
                _infoRow(
                  tk: tk,
                  icon: Icons.remove_circle_outline_rounded,
                  label: language.text(hi: 'नकारात्मक अंकन', en: 'Negative Marking'),
                  value: language.text(hi: guide.negativeHi, en: guide.negativeEn),
                ),
                const SizedBox(height: 10),
                _infoRow(
                  tk: tk,
                  icon: Icons.emoji_events_outlined,
                  label: language.text(hi: 'पिछली/संदर्भ कट-ऑफ', en: 'Reference Cut-Off'),
                  value: language.text(hi: guide.cutoffHi, en: guide.cutoffEn),
                ),
                const SizedBox(height: 18),
                Text(
                  language.text(hi: 'प्रमुख सिलेबस विषय', en: 'Key Syllabus Topics'),
                  style: TextStyle(
                    color: tk.primary,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 10),
                ...topics.map(
                  (topic) => Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.check_circle_rounded,
                          size: 16,
                          color: tk.success,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            topic,
                            style: TextStyle(
                              color: tk.textPrimary,
                              fontSize: 13,
                              height: 1.4,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  language.text(
                    hi: '*कट-ऑफ व पैटर्न पिछली आधिकारिक परीक्षाओं पर आधारित संदर्भ जानकारी है। अंतिम विवरण के लिए RPSC/RSSB की नवीनतम अधिसूचना देखें।',
                    en: '*Cut-off and pattern are indicative references based on prior official exams. Refer to the latest RPSC/RSSB notification for final details.',
                  ),
                  style: TextStyle(
                    color: tk.textMuted,
                    fontSize: 11,
                    height: 1.4,
                  ),
                ),
              ],
            );
          },
        ),
      );
    },
  );
}

Widget _infoRow({
  required TestKoshColors tk,
  required IconData icon,
  required String label,
  required String value,
}) {
  return Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: tk.background,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: tk.border),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: tk.accent),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(
                  color: tk.textSecondary,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: TextStyle(
                  color: tk.textPrimary,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  height: 1.35,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}
