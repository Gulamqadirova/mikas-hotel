/// P12b: koordinatorning PostgreSQL ishtirokchisi va qaror daftari (decisions jadvali). P12c dan beri ulanmagan (ADR-008).
import 'package:hotel_booking/api/commit.dart';
import 'package:postgres/postgres.dart';

/// SQLSTATE 42704: undefined_object, bunday nomli tayyorlangan tranzaksiya yo'q.
const undefinedObject = '42704';

bool _unreachable(String? state) =>
    state != null && (state.startsWith('08') || state.startsWith('57'));

/// Ikki fazali commitdagi bitta PostgreSQL bazasi, bitta so'rovning ochiq tranzaksiyasini ushlab turadi.
class PostgresParticipant implements Participant {
  @override
  final String name;

  /// So'rovning shu bazadagi o'z tranzaksiyasi: PREPARE TRANSACTION uni va'daga aylantiradi.
  final Session _session;

  /// Koordinatorning shu bazaga o'z kichik pooli. COMMIT PREPARED tranzaksiya blokida ishlamaydi va
  /// so'rov ushlab turgan ulanishni hech qachon kutmasligi kerak.
  final Pool _commits;

  /// PostgreSQL o'zi PREPARE ga xato bilan javob bergan bo'lsa true: bu tranzaksiya va'da bermagan,
  /// nom esa boshqa tranzaksiyaniki bo'lishi ham mumkin (42710, "already in use").
  bool _answeredNo = false;

  PostgresParticipant(this.name, this._session, this._commits);

  @override
  Future<bool> prepare(String gid) async {
    try {
      // gid ketma-ketlik bergan bron id sidan (R101) quriladi, so'rovdan hech qachon.
      await _session.execute("PREPARE TRANSACTION '$gid'");
      return true;
    } on ServerException catch (error) {
      _answeredNo = !_unreachable(error.code);
      print('$gid did not promise (${error.message}).');
      return false;
    } catch (error) {
      _answeredNo = false; // javob kelmadi: va'da yetib borgan bo'lishi mumkin
      print('$gid did not promise ($error).');
      return false;
    }
  }

  @override
  Future<bool> commitPrepared(String gid) async {
    try {
      await _commits.execute("COMMIT PREPARED '$gid'");
      return true;
    } catch (error) {
      print("COMMIT PREPARED '$gid' failed ($error).");
      return false;
    }
  }

  @override
  Future<void> rollbackPrepared(String gid) async {
    if (_answeredNo) {
      // U ochiq "yo'q" dedi, shuning uchun bu nom ostida bizning va'damiz yo'q, va nomni bekor qilish
      // boshqa ishni bekor qilishi mumkin. Faqat yo'qolgan javob yetib borgan va'dani yashirishi mumkin.
      return;
    }
    try {
      await _commits.execute("ROLLBACK PREPARED '$gid'");
    } on ServerException catch (error) {
      if (error.code == undefinedObject) return; // va'da bermagan: bekor qiladigan narsa yo'q
      print("Not finished: ROLLBACK PREPARED '$gid' failed (${error.message}); undo it by hand.");
    } catch (error) {
      print("Not finished: ROLLBACK PREPARED '$gid' failed ($error); undo it by hand.");
    }
  }
}

/// Koordinatorning daftari: hotel bazasidagi decisions jadvali (db/init.sql).
///
/// Har bir qaror o'z qisqa tranzaksiyasida, koordinatorning o'z poolida: hech qaysi baza tugatishga
/// buyurilmasdan oldin commit bo'ladi va hamma o'qiy oladi.
class PostgresDecisionLog implements DecisionLog {
  final Pool _pool;

  PostgresDecisionLog(this._pool);

  @override
  Future<bool> write(String transaction, String decision) async {
    try {
      await _pool.execute(
        Sql.named('INSERT INTO decisions (reservation_id, decision) VALUES (@id, @decision)'),
        parameters: {'id': transaction, 'decision': decision},
      );
      return true;
    } catch (error) {
      print('The decision $decision for $transaction was not written ($error).');
      return false;
    }
  }
}
