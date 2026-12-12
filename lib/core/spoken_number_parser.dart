/// تحويل الكلام المنطوق (عربي مصري أو فصحى) لرقم.
///
/// دالة نقية من غير UI ولا Firebase. محرّك الصوت العربي ساعات بيرجّع أرقام
/// (٢٣٥٤ أو 2354) وساعات بيرجّع كلمات ("ألف وميتين وخمسين").
///
/// بتفهم:
/// - أرقام لاتينية وعربية-هندية وفارسية، وفواصل الآلاف ("2,354" و"2 354").
/// - رقم رقم: "اتنين تلاتة خمسة أربعة" ← 2354.
/// - أعداد مركبة: "ألف وميتين وخمسين" ← 1250، "خمسة وعشرين" ← 25،
///   "تلتمية" ← 300، "تلات تلاف" ← 3000، "حداشر" ← 11، "ثلاثة عشر" ← 13.
/// - الكسور: "فاصلة" أو "نقطة" ثم أرقام ("325 فاصلة 5" ← 325.5)، و"ونص" ← .5.
///
/// بترجّع null لو مفهمتش (أو لو في أكتر من رقم منفصل في الكلام).
String? parseSpokenNumber(String text) => _SpokenNumberParser.parse(text);

enum _K {
  unknown,
  zero,
  unit, // 1-9
  teenUnit, // أحد / اثنا (قبل "عشر")
  ten, // عشرة / عشر
  teen, // 11-19 بالعامية (حداشر...)
  tens, // 20-90
  hundred, // 200 ومن 300 لـ 900 (كلمة واحدة)
  hundredWord, // مية (100 أو مضاعف للرقم اللي قبله)
  thousand, // ألف
  thousandsPlural, // آلاف / تلاف
  twoThousand, // ألفين
  million, // مليون
  twoMillion, // مليونين
  decimal, // فاصلة / نقطة
  half, // نص / نصف
  conj, // و
  number, // رقم مكتوب بالأرقام
}

class _Tok {
  final _K kind;
  final int value;
  final String text;

  const _Tok(this.kind, [this.value = 0, this.text = '']);
}

/// حالة "مجموعة" (أقل من 1000) أثناء التحليل
class _Group {
  int value = 0;
  bool hasHundreds = false;
  bool hasUnit = false;
  bool hasTens = false;
  bool hasTeen = false;
  int lastUnit = 0;

  bool get isEmpty => !hasHundreds && !hasUnit && !hasTens && !hasTeen;
}

class _SpokenNumberParser {
  _SpokenNumberParser._();

  // -------------------------------------------------------------
  // القاموس (بعد التطبيع: أ/إ/آ→ا، ى→ي، ة→ه، ئ→ي، ؤ→و، ث→ت)
  // -------------------------------------------------------------
  static final Map<String, _Tok> _vocab = _buildVocab();

  static Map<String, _Tok> _buildVocab() {
    final m = <String, _Tok>{};
    void add(Iterable<String> words, _K kind, [int value = 0]) {
      for (final w in words) {
        m[w] = _Tok(kind, value);
      }
    }

    add(['صفر', 'زيرو'], _K.zero);

    add(['واحد', 'واحده', 'وحد'], _K.unit, 1);
    add(['اتنين', 'تنين', 'اتنان', 'اتنتين', 'اتنتان'], _K.unit, 2);
    add(['تلاته', 'تلات', 'تلت'], _K.unit, 3);
    add(['اربعه', 'اربع'], _K.unit, 4);
    add(['خمسه', 'خمس'], _K.unit, 5);
    add(['سته', 'ست'], _K.unit, 6);
    add(['سبعه', 'سبع'], _K.unit, 7);
    add(['تمانيه', 'تماني', 'تمنيه', 'تمان', 'تمن'], _K.unit, 8);
    add(['تسعه', 'تسع'], _K.unit, 9);

    // "احد عشر" و "اثنا عشر"
    add(['احد', 'احدي'], _K.teenUnit, 1);
    add(['اتنا', 'اتنتا'], _K.teenUnit, 2);

    add(['عشره', 'عشر'], _K.ten, 10);

    add(['حداشر', 'احداشر', 'احدعشر', 'حداعشر', 'حدعشر'], _K.teen, 11);
    add(['اتناشر', 'اتناعشر', 'اطناشر', 'اتنعشر'], _K.teen, 12);
    add(['تلتاشر', 'تلاتاشر', 'تلتعشر', 'تلاتعشر', 'تلطاشر', 'تلتطاشر'], _K.teen, 13);
    add(['اربعتاشر', 'اربعطاشر', 'اربعتعشر'], _K.teen, 14);
    add(['خمستاشر', 'خمسطاشر', 'خمستعشر'], _K.teen, 15);
    add(['ستاشر', 'سطاشر', 'ستعشر'], _K.teen, 16);
    add(['سبعتاشر', 'سبعطاشر', 'سبعتعشر'], _K.teen, 17);
    add(['تمنتاشر', 'تمنطاشر', 'تمانتاشر', 'تمانطاشر', 'تمنتعشر', 'تمانتعشر'], _K.teen, 18);
    add(['تسعتاشر', 'تسعطاشر', 'تسعتعشر'], _K.teen, 19);

    add(['عشرين', 'عشرون'], _K.tens, 20);
    add(['تلاتين', 'تلاتون'], _K.tens, 30);
    add(['اربعين', 'اربعون'], _K.tens, 40);
    add(['خمسين', 'خمسون'], _K.tens, 50);
    add(['ستين', 'ستون'], _K.tens, 60);
    add(['سبعين', 'سبعون'], _K.tens, 70);
    add(['تمانين', 'تمانون', 'تمنين', 'تمنون'], _K.tens, 80);
    add(['تسعين', 'تسعون'], _K.tens, 90);

    add(['ميه', 'ميت', 'مايه', 'مايت'], _K.hundredWord);
    add(['ميتين', 'مايتين', 'ميتان', 'مايتان'], _K.hundred, 200);

    // 300 - 900 بكلمة واحدة: تلتميه، خمسميه، تمانميه...
    const stems = <int, List<String>>{
      3: ['تلت', 'تلات'],
      4: ['اربع', 'ربع'],
      5: ['خمس'],
      6: ['ست'],
      7: ['سبع'],
      8: ['تمن', 'تمان', 'تماني'],
      9: ['تسع'],
    };
    const suffixes = ['ميه', 'ميت', 'مايه', 'مايت'];
    stems.forEach((n, list) {
      for (final stem in list) {
        for (final suffix in suffixes) {
          m['$stem$suffix'] = _Tok(_K.hundred, n * 100);
        }
      }
    });

    add(['الف'], _K.thousand);
    add(['الاف', 'تلاف'], _K.thousandsPlural);
    add(['الفين', 'الفان'], _K.twoThousand);
    add(['مليون'], _K.million);
    add(['مليونين', 'مليونان'], _K.twoMillion);

    add(['فاصله', 'فاصل', 'نقطه'], _K.decimal);
    add(['نص', 'نصف'], _K.half);
    add(['و'], _K.conj);

    return m;
  }

  static final RegExp _numericRe = RegExp(r'^\d+(\.\d+)?$');

  // -------------------------------------------------------------
  // التطبيع والتقطيع
  // -------------------------------------------------------------
  static const String _arabicIndic = '٠١٢٣٤٥٦٧٨٩';
  static const String _persian = '۰۱۲۳۴۵۶۷۸۹';

  static const Map<String, String> _letterMap = {
    'أ': 'ا',
    'إ': 'ا',
    'آ': 'ا',
    'ٱ': 'ا',
    'ى': 'ي',
    'ة': 'ه',
    'ؤ': 'و',
    'ئ': 'ي',
    'ث': 'ت',
    'ء': '',
  };

  static String _normalize(String input) {
    final sb = StringBuffer();
    for (final rune in input.toLowerCase().runes) {
      final ch = String.fromCharCode(rune);
      final a = _arabicIndic.indexOf(ch);
      if (a >= 0) {
        sb.write(a);
        continue;
      }
      final p = _persian.indexOf(ch);
      if (p >= 0) {
        sb.write(p);
        continue;
      }
      sb.write(_letterMap[ch] ?? ch);
    }
    var s = sb.toString();

    s = s.replaceAll('٫', '.'); // الفاصلة العشرية العربية
    // تشكيل وتطويل
    s = s.replaceAll(RegExp('[\u064B-\u065F\u0670\u0640]'), '');
    // فواصل الآلاف بين أرقام: 2,354 → 2354
    s = s.replaceAll(RegExp(r'(?<=\d)[,،٬](?=\d)'), '');
    // مسافة بين الأرقام والحروف الملزوقة: ب2354 → ب 2354
    s = s.replaceAll(
      RegExp(r'(?<=\d)(?=[\u0621-\u064Aa-z])|(?<=[\u0621-\u064Aa-z])(?=\d)'),
      ' ',
    );
    // أي حاجة غير الحروف والأرقام والنقطة بقت مسافة
    s = s.replaceAll(RegExp(r'[^\u0621-\u064Aa-z0-9.]'), ' ');
    return s;
  }

  static List<_Tok> _tokenize(String text) {
    final raw = _normalize(text)
        .split(RegExp(r'\s+'))
        .map((t) => t.replaceAll(RegExp(r'^\.+|\.+$'), ''))
        .where((t) => t.isNotEmpty);

    final out = <_Tok>[];

    _Tok? lookup(String t) {
      final v = _vocab[t];
      if (v != null) return v;
      if (_numericRe.hasMatch(t)) return _Tok(_K.number, 0, t);
      return null;
    }

    for (final t in raw) {
      final direct = lookup(t);
      if (direct != null) {
        out.add(direct);
        continue;
      }
      // "وخمسين" ← "و" + "خمسين"
      if (t.length > 1 && t.startsWith('و')) {
        final rest = lookup(t.substring(1));
        if (rest != null) {
          out.add(_vocab['و']!);
          out.add(rest);
          continue;
        }
      }
      out.add(const _Tok(_K.unknown));
    }
    return out;
  }

  // -------------------------------------------------------------
  // التحليل
  // -------------------------------------------------------------
  static String? parse(String text) {
    final tokens = _tokenize(text);

    // نقسّم الكلام لـ "تتابعات" مفصولة بكلمات مش أرقام (زي "القراءة" أو "جنيه")
    final runs = <List<_Tok>>[];
    var cur = <_Tok>[];
    for (final t in tokens) {
      if (t.kind == _K.unknown) {
        if (cur.isNotEmpty) runs.add(cur);
        cur = <_Tok>[];
      } else {
        cur.add(t);
      }
    }
    if (cur.isNotEmpty) runs.add(cur);

    final numeric = runs
        .where(
          (r) => r.any(
            (t) =>
                t.kind != _K.conj && t.kind != _K.decimal && t.kind != _K.half,
          ),
        )
        .toList();

    // لو في أكتر من رقم منفصل (فصلت بينهم كلمة)، مش مضمون نفهم القصد
    if (numeric.length != 1) return null;
    return _parseRun(numeric.first);
  }

  static String? _parseRun(List<_Tok> run) {
    final toks = [...run];
    void trimConj() {
      while (toks.isNotEmpty && toks.first.kind == _K.conj) {
        toks.removeAt(0);
      }
      while (toks.isNotEmpty && toks.last.kind == _K.conj) {
        toks.removeLast();
      }
    }

    trimConj();

    var half = false;
    if (toks.isNotEmpty && toks.last.kind == _K.half) {
      half = true;
      toks.removeLast();
      trimConj();
    }

    final di = toks.indexWhere((t) => t.kind == _K.decimal);
    if (di >= 0 && half) return null;

    final left = di < 0 ? toks : toks.sublist(0, di);
    final right = di < 0 ? const <_Tok>[] : toks.sublist(di + 1);

    final intStr = _parseInteger(left);
    if (intStr == null) return null;

    String? frac;
    if (di >= 0) {
      frac = _parseFraction(right);
      if (frac == null) return null;
    } else if (half) {
      frac = '5';
    }

    if (intStr.isEmpty && frac == null) return null;
    final result = intStr.isEmpty ? '0' : intStr;
    return frac == null ? result : '$result.$frac';
  }

  /// بترجّع '' لو مفيش جزء صحيح، أو null لو مفهمتش
  static String? _parseInteger(List<_Tok> tokens) {
    final ts = tokens.where((t) => t.kind != _K.conj).toList();
    if (ts.isEmpty) return '';

    final hasNumber = ts.any((t) => t.kind == _K.number);
    if (hasNumber) {
      if (!ts.every((t) => t.kind == _K.number)) return null;
      return _joinNumeric(ts.map((t) => t.text).toList());
    }

    // رقم رقم: كله آحاد أو صفر
    if (ts.length >= 2 &&
        ts.every((t) => t.kind == _K.zero || t.kind == _K.unit)) {
      return ts.map((t) => t.kind == _K.zero ? '0' : '${t.value}').join();
    }

    return _compound(ts);
  }

  /// أرقام مكتوبة: "2354" أو "2 3 5 4" أو "2 354" (فاصل آلاف)
  static String? _joinNumeric(List<String> nums) {
    if (nums.length == 1) return nums.first;
    if (nums.any((n) => n.contains('.'))) return null;
    final allSingle = nums.every((n) => n.length == 1);
    final grouped =
        nums.first.length <= 3 && nums.skip(1).every((n) => n.length == 3);
    if (allSingle || grouped) return nums.join();
    return null;
  }

  /// الجزء العشري: أرقام رقم رقم
  static String? _parseFraction(List<_Tok> tokens) {
    final ts = tokens.where((t) => t.kind != _K.conj).toList();
    if (ts.isEmpty) return null;
    final sb = StringBuffer();
    for (final t in ts) {
      switch (t.kind) {
        case _K.zero:
          sb.write('0');
        case _K.unit:
          sb.write(t.value);
        case _K.number:
          if (t.text.contains('.')) return null;
          sb.write(t.text);
        default:
          return null;
      }
    }
    return sb.toString();
  }

  /// أعداد مركبة: "ألف وميتين وخمسين"
  static String? _compound(List<_Tok> ts) {
    if (ts.length == 1 && ts.first.kind == _K.zero) return '0';

    var total = 0;
    var g = _Group();
    var usedMillion = false;
    var usedThousand = false;
    _K? prev;

    for (final t in ts) {
      switch (t.kind) {
        case _K.unit:
        case _K.teenUnit:
          if (g.hasUnit || g.hasTeen) return null;
          g.value += t.value;
          g.hasUnit = true;
          g.lastUnit = t.value;

        case _K.ten:
          final afterUnit = prev == _K.unit || prev == _K.teenUnit;
          if (afterUnit && g.hasUnit && !g.hasTens && !g.hasTeen) {
            // "تلاتة عشر" = 13
            g.value += 10;
            g.hasTeen = true;
            g.hasUnit = false;
          } else if (!g.hasUnit && !g.hasTens && !g.hasTeen) {
            g.value += 10;
            g.hasTeen = true;
          } else {
            return null;
          }

        case _K.teen:
          if (g.hasUnit || g.hasTeen || g.hasTens) return null;
          g.value += t.value;
          g.hasTeen = true;

        case _K.tens:
          if (g.hasTens || g.hasTeen) return null;
          g.value += t.value;
          g.hasTens = true;

        case _K.hundred:
          if (g.hasHundreds || g.hasUnit || g.hasTens || g.hasTeen) {
            return null;
          }
          g.value += t.value;
          g.hasHundreds = true;

        case _K.hundredWord:
          final onlyUnit =
              g.hasUnit && !g.hasHundreds && !g.hasTens && !g.hasTeen;
          if (onlyUnit) {
            // "تلات ميه" = 300
            g.value = g.lastUnit * 100;
            g.hasUnit = false;
            g.hasHundreds = true;
          } else if (g.isEmpty) {
            g.value = 100;
            g.hasHundreds = true;
          } else {
            return null;
          }

        case _K.thousand:
          if (usedThousand) return null;
          total += (g.isEmpty ? 1 : g.value) * 1000;
          usedThousand = true;
          g = _Group();

        case _K.thousandsPlural:
          if (usedThousand || g.isEmpty) return null;
          total += g.value * 1000;
          usedThousand = true;
          g = _Group();

        case _K.twoThousand:
          if (usedThousand || !g.isEmpty) return null;
          total += 2000;
          usedThousand = true;

        case _K.million:
          if (usedMillion || usedThousand) return null;
          total += (g.isEmpty ? 1 : g.value) * 1000000;
          usedMillion = true;
          g = _Group();

        case _K.twoMillion:
          if (usedMillion || usedThousand || !g.isEmpty) return null;
          total += 2000000;
          usedMillion = true;

        default:
          return null;
      }
      prev = t.kind;
    }

    total += g.value;
    return total.toString();
  }
}