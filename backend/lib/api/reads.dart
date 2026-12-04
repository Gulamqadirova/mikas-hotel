/// P12: o'z yozuvingni o'qi. Mehmon bron qilgach yoki bekor qilgach, uning o'qishlari bir necha soniya
/// primary ga boradi, chunki replica uning o'zgarishini hali olmagan bo'lishi mumkin. Qolganlar replica dan o'qiydi.
///
/// Eslatma mehmon tomonidagi cookie da, bu jarayonda emas: u keyingi so'rov bilan qaysi nusxa javob
/// bersa, o'shanga qaytadi va mehmonning sessiyasi bilan tugaydi. Saytni boshqa qurilmada ochsa, u
/// boshqalar kabi yangi o'quvchi.
library;

import 'package:hotel_booking/reservations/reservations.dart';
import 'package:shelf/shelf.dart';

const cookieName = 'hotel-wrote-at';
const readFromHeader = 'Hotel-Read-From';

/// O'qish borishi mumkin bo'lgan ikki baza. Primary hamma yozuvni oladi va doim eng yangi javobga ega;
/// replica primary ni bir lahzadan keyin nusxalaydi va bir lahza eskirgan bo'lishi mumkin bo'lgan o'qishlarni oladi.
enum ReadFrom { replica, primary }

/// O'qish nimani javob berdi va qaysi baza haqiqatan javob berdi: replica ga ulanib bo'lmasa,
/// wiring o'qishni primary ga yuborgan bo'lishi mumkin.
class ReadAnswer<T> {
  final T result;
  final ReadFrom readFrom;

  const ReadAnswer(this.result, this.readFrom);
}

/// Bitta o'qishni so'ralgan bazada bajaradi. Ikki baza nima ekanini bin/main.dart hal qiladi.
typedef ReadWork = Future<ReadAnswer<T>> Function<T>(
    ReadFrom wanted, Future<T> Function(BookingService service) work);

/// Mehmonning o'qishi qayerga ketishini uning oxirgi yozuvi qoldirgan cookie dan hal qiladi.
class ReadYourWrites {
  final DateTime Function() now;
  final Duration window;

  ReadYourWrites(this.now, this.window);

  /// Bron yoki bekor qilish primary da saqlangandan keyin chaqiriladi.
  Response remember(Response response) {
    final wroteAtMs = now().millisecondsSinceEpoch;
    return response.change(headers: {
      'set-cookie':
          '$cookieName=$wroteAtMs; max-age=${window.inSeconds}; path=/; samesite=lax; httponly',
    });
  }

  /// Eslatma oynadan yosh bo'lsa primary, aks holda replica. O'qib bo'lmaydigan eslatma eslatma emas:
  /// soxta cookie qila oladigan eng yomon narsa o'z o'qishlarini primary ga yuborish.
  ReadFrom choose(Request request) {
    final header = request.headers['cookie'];
    if (header == null) return ReadFrom.replica;
    String? text;
    for (final part in header.split(';')) {
      final pair = part.trim().split('=');
      if (pair.length == 2 && pair[0] == cookieName) text = pair[1];
    }
    if (text == null || !RegExp(r'^[0-9]{1,15}$').hasMatch(text)) {
      return ReadFrom.replica;
    }
    final wroteAt = DateTime.fromMillisecondsSinceEpoch(int.parse(text));
    final age = now().difference(wroteAt);
    return age < window ? ReadFrom.primary : ReadFrom.replica;
  }
}
