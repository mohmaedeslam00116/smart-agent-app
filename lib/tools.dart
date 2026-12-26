import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import 'models.dart';
import 'storage.dart';

typedef NotesChangedCallback = void Function();

class AgentToolRegistry {
  final http.Client _client;
  final AgentStorage _storage;
  final NotesChangedCallback _onNotesChanged;

  static const Map<String, IconData> toolIcons = {
    'wikipedia_search': Icons.public,
    'get_weather': Icons.cloud,
    'convert_currency': Icons.currency_exchange,
    'calculate': Icons.calculate,
    'get_current_datetime': Icons.schedule,
    'analyze_text': Icons.analytics,
    'manage_notes': Icons.note_alt,
  };

  static const Map<String, String> toolArabicNames = {
    'wikipedia_search': 'البحث في ويكيبيديا',
    'get_weather': 'الطقس المباشر',
    'convert_currency': 'تحويل العملات',
    'calculate': 'الحاسبة الرياضية',
    'get_current_datetime': 'التاريخ والوقت',
    'analyze_text': 'تحليل النصوص',
    'manage_notes': 'إدارة الملاحظات',
  };

  AgentToolRegistry({
    required http.Client client,
    required AgentStorage storage,
    required NotesChangedCallback onNotesChanged,
  })  : _client = client,
        _storage = storage,
        _onNotesChanged = onNotesChanged;

  static IconData iconFor(String toolName) =>
      toolIcons[toolName] ?? Icons.build;

  static String arabicTitleFor(String toolName) =>
      toolArabicNames[toolName] ?? toolName;

  static String summarizeArgs(String toolName, Map<String, dynamic> args) {
    if (args.isEmpty) return 'بدون معاملات';
    final entries = args.entries.take(2).map((e) {
      final val = e.value.toString();
      final clipped = val.length > 40 ? '${val.substring(0, 40)}...' : val;
      return '$clipped';
    });
    return entries.join(' • ');
  }

  List<Map<String, dynamic>> get openAiToolSchemas => [
        {
          'type': 'function',
          'function': {
            'name': 'wikipedia_search',
            'description':
                'البحث المباشر في ويكيبيديا العربية أو الإنجليزية للحصول على معلومات وحقائق وملخصات موثوقة.',
            'parameters': {
              'type': 'object',
              'properties': {
                'query': {
                  'type': 'string',
                  'description': 'عنوان الموضوع أو عبارة البحث.',
                },
                'lang': {
                  'type': 'string',
                  'enum': ['ar', 'en'],
                  'description': 'لغة ويكيبيديا: ar للعربية أو en للإنجليزية.',
                },
              },
              'required': ['query'],
            },
          },
        },
        {
          'type': 'function',
          'function': {
            'name': 'get_weather',
            'description':
                'جلب حالة الطقس الحالية وتوقعات الأيام الثلاثة القادمة لأي مدينة في العالم مباشرة عبر الإنترنت.',
            'parameters': {
              'type': 'object',
              'properties': {
                'city': {
                  'type': 'string',
                  'description': 'اسم المدينة بالعربية أو الإنجليزية مثل الرياض أو Cairo.',
                },
              },
              'required': ['city'],
            },
          },
        },
        {
          'type': 'function',
          'function': {
            'name': 'convert_currency',
            'description':
                'تحويل مبلغ بين العملات بأسعار الصرف الحية من الإنترنت (مثل USD, SAR, EGP, AED, EUR, KWD, JOD).',
            'parameters': {
              'type': 'object',
              'properties': {
                'amount': {
                  'type': 'number',
                  'description': 'المبلغ المراد تحويله.',
                },
                'from': {
                  'type': 'string',
                  'description': 'رمز العملة المصدر مثل USD أو SAR.',
                },
                'to': {
                  'type': 'string',
                  'description': 'رمز العملة الهدف مثل EGP أو SAR.',
                },
              },
              'required': ['amount', 'from', 'to'],
            },
          },
        },
        {
          'type': 'function',
          'function': {
            'name': 'calculate',
            'description':
                'تقييم العمليات الحسابية والرياضية بدقة (الجمع، الطرح، الضرب، القسمة، القوى، الجذور sqrt، الدوال المثلثية، اللوغاريتم log).',
            'parameters': {
              'type': 'object',
              'properties': {
                'expression': {
                  'type': 'string',
                  'description':
                      'تعبير رياضي مثل (1500 * 0.15) + sqrt(144) أو 2^10.',
                },
              },
              'required': ['expression'],
            },
          },
        },
        {
          'type': 'function',
          'function': {
            'name': 'get_current_datetime',
            'description':
                'معرفة التاريخ واليوم والساعة الحالية على جهاز المستخدم.',
            'parameters': {
              'type': 'object',
              'properties': {
                'utc_offset_hours': {
                  'type': 'number',
                  'description':
                      'اختياري: فرق التوقيت عن UTC بالساعات (مثل 3 لتوقيت الرياض). اتركه فارغاً لتوقيت الجهاز المحلي.',
                },
              },
            },
          },
        },
        {
          'type': 'function',
          'function': {
            'name': 'analyze_text',
            'description':
                'تحليل نص عربي أو إنجليزي لحساب عدد الكلمات والأحرف والجمل والفقرات ووقت القراءة والكلمات الأكثر تكراراً.',
            'parameters': {
              'type': 'object',
              'properties': {
                'text': {
                  'type': 'string',
                  'description': 'النص المراد تحليله.',
                },
              },
              'required': ['text'],
            },
          },
        },
        {
          'type': 'function',
          'function': {
            'name': 'manage_notes',
            'description':
                'عرض أو إنشاء أو تحديث أو حذف ملاحظات المستخدم المحفوظة محلياً في التطبيق.',
            'parameters': {
              'type': 'object',
              'properties': {
                'action': {
                  'type': 'string',
                  'enum': ['list', 'create', 'update', 'delete'],
                  'description': 'العملية المطلوبة.',
                },
                'id': {
                  'type': 'string',
                  'description': 'معرف الملاحظة (للتحديث أو الحذف).',
                },
                'title': {
                  'type': 'string',
                  'description': 'عنوان الملاحظة (للإنشاء أو التحديث أو البحث بالاسم).',
                },
                'content': {
                  'type': 'string',
                  'description': 'محتوى الملاحظة (للإنشاء أو التحديث).',
                },
              },
              'required': ['action'],
            },
          },
        },
      ];

  Future<Map<String, dynamic>> execute(
    String name,
    Map<String, dynamic> args,
  ) async {
    try {
      switch (name) {
        case 'wikipedia_search':
          return await _wikipediaSearch(args);
        case 'get_weather':
          return await _getWeather(args);
        case 'convert_currency':
          return await _convertCurrency(args);
        case 'calculate':
          return _calculate(args);
        case 'get_current_datetime':
          return _getCurrentDateTime(args);
        case 'analyze_text':
          return _analyzeText(args);
        case 'manage_notes':
          return await _manageNotes(args);
        default:
          return {'error': 'أداة غير معروفة: $name'};
      }
    } catch (e) {
      return {'error': 'حدث خطأ أثناء تنفيذ الأداة: $e'};
    }
  }

  Future<Map<String, dynamic>> _wikipediaSearch(
    Map<String, dynamic> args,
  ) async {
    final query = (args['query']?.toString() ?? '').trim();
    if (query.isEmpty) {
      return {'error': 'يرجى توفير عبارة البحث.'};
    }
    final langRaw = (args['lang']?.toString() ?? 'ar').toLowerCase();
    final lang = langRaw == 'en' ? 'en' : 'ar';

    final headers = {
      'User-Agent': 'SmartAgentAndroidApp/1.0 (Educational Assistant)',
      'Accept': 'application/json',
    };

    final searchUri = Uri.https('$lang.wikipedia.org', '/w/api.php', {
      'action': 'query',
      'list': 'search',
      'srsearch': query,
      'utf8': '1',
      'format': 'json',
      'srlimit': '3',
    });

    final searchRes = await _client
        .get(searchUri, headers: headers)
        .timeout(const Duration(seconds: 12));

    if (searchRes.statusCode != 200) {
      return {'error': 'تعذر الاتصال بويكيبيديا (رمز ${searchRes.statusCode}).'};
    }

    final searchJson =
        jsonDecode(utf8.decode(searchRes.bodyBytes)) as Map<String, dynamic>;
    final list =
        (searchJson['query'] as Map<String, dynamic>?)?['search'] as List?;

    if (list == null || list.isEmpty) {
      return {'found': false, 'message': 'لم يتم العثور على نتائج لـ "$query".'};
    }

    final bestTitle = (list.first as Map<String, dynamic>)['title'] as String;
    final summaryUri = Uri.https(
      '$lang.wikipedia.org',
      '/api/rest_v1/page/summary/${Uri.encodeComponent(bestTitle)}',
    );

    final summaryRes = await _client
        .get(summaryUri, headers: headers)
        .timeout(const Duration(seconds: 12));

    if (summaryRes.statusCode == 200) {
      final summaryJson =
          jsonDecode(utf8.decode(summaryRes.bodyBytes)) as Map<String, dynamic>;
      return {
        'found': true,
        'title': summaryJson['title'] ?? bestTitle,
        'summary': summaryJson['extract'] ?? '',
        'url': (summaryJson['content_urls'] as Map<String, dynamic>?)?['desktop']
                ?['page'] ??
            'https://$lang.wikipedia.org/wiki/${Uri.encodeComponent(bestTitle)}',
      };
    }

    final snippet = (list.first as Map<String, dynamic>)['snippet']
            ?.toString()
            .replaceAll(RegExp(r'<[^>]*>'), '') ??
        '';
    return {
      'found': true,
      'title': bestTitle,
      'summary': snippet,
      'url': 'https://$lang.wikipedia.org/wiki/${Uri.encodeComponent(bestTitle)}',
    };
  }

  Future<Map<String, dynamic>> _getWeather(Map<String, dynamic> args) async {
    final city = (args['city']?.toString() ?? '').trim();
    if (city.isEmpty) {
      return {'error': 'يرجى تحديد اسم المدينة.'};
    }

    final geoUri = Uri.https('geocoding-api.open-meteo.com', '/v1/search', {
      'name': city,
      'count': '1',
      'language': 'ar',
      'format': 'json',
    });

    final geoRes =
        await _client.get(geoUri).timeout(const Duration(seconds: 12));
    if (geoRes.statusCode != 200) {
      return {'error': 'تعذر الوصول لخدمة تحديد موقع المدينة.'};
    }

    final geoJson =
        jsonDecode(utf8.decode(geoRes.bodyBytes)) as Map<String, dynamic>;
    final results = geoJson['results'] as List?;
    if (results == null || results.isEmpty) {
      return {'error': 'لم يتم العثور على مدينة باسم "$city".'};
    }

    final loc = results.first as Map<String, dynamic>;
    final lat = loc['latitude'];
    final lon = loc['longitude'];
    final cityName = loc['name']?.toString() ?? city;
    final country = loc['country']?.toString() ?? '';

    final weatherUri = Uri.https('api.open-meteo.com', '/v1/forecast', {
      'latitude': '$lat',
      'longitude': '$lon',
      'current':
          'temperature_2m,relative_humidity_2m,apparent_temperature,wind_speed_10m,weather_code',
      'daily':
          'temperature_2m_max,temperature_2m_min,precipitation_probability_max',
      'forecast_days': '3',
      'timezone': 'auto',
    });

    final wRes =
        await _client.get(weatherUri).timeout(const Duration(seconds: 12));
    if (wRes.statusCode != 200) {
      return {'error': 'تعذر جلب بيانات الطقس حالياً.'};
    }

    final wJson =
        jsonDecode(utf8.decode(wRes.bodyBytes)) as Map<String, dynamic>;
    final current = (wJson['current'] as Map<String, dynamic>?) ?? {};
    final daily = (wJson['daily'] as Map<String, dynamic>?) ?? {};

    final dates = (daily['time'] as List?) ?? const [];
    final maxTemps = (daily['temperature_2m_max'] as List?) ?? const [];
    final minTemps = (daily['temperature_2m_min'] as List?) ?? const [];
    final rainProbs =
        (daily['precipitation_probability_max'] as List?) ?? const [];

    final forecast = <Map<String, dynamic>>[];
    for (var i = 0; i < dates.length; i++) {
      forecast.add({
        'date': dates[i],
        'max_c': i < maxTemps.length ? maxTemps[i] : null,
        'min_c': i < minTemps.length ? minTemps[i] : null,
        'rain_chance_percent': i < rainProbs.length ? rainProbs[i] : null,
      });
    }

    final code = (current['weather_code'] as num?)?.toInt() ?? -1;
    return {
      'location': country.isNotEmpty ? '$cityName، $country' : cityName,
      'condition': _wmoArabic(code),
      'temperature_c': current['temperature_2m'],
      'feels_like_c': current['apparent_temperature'],
      'humidity_percent': current['relative_humidity_2m'],
      'wind_kmh': current['wind_speed_10m'],
      'forecast_3_days': forecast,
    };
  }

  String _wmoArabic(int code) {
    switch (code) {
      case 0:
        return 'صحو';
      case 1:
        return 'صحو غالباً';
      case 2:
        return 'غائم جزئياً';
      case 3:
        return 'غائم';
      case 45:
      case 48:
        return 'ضبابي';
      case 51:
      case 53:
      case 55:
        return 'رذاذ خفيف';
      case 61:
      case 63:
      case 65:
        return 'ممطر';
      case 71:
      case 73:
      case 75:
        return 'مثلج';
      case 80:
      case 81:
      case 82:
        return 'زخات مطر';
      case 95:
      case 96:
      case 99:
        return 'عاصفة رعدية';
      default:
        return 'متغير';
    }
  }

  Future<Map<String, dynamic>> _convertCurrency(
    Map<String, dynamic> args,
  ) async {
    final amount = (args['amount'] as num?)?.toDouble() ??
        double.tryParse(args['amount']?.toString() ?? '');
    if (amount == null) {
      return {'error': 'المبلغ غير صالح للتحويل.'};
    }

    final from = _normalizeCurrencyCode(args['from']?.toString() ?? '');
    final to = _normalizeCurrencyCode(args['to']?.toString() ?? '');
    if (from.isEmpty || to.isEmpty) {
      return {'error': 'يرجى تحديد رمز العملة المصدر والهدف مثل USD و SAR.'};
    }

    if (from == to) {
      return {
        'from': from,
        'to': to,
        'amount': amount,
        'rate': 1.0,
        'converted': amount,
      };
    }

    final uri = Uri.https('open.er-api.com', '/v6/latest/$from');
    final res = await _client.get(uri).timeout(const Duration(seconds: 12));
    if (res.statusCode != 200) {
      return {'error': 'تعذر جلب أسعار الصرف حالياً.'};
    }

    final data = jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
    if (data['result'] != 'success') {
      return {'error': 'رمز العملة "$from" غير مدعوم أو غير صحيح.'};
    }

    final rates = (data['rates'] as Map<String, dynamic>?) ?? {};
    final rate = (rates[to] as num?)?.toDouble();
    if (rate == null) {
      return {'error': 'رمز العملة الهدف "$to" غير مدعوم أو غير صحيح.'};
    }

    final converted = amount * rate;
    return {
      'from': from,
      'to': to,
      'amount': amount,
      'rate': double.parse(rate.toStringAsFixed(4)),
      'converted': double.parse(converted.toStringAsFixed(2)),
      'updated_utc': data['time_last_update_utc'],
    };
  }

  String _normalizeCurrencyCode(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return '';
    final upper = trimmed.toUpperCase();
    if (RegExp(r'^[A-Z]{3}$').hasMatch(upper)) return upper;
    const map = {
      'دولار': 'USD',
      'ريال': 'SAR',
      'ريال سعودي': 'SAR',
      'جنيه': 'EGP',
      'جنيه مصري': 'EGP',
      'درهم': 'AED',
      'درهم إماراتي': 'AED',
      'يورو': 'EUR',
      'دينار كويتي': 'KWD',
      'دينار أردني': 'JOD',
      'ريال قطري': 'QAR',
    };
    return map[trimmed] ?? upper;
  }

  Map<String, dynamic> _calculate(Map<String, dynamic> args) {
    final raw = (args['expression']?.toString() ?? '').trim();
    if (raw.isEmpty) {
      return {'error': 'التعبير الحسابي فارغ.'};
    }
    try {
      final result = _MathParser(raw).parse();
      final formatted =
          result == result.roundToDouble() && result.abs() < 1e15
              ? result.toInt().toString()
              : double.parse(result.toStringAsFixed(6)).toString();
      return {
        'expression': raw,
        'result': formatted,
        'numeric': result,
      };
    } catch (e) {
      return {'error': 'تعذر حساب التعبير "$raw": $e'};
    }
  }

  Map<String, dynamic> _getCurrentDateTime(Map<String, dynamic> args) {
    final offsetHours = (args['utc_offset_hours'] as num?)?.toDouble() ??
        double.tryParse(args['utc_offset_hours']?.toString() ?? '');

    DateTime target;
    String tzLabel;
    if (offsetHours != null) {
      target = DateTime.now().toUtc().add(
            Duration(minutes: (offsetHours * 60).round()),
          );
      tzLabel = 'UTC${offsetHours >= 0 ? '+' : ''}${offsetHours.toStringAsFixed(offsetHours == offsetHours.roundToDouble() ? 0 : 1)}';
    } else {
      target = DateTime.now();
      tzLabel = target.timeZoneName;
    }

    const days = [
      'الاثنين',
      'الثلاثاء',
      'الأربعاء',
      'الخميس',
      'الجمعة',
      'السبت',
      'الأحد',
    ];
    const months = [
      'يناير',
      'فبراير',
      'مارس',
      'أبريل',
      'مايو',
      'يونيو',
      'يوليو',
      'أغسطس',
      'سبتمبر',
      'أكتوبر',
      'نوفمبر',
      'ديسمبر',
    ];

    final dayName = days[target.weekday - 1];
    final monthName = months[target.month - 1];
    final hour12 = target.hour % 12 == 0 ? 12 : target.hour % 12;
    final period = target.hour >= 12 ? 'م' : 'ص';
    final minute = target.minute.toString().padLeft(2, '0');

    return {
      'day_name': dayName,
      'date_arabic': '$dayName، ${target.day} $monthName ${target.year}',
      'date_iso':
          '${target.year}-${target.month.toString().padLeft(2, '0')}-${target.day.toString().padLeft(2, '0')}',
      'time_12h': '$hour12:$minute $period',
      'time_24h':
          '${target.hour.toString().padLeft(2, '0')}:${target.minute.toString().padLeft(2, '0')}',
      'timezone': tzLabel,
    };
  }

  Map<String, dynamic> _analyzeText(Map<String, dynamic> args) {
    final text = args['text']?.toString() ?? '';
    if (text.trim().isEmpty) {
      return {'error': 'النص فارغ.'};
    }
    final words = text
        .trim()
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .toList();
    final sentences = text
        .split(RegExp(r'[.!?؟\n]+'))
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
    final paragraphs = text
        .split(RegExp(r'\n\s*\n'))
        .map((p) => p.trim())
        .where((p) => p.isNotEmpty)
        .toList();

    final freq = <String, int>{};
    for (final w in words) {
      final clean = w.replaceAll(RegExp(r'[^\w\u0600-\u06FF]'), '');
      if (clean.length >= 3) {
        freq[clean] = (freq[clean] ?? 0) + 1;
      }
    }
    final sortedWords = freq.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    return {
      'characters': text.length,
      'characters_no_spaces': text.replaceAll(RegExp(r'\s+'), '').length,
      'words': words.length,
      'sentences': sentences.length,
      'paragraphs': paragraphs.length,
      'estimated_reading_seconds': math.max(1, (words.length / 3.3).ceil()),
      'top_words': sortedWords.take(6).map((e) => '${e.key} (${e.value})').toList(),
    };
  }

  Future<Map<String, dynamic>> _manageNotes(Map<String, dynamic> args) async {
    final action = (args['action']?.toString() ?? 'list').trim().toLowerCase();
    final notes = await _storage.loadNotes();

    switch (action) {
      case 'list':
        return {
          'count': notes.length,
          'notes': notes
              .take(20)
              .map(
                (n) => {
                  'id': n.id,
                  'title': n.title,
                  'preview': n.content.length > 140
                      ? '${n.content.substring(0, 140)}...'
                      : n.content,
                  'source': n.source,
                },
              )
              .toList(),
        };

      case 'create':
        final title = (args['title']?.toString() ?? '').trim();
        final content = (args['content']?.toString() ?? '').trim();
        if (title.isEmpty || content.isEmpty) {
          return {'error': 'يجب توفير العنوان (title) والمحتوى (content) لإنشاء ملاحظة.'};
        }
        final newNote = AgentNote(
          id: AgentStorage.generateId(),
          title: title,
          content: content,
          updatedAt: DateTime.now(),
          source: 'agent',
        );
        notes.insert(0, newNote);
        await _storage.saveNotes(notes);
        _onNotesChanged();
        return {
          'status': 'created',
          'id': newNote.id,
          'title': newNote.title,
        };

      case 'update':
        final id = (args['id']?.toString() ?? '').trim();
        final titleQuery = (args['title']?.toString() ?? '').trim();
        final newContent = (args['content']?.toString() ?? '').trim();

        final idx = notes.indexWhere(
          (n) =>
              (id.isNotEmpty && n.id == id) ||
              (titleQuery.isNotEmpty &&
                  n.title.toLowerCase() == titleQuery.toLowerCase()),
        );
        if (idx == -1) {
          return {'error': 'لم يتم العثور على ملاحظة مطابقة للتحديث.'};
        }
        final existing = notes[idx];
        final updated = existing.copyWith(
          title: titleQuery.isNotEmpty ? titleQuery : existing.title,
          content: newContent.isNotEmpty ? newContent : existing.content,
          updatedAt: DateTime.now(),
        );
        notes[idx] = updated;
        await _storage.saveNotes(notes);
        _onNotesChanged();
        return {
          'status': 'updated',
          'id': updated.id,
          'title': updated.title,
        };

      case 'delete':
        final id = (args['id']?.toString() ?? '').trim();
        final titleQuery = (args['title']?.toString() ?? '').trim();
        final before = notes.length;
        notes.removeWhere(
          (n) =>
              (id.isNotEmpty && n.id == id) ||
              (titleQuery.isNotEmpty &&
                  n.title.toLowerCase() == titleQuery.toLowerCase()),
        );
        if (notes.length == before) {
          return {'error': 'لم يتم العثور على ملاحظة مطابقة للحذف.'};
        }
        await _storage.saveNotes(notes);
        _onNotesChanged();
        return {'status': 'deleted', 'remaining_count': notes.length};

      default:
        return {'error': 'عملية غير مدعومة: $action'};
    }
  }
}

class _MathParser {
  final String _src;
  int _pos = 0;

  _MathParser(String raw) : _src = _normalize(raw);

  static String _normalize(String input) {
    const arabicDigits = '٠١٢٣٤٥٦٧٨٩';
    const easternDigits = '۰۱۲۳۴۵۶۷۸۹';
    final buffer = StringBuffer();
    for (final unit in input.runes) {
      final ch = String.fromCharCode(unit);
      final aIdx = arabicDigits.indexOf(ch);
      if (aIdx != -1) {
        buffer.write(aIdx);
      } else {
        final eIdx = easternDigits.indexOf(ch);
        if (eIdx != -1) {
          buffer.write(eIdx);
        } else if (ch == '×') {
          buffer.write('*');
        } else if (ch == '÷') {
          buffer.write('/');
        } else if (ch == '،' || ch == ',') {
          continue;
        } else if (ch.trim().isEmpty) {
          continue;
        } else {
          buffer.write(ch.toLowerCase());
        }
      }
    }
    return buffer.toString();
  }

  double parse() {
    if (_src.isEmpty) {
      throw const FormatException('التعبير فارغ');
    }
    final val = _parseExpression();
    if (_pos < _src.length) {
      throw FormatException('رمز غير متوقع "${_src[_pos]}"');
    }
    if (val.isNaN || val.isInfinite) {
      throw const FormatException('ناتج غير معرف');
    }
    return val;
  }

  double _parseExpression() {
    var value = _parseTerm();
    while (_pos < _src.length) {
      final ch = _src[_pos];
      if (ch == '+') {
        _pos++;
        value += _parseTerm();
      } else if (ch == '-') {
        _pos++;
        value -= _parseTerm();
      } else {
        break;
      }
    }
    return value;
  }

  double _parseTerm() {
    var value = _parsePower();
    while (_pos < _src.length) {
      final ch = _src[_pos];
      if (ch == '*') {
        _pos++;
        value *= _parsePower();
      } else if (ch == '/') {
        _pos++;
        final denom = _parsePower();
        if (denom == 0) {
          throw const FormatException('قسمة على صفر');
        }
        value /= denom;
      } else if (ch == '%') {
        _pos++;
        final mod = _parsePower();
        if (mod == 0) {
          throw const FormatException('باقي قسمة على صفر');
        }
        value %= mod;
      } else {
        break;
      }
    }
    return value;
  }

  double _parsePower() {
    final base = _parseUnary();
    if (_pos < _src.length && _src[_pos] == '^') {
      _pos++;
      final exp = _parsePower();
      return math.pow(base, exp).toDouble();
    }
    return base;
  }

  double _parseUnary() {
    if (_pos < _src.length) {
      if (_src[_pos] == '+') {
        _pos++;
        return _parseUnary();
      }
      if (_src[_pos] == '-') {
        _pos++;
        return -_parseUnary();
      }
    }
    return _parsePrimary();
  }

  double _parsePrimary() {
    if (_pos >= _src.length) {
      throw const FormatException('نهاية غير متوقعة للتعبير');
    }
    final ch = _src[_pos];
    if (ch == '(') {
      _pos++;
      final val = _parseExpression();
      if (_pos >= _src.length || _src[_pos] != ')') {
        throw const FormatException('قوس إغلاق مفقود');
      }
      _pos++;
      return val;
    }

    if (_isLetter(ch)) {
      final start = _pos;
      while (_pos < _src.length && _isLetter(_src[_pos])) {
        _pos++;
      }
      final ident = _src.substring(start, _pos);
      if (ident == 'pi') return math.pi;
      if (ident == 'e') return math.e;

      if (_pos >= _src.length || _src[_pos] != '(') {
        throw FormatException('دالة غير معروفة "$ident"');
      }
      _pos++;
      final arg = _parseExpression();
      if (_pos >= _src.length || _src[_pos] != ')') {
        throw const FormatException('قوس إغلاق مفقود بعد الدالة');
      }
      _pos++;

      switch (ident) {
        case 'sqrt':
          if (arg < 0) throw const FormatException('جذر عدد سالب');
          return math.sqrt(arg);
        case 'sin':
          return math.sin(arg);
        case 'cos':
          return math.cos(arg);
        case 'tan':
          return math.tan(arg);
        case 'log':
        case 'ln':
          if (arg <= 0) throw const FormatException('لوغاريتم لعدد غير موجب');
          return math.log(arg);
        case 'abs':
          return arg.abs();
        case 'round':
          return arg.roundToDouble();
        case 'floor':
          return arg.floorToDouble();
        case 'ceil':
          return arg.ceilToDouble();
        default:
          throw FormatException('دالة غير مدعومة "$ident"');
      }
    }

    final start = _pos;
    var hasDot = false;
    while (_pos < _src.length) {
      final c = _src[_pos];
      if (c == '.' && !hasDot) {
        hasDot = true;
        _pos++;
      } else if (_isDigit(c)) {
        _pos++;
      } else {
        break;
      }
    }
    if (start == _pos) {
      throw FormatException('رمز غير صالح "$ch"');
    }
    final numStr = _src.substring(start, _pos);
    final parsed = double.tryParse(numStr);
    if (parsed == null) {
      throw FormatException('رقم غير صالح "$numStr"');
    }
    return parsed;
  }

  static bool _isDigit(String c) {
    final code = c.codeUnitAt(0);
    return code >= 48 && code <= 57;
  }

  static bool _isLetter(String c) {
    final code = c.codeUnitAt(0);
    return code >= 97 && code <= 122;
  }
}
