/// P12c dan beri bin/main.dart uni ulamaydi: karta kompaniyasi PREPARE TRANSACTION ni bilmaydi (ADR-008).
/// Koordinator o'z testlari bilan (test/commit_test.dart) P12b topshirig'i sifatida qoldi.
/// P12b: ikki fazali commit koordinatori. Ikki alohida bazada o'zgarishlar yoziladi; ular birga commit
/// bo'ladi yoki hech biri bo'lmaydi, jarayon o'rtada o'lganda ham.
///
/// Tartib: (1) har bir ishtirokchi PREPARE qiladi, ya'ni va'da beradi; (2) QAROR koordinatorning o'z
/// jadvaliga yoziladi, hech kimga aytilmasdan oldin; (3) har biriga COMMIT PREPARED aytiladi.
/// Qaror yozilgach hech narsa bekor qilinmaydi: javob bermagan ishtirokchi keyin qo'lda tugatiladi.
library;

enum Outcome { committed, aborted }

/// Qarorni yozib bo'lmadi: yozilgan-yozilmagani noma'lum, ikkala va'da tugatilmay turibdi,
/// ularni odam daftarga qarab tugatadi (docs/two-databases.md).
class DecisionNotWritten implements Exception {
  final String transaction;
  const DecisionNotWritten(this.transaction);

  @override
  String toString() => 'DecisionNotWritten: $transaction';
}

/// Ikki fazali commitda qatnashadigan bitta baza.
abstract interface class Participant {
  String get name;

  /// va'da beradi (PREPARE TRANSACTION). false: yo'q yoki javob kelmadi.
  Future<bool> prepare(String gid);

  Future<bool> commitPrepared(String gid);

  Future<void> rollbackPrepared(String gid);
}

/// Koordinatorning daftari: decisions jadvali.
abstract interface class DecisionLog {
  Future<bool> write(String transaction, String decision);
}

class TwoPhaseCommit {
  final DecisionLog _log;

  /// Qaror yozilgandan keyin va hech kimga aytilmasdan oldin chaqiriladi.
  /// HOTEL_CRASH_BETWEEN_PHASES shu yerda jarayonni to'xtatadi (Step 5); aks holda hech narsa qilmaydi.
  final void Function(String transaction) _betweenPhases;

  TwoPhaseCommit(this._log, [void Function(String transaction)? betweenPhases])
      : _betweenPhases = betweenPhases ?? ((_) {});

  /// Shu so'rov uchun har bir ishtirokchi ushlab turgan ishni commit qiladi, yoki hech birini.
  /// [transaction] ishni nomlaydi (R101); har bir ishtirokchining global tranzaksiyasi
  /// "<nomi>-<transaction>": booking-R101 va payment-R101.
  Future<Outcome> commit(
      String transaction, List<Participant> participants) async {
    // Birinchi faza: hamma va'da beradi, yoki hech kim commit qilmaydi.
    final asked = <Participant>[];
    for (final participant in participants) {
      asked.add(participant);
      if (!await participant.prepare('${participant.name}-$transaction')) {
        await _abort(transaction, asked);
        return Outcome.aborted;
      }
    }

    // Qaror koordinatorning o'z jadvalida, hech kimga aytilmasdan oldin. Yozib bo'lmasa, yozilgan-yozilmagani
    // noma'lum: ikkalasi prepared qoladi va odam hal qiladi.
    if (!await _log.write(transaction, 'commit')) {
      final names =
          participants.map((p) => '${p.name}-$transaction').join(' and ');
      print('Not finished: $names are prepared and the decision for $transaction may not be written; '
          'read the decisions table and finish both by hand (docs/two-databases.md).');
      throw DecisionNotWritten(transaction);
    }
    _betweenPhases(transaction);

    // Ikkinchi faza: va'da bergan ishtirokchi rad eta olmaydi va qarorni qaytarib bo'lmaydi. Javob bermagani
    // keyin qo'lda tugatiladi, hech qachon bekor qilinmaydi.
    for (final participant in participants) {
      final gid = '${participant.name}-$transaction';
      if (!await participant.commitPrepared(gid)) {
        print("Not finished: COMMIT PREPARED '$gid' did not go through. The decision is commit, "
            'so finish it by hand (docs/two-databases.md).');
      }
    }
    return Outcome.committed;
  }

  Future<void> _abort(String transaction, List<Participant> asked) async {
    // Hech kimga commit buyurilmagan, shuning uchun bekor qilish xavfsiz. Qator odamlar uchun: qator bo'lmasa ham
    // javob bir xil, chunki "commit" doim birinchi yoziladi.
    await _log.write(transaction, 'abort');
    // So'ralgan har bir ishtirokchi, va'da bermaganlar ham: javobi yo'lda yo'qolgan bo'lsa, va'dasi yetib borgan bo'lishi mumkin.
    // Har biri o'zi biladi: PostgreSQL "yo'q" degan ishtirokchida shu nom ostida hech narsa yo'q va u tegmaydi.
    for (final participant in asked) {
      await participant.rollbackPrepared('${participant.name}-$transaction');
    }
  }
}
