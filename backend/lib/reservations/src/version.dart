/// P12c Step 5: har bir mashina uchun bitta hisoblagich. Soat emas, hisoblagichlar hal qiladi.
const machine = 'A'; // bu ilova; planshet B deb o'zini sanaydi

enum Comparison {
  same, // tahrir saqlangan narsani aynan ko'rgan
  older, // tahrir saqlangan o'zgarishni o'tkazib yuborgan: rad etiladi
  newer, // tahrir saqlanganning hammasini va undan ko'prog'ini ko'rgan
  clash, // har ikki tomonda ikkinchisi ko'rmagan o'zgarish bor: ikkalasi saqlanadi
}

/// Hisoblagichma-hisoblagich; bir tomonda yo'q mashina u yerda 0 hisoblanadi.
Comparison compare(Map<String, int> basedOn, Map<String, int> stored) {
  final machines = {...basedOn.keys, ...stored.keys};
  var allEqual = true, allLessOrEqual = true, allGreaterOrEqual = true;
  for (final name in machines) {
    final mine = basedOn[name] ?? 0, theirs = stored[name] ?? 0;
    if (mine != theirs) allEqual = false;
    if (mine > theirs) allLessOrEqual = false;
    if (mine < theirs) allGreaterOrEqual = false;
  }
  if (allEqual) return Comparison.same;
  if (allLessOrEqual) return Comparison.older;
  if (allGreaterOrEqual) return Comparison.newer;
  return Comparison.clash;
}

/// Mashina tahrirni qabul qilgach versiya: ikki tomon ko'rgan har bir o'zgarish, ustiga bitta.
Map<String, int> advance(Map<String, int> basedOn, Map<String, int> stored,
    [String who = machine]) {
  final merged = <String, int>{
    for (final name in {...basedOn.keys, ...stored.keys})
      name: (basedOn[name] ?? 0) > (stored[name] ?? 0)
          ? basedOn[name]!
          : (stored[name] ?? 0),
  };
  merged[who] = (merged[who] ?? 0) + 1;
  return Map.fromEntries(merged.entries.toList()
    ..sort((a, b) => a.key.compareTo(b.key)));
}

/// Saqlangan maxsus so'rov va uning versiyasi (qulflangan holda o'qilgan).
class SpecialRequestState {
  final String status;
  final String? text;
  final Map<String, int> version;

  const SpecialRequestState(this.status, this.text, this.version);
}

class SpecialRequestEdit {
  /// Applied, Stale, Clash, Ahead yoki NotFound.
  final String outcome;
  final String? text;
  final Map<String, int>? version;

  const SpecialRequestEdit(this.outcome, [this.text, this.version]);
}
