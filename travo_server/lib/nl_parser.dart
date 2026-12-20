import 'matching.dart';
import 'models.dart';
import 'seed_data.dart';

class ParseResult {
  final RideRequest request;
  final String understood;
  final String parser;
  final String? pickupName;
  final String? dropName;

  const ParseResult({
    required this.request,
    required this.understood,
    required this.parser,
    required this.pickupName,
    required this.dropName,
  });

  Map<String, dynamic> toJson() => {
        'request': {
          'pickup': request.pickup.toJson(),
          'drop': request.drop.toJson(),
          'timeMinutes': request.timeMinutes,
          'flexMinutes': request.flexMinutes,
          'maxWaitMinutes': request.maxWaitMinutes,
          'type': request.type,
          'days': request.days,
          'returnTimeMinutes': request.returnTimeMinutes,
          'womenOnly': request.womenOnly,
          'verifiedOnly': request.verifiedOnly,
          'weights': request.weights.toJson(),
          'corridorKm': request.corridorKm,
        },
        'understood': understood,
        'parser': parser,
      };
}

const Map<String, String> _kPlaceAliases = {
  'hitec city': 'Hitech City',
  'hi-tech city': 'Hitech City',
  'hitech': 'Hitech City',
  'fin dist': 'Financial District',
  'financial dist': 'Financial District',
  'secbad': 'Secunderabad',
  'jubilee': 'Jubilee Hills',
  'banjara': 'Banjara Hills',
  'lb nagar': 'LB Nagar',
  'l b nagar': 'LB Nagar',
  'kukatpally': 'Kukatpally',
  'kphb': 'Kukatpally',
};


ParseResult parseNaturalLanguageRequest(
  String text, {
  bool useLlm = false,
}) {
  // Optional LLM hook flag; defaults to rule-based parser and falls back
  // cleanly to rule-based when no LLM endpoint/key is configured.
  final parserUsed = useLlm ? 'rule-based (llm-fallback)' : 'rule-based';
  final lower = text.toLowerCase();

  // 1. Find known places ordered by appearance in the text.
  final matches = <({int index, int end, String placeName})>[];

  final candidates = <String, String>{
    for (final name in kPlaces.keys) name.toLowerCase(): name,
    ..._kPlaceAliases,
  };
  final sortedKeys = candidates.keys.toList()
    ..sort((a, b) => b.length.compareTo(a.length));

  for (final key in sortedKeys) {
    final pattern = RegExp(r'\b' + RegExp.escape(key) + r'\b');
    for (final m in pattern.allMatches(lower)) {
      final overlaps = matches.any(
        (existing) => !(m.end <= existing.index || m.start >= existing.end),
      );
      if (!overlaps) {
        matches.add((
          index: m.start,
          end: m.end,
          placeName: candidates[key]!,
        ));
      }
    }
  }
  matches.sort((a, b) => a.index.compareTo(b.index));

  var pickup = kPlaces['Kondapur']!;
  var drop = kPlaces['Gachibowli']!;
  String? detectedPickup;
  String? detectedDrop;

  if (matches.length >= 2) {
    detectedPickup = matches[0].placeName;
    detectedDrop = matches[1].placeName;
    // Check explicit "to X from Y" reversal if user phrased drop before pickup
    final toIdx = lower.indexOf(RegExp(r'\bto\b'));
    final fromIdx = lower.indexOf(RegExp(r'\bfrom\b'));
    if (toIdx != -1 &&
        fromIdx != -1 &&
        toIdx < fromIdx &&
        matches[0].index > toIdx &&
        matches[1].index > fromIdx) {
      detectedPickup = matches[1].placeName;
      detectedDrop = matches[0].placeName;
    }
    pickup = kPlaces[detectedPickup]!;
    drop = kPlaces[detectedDrop]!;
  } else if (matches.length == 1) {
    final only = matches.first.placeName;
    if (RegExp(r'\bto\s+' + RegExp.escape(only.toLowerCase())).hasMatch(lower)) {
      detectedDrop = only;
      drop = kPlaces[only]!;
      if (pickup.name == drop.name) {
        pickup = kPlaces['Miyapur']!;
      }
    } else {
      detectedPickup = only;
      pickup = kPlaces[only]!;
      if (drop.name == pickup.name) {
        drop = kPlaces['Financial District']!;
      }
    }
  }

  // 2. Parse time (and optional return time)
  var timeMinutes = 540; // 9:00 AM default
  int? returnTimeMinutes;

  final returnMatch = RegExp(
    r'(?:return|back|evening)\s*(?:at|around|by)?\s*(\d{1,2})(?::(\d{2}))?\s*(am|pm)?',
  ).firstMatch(lower);
  if (returnMatch != null) {
    returnTimeMinutes = _toMinutes(
      int.parse(returnMatch.group(1)!),
      int.tryParse(returnMatch.group(2) ?? '0') ?? 0,
      returnMatch.group(3),
      defaultPm: true,
    );
  }

  // Remove return-time clause before finding morning departure time
  final morningText =
      returnMatch == null ? lower : lower.replaceRange(returnMatch.start, returnMatch.end, ' ');

  final timeRegex = RegExp(
    r'(?:\bat\s+|\baround\s+|\bby\s+)?(\d{1,2})(?::(\d{2}))?\s*(am|pm)\b|\b(?:at|around|by)\s+(\d{1,2})(?::(\d{2}))?\b',
  );
  final tm = timeRegex.firstMatch(morningText);
  if (tm != null) {
    if (tm.group(1) != null) {
      timeMinutes = _toMinutes(
        int.parse(tm.group(1)!),
        int.tryParse(tm.group(2) ?? '0') ?? 0,
        tm.group(3),
      );
    } else if (tm.group(4) != null) {
      timeMinutes = _toMinutes(
        int.parse(tm.group(4)!),
        int.tryParse(tm.group(5) ?? '0') ?? 0,
        null,
      );
    }
  }

  // 3. Parse max wait ("max wait 10 min", "wait 5 min") and flexibility ("15 min", "flex 30")
  var maxWaitMinutes = 10;
  final waitRegex = RegExp(
    r'(?:max\s*wait|wait(?:ing)?(?:\s*limit)?)\s*(?:of|:)?\s*(\d{1,2})\s*(?:min|mins|minutes)\b',
  );
  final wm = waitRegex.firstMatch(lower);
  final textWithoutWait =
      wm == null ? lower : lower.replaceRange(wm.start, wm.end, ' ');
  if (wm != null) {
    maxWaitMinutes = int.parse(wm.group(1)!).clamp(0, 60);
  }

  var flexMinutes = 20;
  final flexRegex = RegExp(r'(?:±\s*|within\s+|flex\s*)?(\d{1,2})\s*(?:min|mins|minutes)\b');
  final fm = flexRegex.firstMatch(textWithoutWait);
  if (fm != null) {
    flexMinutes = int.parse(fm.group(1)!).clamp(5, 60);
  }

  // 4. Parse days
  List<int> days;
  if (RegExp(r'\b(daily|everyday|every day|all days)\b').hasMatch(lower)) {
    days = [0, 1, 2, 3, 4, 5];
  } else if (RegExp(r'\b(weekdays|weekday|mon-fri|office days)\b').hasMatch(lower)) {
    days = [0, 1, 2, 3, 4];
  } else if (RegExp(r'\bmwf\b').hasMatch(lower)) {
    days = [0, 2, 4];
  } else {
    final parsedDays = <int>{};
    final dayMap = {
      RegExp(r'\bmon(?:day)?\b'): 0,
      RegExp(r'\btue(?:sday)?\b'): 1,
      RegExp(r'\bwed(?:nesday)?\b'): 2,
      RegExp(r'\bthu(?:rsday)?\b'): 3,
      RegExp(r'\bfri(?:day)?\b'): 4,
      RegExp(r'\bsat(?:urday)?\b'): 5,
    };
    for (final entry in dayMap.entries) {
      if (entry.key.hasMatch(lower)) {
        parsedDays.add(entry.value);
      }
    }
    days = parsedDays.isNotEmpty
        ? (parsedDays.toList()..sort())
        : [0, 1, 2, 3, 4];
  }

  // 5. Parse ride type
  var type = 'any';
  if (RegExp(r'\b(car|cab|sedan|suv)\b').hasMatch(lower)) {
    type = 'car';
  } else if (RegExp(r'\b(bike|motorbike|scooter|two-wheeler|two wheeler)\b')
      .hasMatch(lower)) {
    type = 'bike';
  }

  // 6. Parse safety filters
  final womenOnly =
      RegExp(r'\b(woman|women|female|ladies|lady)\b').hasMatch(lower);
  final verifiedOnly = RegExp(r'\b(verified|verify)\b').hasMatch(lower);

  final request = RideRequest(
    pickup: pickup,
    drop: drop,
    timeMinutes: timeMinutes,
    flexMinutes: flexMinutes,
    maxWaitMinutes: maxWaitMinutes,
    type: type,
    days: days,
    returnTimeMinutes: returnTimeMinutes,
    womenOnly: womenOnly,
    verifiedOnly: verifiedOnly,
  );

  const dayNames = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];
  final dayDesc = days.length == 6
      ? 'Daily (Mon–Sat)'
      : (days.length == 5 && !days.contains(5)
          ? 'Weekdays (Mon–Fri)'
          : days.map((d) => dayNames[d]).join(', '));
  final typeDesc = type == 'any' ? 'Any ride' : type.toUpperCase();
  final parts = <String>[
    '${pickup.name} → ${drop.name}',
    'at ${formatTimeMinutes(timeMinutes)} (±$flexMinutes min, max wait $maxWaitMinutes min)',
    dayDesc,
    typeDesc,
    if (returnTimeMinutes != null)
      'Return ${formatTimeMinutes(returnTimeMinutes)}',
    if (womenOnly) 'Women drivers only',
    if (verifiedOnly) 'Verified only',
  ];

  final understood = 'Understood: ${parts.join(' • ')}';

  return ParseResult(
    request: request,
    understood: understood,
    parser: parserUsed,
    pickupName: detectedPickup,
    dropName: detectedDrop,
  );
}

int _toMinutes(
  int hourRaw,
  int minuteRaw,
  String? meridiem, {
  bool defaultPm = false,
}) {
  var h = hourRaw.clamp(0, 23);
  final m = minuteRaw.clamp(0, 59);
  if (meridiem == 'am') {
    if (h == 12) h = 0;
  } else if (meridiem == 'pm') {
    if (h < 12) h += 12;
  } else if (defaultPm) {
    if (h >= 1 && h <= 11) h += 12;
  } else {
    // Morning commute heuristic when am/pm omitted
    if (h >= 1 && h <= 5) h += 12;
  }
  return h * 60 + m;
}
