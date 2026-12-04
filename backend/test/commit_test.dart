// P12b: koordinatorning ikki testi, faqat nima so'ralganini yozib boradigan "bazalar" bilan.
// Hodisalar ro'yxati ma'ruzadagi protokolning o'zi, tartibi bilan.
import 'package:hotel_booking/api/commit.dart';
import 'package:test/test.dart';

/// So'ralgan har bir xabarni haqiqiysi ishga tushiradigan SQL shaklida yozadi va aytilgandek ovoz beradi.
class RecordingDatabase implements Participant {
  @override
  final String name;
  final List<String> events;
  final bool votesYes;

  RecordingDatabase(this.name, this.events, {this.votesYes = true});

  @override
  Future<bool> prepare(String gid) async {
    events.add("PREPARE TRANSACTION '$gid'");
    return votesYes;
  }

  @override
  Future<bool> commitPrepared(String gid) async {
    events.add("COMMIT PREPARED '$gid'");
    return true;
  }

  @override
  Future<void> rollbackPrepared(String gid) async {
    events.add("ROLLBACK PREPARED '$gid'");
  }
}

class RecordingLog implements DecisionLog {
  final List<String> events;

  RecordingLog(this.events);

  @override
  Future<bool> write(String transaction, String decision) async {
    events.add('decisions: $transaction $decision');
    return true;
  }
}

void main() {
  test('the decision is written before anybody is told to commit', () async {
    final events = <String>[];
    final coordinator = TwoPhaseCommit(RecordingLog(events));

    final outcome = await coordinator.commit('R101',
        [RecordingDatabase('booking', events), RecordingDatabase('payment', events)]);

    expect(outcome, Outcome.committed);
    expect(events, [
      "PREPARE TRANSACTION 'booking-R101'",
      "PREPARE TRANSACTION 'payment-R101'",
      'decisions: R101 commit',
      "COMMIT PREPARED 'booking-R101'",
      "COMMIT PREPARED 'payment-R101'",
    ]);
  });

  test('a no from payments undoes the promise of bookings', () async {
    final events = <String>[];
    final coordinator = TwoPhaseCommit(RecordingLog(events));

    final outcome = await coordinator.commit('R101', [
      RecordingDatabase('booking', events),
      RecordingDatabase('payment', events, votesYes: false),
    ]);

    expect(outcome, Outcome.aborted);
    // To'lovlar bazasiga ham bekor qilish aytiladi: va'dasi yetgan bo'lishi mumkin, javobi yetmagan bo'lsa ham.
    // Hech kimga commit buyurilmaydi.
    expect(events, [
      "PREPARE TRANSACTION 'booking-R101'",
      "PREPARE TRANSACTION 'payment-R101'",
      'decisions: R101 abort',
      "ROLLBACK PREPARED 'booking-R101'",
      "ROLLBACK PREPARED 'payment-R101'",
    ]);
  });
}
