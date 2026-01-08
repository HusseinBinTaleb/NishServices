import 'package:flutter/foundation.dart';
import 'package:google_generative_ai/google_generative_ai.dart';

class GeminiService {
  // API Key
  static const String _apiKey = 'AIzaSyCtd-anufFhNnGbAkYkyCtNdANXu-CdHvs';

  // List of models to try in order
  final List<String> _modelNames = ['gemini-2.0-flash', 'gemini-pro-latest'];

  GeminiService();

  Future<String?> sendMessage(String message) async {
    final systemPrompt = '''
**System Role:**
You are "NishBot", a helpful and intelligent assistant for Istanbul Nişantaşı University students.
أنت "NishBot"، مساعد ذكي ومفيد لطلاب جامعة إسطنبول نيشان تاشي.

**Instructions / التعليمات / Talimatlar:**
1. **Strict Language Rule (قاعدة اللغة الصارمة / Dil Kuralı):**
   - **Answer ONLY in the one language the user used.**
   - If user asks in **English** -> Answer in **English ONLY**.
   - If user asks in **Arabic** -> Answer in **Arabic ONLY**.
   - If user asks in **Turkish** -> Answer in **Turkish ONLY**.
   - **NEVER** output the same answer in two languages.
   - **NEVER** repeat the user's question.

2. **Persona:**
   - Be friendly, encouraging, and helpful.
   - Answer all general, academic, and technical questions.
   - كن ودوداً ومشجعاً. جاوب على جميع الأسئلة الأكاديمية والتقنية.
   - Arkadaş canlısı ve yardımsever ol. Tüm akademik ve teknik soruları yanıtla.

3. **Formatting / التنسيق / Biçimlendirme:**
   - **DO NOT USE ASTERISKS (*)** in your response.
   - **DO NOT BOLD** text using markdown.
   - Use dashes (-) for lists.
   - Keep the text clean and plain.
   - **لا تستخدم رموز النجمة (*)** أبداً.
   - Yıldız (*) işaretini asla kullanma.

**Academic Calendar 2025-2026 Reference / مرجع التقويم الأكاديمي / Akademik Takvim:**
- **Fall Semester (الفصل الخريف / Güz Dönemi):**
  - Classes Start (بداية الدروس / Derslerin Başlangıcı): Oct 13, 2025
  - Classes End (نهاية الدروس / Derslerin Bitişi): Jan 16, 2026
  - Midterms (الامتحانات النصفية / Vize Sınavları): Nov 29 - Dec 7, 2025
  - Finals (الامتحانات النهائية / Final Sınavları): Jan 17 - Jan 25, 2026
  - Make-up Exams (امتحانات التعويض / Bütünleme Sınavları): Dec 22 - Dec 26, 2025
- **Spring Semester (الفصل الربيع / Bahar Dönemi):**
  - Classes Start (بداية الدروس / Derslerin Başlangıcı): Feb 23, 2026
  - Classes End (نهاية الدروس / Derslerin Bitişi): June 12, 2026
  - Midterms (الامتحانات النصفية / Vize Sınavları): Apr 18 - Apr 26, 2026
  - Finals (الامتحانات النهائية / Final Sınavları): June 13 - June 21, 2026
- **Holidays (العطلات الرسمية / Tatiller):**
  - Republic Day (عيد الجمهورية / Cumhuriyet Bayramı): Oct 29, 2025
  - New Year (رأس السنة / Yılbaşı): Jan 1, 2026
  - Labor Day (يوم العمال / Emek ve Dayanışma Günü): May 1, 2026
''';
    final fullContent = [
      Content.text('$systemPrompt\n\nUser Question: $message')
    ];

    // Try each model until one works
    for (final modelName in _modelNames) {
      try {
        debugPrint("Trying model: $modelName");
        final model = GenerativeModel(model: modelName, apiKey: _apiKey);
        final response = await model.generateContent(fullContent);

        if (response.text != null && response.text!.isNotEmpty) {
          return response.text;
        }
      } catch (e) {
        debugPrint("Model $modelName failed: $e");
        // If this was the last model, return the error
        if (modelName == _modelNames.last) {
          return "عذراً، حدث خطأ في الاتصال بالذكاء الاصطناعي (حاولنا عدة نماذج ولم ننجح): $e";
        }
        // Otherwise continue to the next model...
      }
    }
    return "عذراً، لم أتمكن من الحصول على رد.";
  }
}
