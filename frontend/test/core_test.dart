import 'package:flutter_test/flutter_test.dart';
import 'package:hotel_app/core/api.dart';
import 'package:hotel_app/core/currency.dart';
import 'package:hotel_app/core/models.dart';
import 'package:hotel_app/core/payment_card.dart';
import 'package:hotel_app/core/search_query.dart';
import 'package:hotel_app/core/settings.dart';
import 'package:hotel_app/l10n/l10n.dart';
import 'package:hotel_app/l10n/strings.dart';

void main() {
  group('Currency', () {
    test('tilga qarab tanlanadi', () {
      expect(Currency.of(AppLang.uz).code, 'UZS');
      expect(Currency.of(AppLang.en).code, 'USD');
      expect(Currency.of(AppLang.ru).code, 'RUB');
      expect(Currency.of(AppLang.ko).code, 'KRW');
    });

    test("so'm mingtagacha yaxlitlanadi, probel bilan ajratiladi, belgi oxirida", () {
      // 150 EUR × 14300 = 2 145 000
      expect(Currency.uzs.format(150), "2 145 000 so'm");
    });

    test('dollar belgisi oldinda, verguldan foydalanadi', () {
      // 150 EUR × 1.16 = 174
      expect(Currency.usd.format(150), r'$174');
    });

    test('von yuztagacha yaxlitlanadi, belgi oldinda', () {
      // 150 EUR × 1650 = 247 500 -> yuzgacha -> 247500
      expect(Currency.krw.format(150), '₩247,500');
    });

    test('rubl o\'ntagacha yaxlitlanadi', () {
      // 1 EUR × 92 = 92
      expect(Currency.rub.format(1), '92 ₽');
    });

    test('nol EUR', () {
      expect(Currency.uzs.format(0), "0 so'm");
    });
  });

  group('Bank kartasi', () {
    test('brend raqamdan aniqlanadi', () {
      expect(brandOf('4242 4242 4242 4242'), CardBrand.visa);
      expect(brandOf('5555 5555 5555 4444'), CardBrand.mastercard);
      expect(brandOf('9860 0101 0101 0101'), CardBrand.humo);
      expect(brandOf('8600 1234 5678 9012'), CardBrand.uzcard);
      expect(brandOf('0000'), CardBrand.unknown);
    });

    test('Luhn tekshiruvi', () {
      expect(luhnValid('4242424242424242'), isTrue);
      expect(luhnValid('4242424242424241'), isFalse);
    });

    test('Visa raqami Luhn bo\'yicha tekshiriladi', () {
      expect(validateCardNumber('4242 4242 4242 4242'), isNull);
      expect(validateCardNumber('4242 4242 4242 4241'), 'card.err.number');
      expect(validateCardNumber(''), 'card.err.empty');
    });

    test('Humo va Uzcard uchun faqat uzunlik (16 raqam)', () {
      expect(validateCardNumber('9860 0101 0101 0101'), isNull);
      expect(validateCardNumber('8600 0101 0101 0101'), isNull);
      expect(validateCardNumber('9860 0101 0101'), 'card.err.length');
    });

    test('muddat: format, oy, eskirgan', () {
      final now = DateTime(2026, 12, 4);
      expect(validateExpiry('12/28', now: now), isNull);
      expect(validateExpiry('13/28', now: now), 'card.err.month');
      expect(validateExpiry('11/26', now: now), 'card.err.expired');
      expect(validateExpiry('12/26', now: now), isNull); // shu oy hali amal qiladi
      expect(validateExpiry('1228', now: now), 'card.err.expiryFormat');
    });

    test('CVC 3 yoki 4 raqam', () {
      expect(validateCvc('123'), isNull);
      expect(validateCvc('1234'), isNull);
      expect(validateCvc('12'), 'card.err.cvc');
    });

    test('raqam guruhlanadi va oxirgi 4 ta', () {
      expect(groupCardNumber('4242424242424242'), '4242 4242 4242 4242');
      expect(last4('4242 4242 4242 4242'), '4242');
    });
  });

  group('Qidiruv va narx', () {
    test('tunlar soni', () {
      expect(nightsBetween(DateTime(2026, 12, 4), DateTime(2026, 12, 7)), 3);
    });

    test('narx: jami, depozit, mehmonxonada to\'lov', () {
      const price = PriceBreakdown(200, 3);
      expect(price.total, 600);
      expect(price.deposit, 360); // 120 × 3
      expect(price.payAtHotel, 240);
    });

    test('copyWith hududni tozalaydi', () {
      final q = SearchQuery.initial().copyWith(region: 'samarkand');
      expect(q.region, 'samarkand');
      expect(q.copyWith(clearRegion: true).region, isNull);
    });

    test('mehmonlar soni', () {
      expect(SearchQuery.initial().copyWith(adults: 2, children: 3).guests, 5);
    });
  });

  group('Modellar', () {
    final hotelJson = {
      'id': 'mikas-city',
      'name': 'Mikas Hotel Tashkent City',
      'region': 'tashkent',
      'city': 'tashkent',
      'category': 'city',
      'address': 'Amir Temur ko\'chasi 1',
      'stars': 5,
      'rating': 9.2,
      'reviews': 1384,
      'description': {'uz': 'Zamonaviy', 'en': 'Modern', 'ru': 'Современный', 'ko': '현대적'},
      'amenities': ['wifi', 'pool'],
      'images': ['https://img/1.jpg', 'https://img/2.jpg'],
      'latitude': 41.311,
      'longitude': 69.279,
      'checkInTime': '14:00',
      'checkOutTime': '12:00',
      'priceFrom': 150,
      'occupiedTonight': 2,
      'bookings24h': 3,
      'lastBookedAt': '2026-12-04T09:00:00.000Z',
      'rooms': [
        {
          'number': 'R1',
          'type': 'Courtyard Suite',
          'hotelId': 'mikas-city',
          'pricePerNight': 200,
          'capacity': 2,
          'beds': 'king',
          'sizeM2': 40,
          'amenities': ['wifi'],
          'images': ['https://img/r1.jpg'],
          'occupiedTonight': false,
        },
      ],
    };

    test('Hotel.fromJson maydonlarni o\'qiydi', () {
      final hotel = Hotel.fromJson(hotelJson);
      expect(hotel.name, 'Mikas Hotel Tashkent City');
      expect(hotel.stars, 5);
      expect(hotel.bookings24h, 3);
      expect(hotel.occupiedTonight, 2);
      expect(hotel.lastBookedAt, isNotNull);
      expect(hotel.rooms.single.number, 'R1');
      expect(hotel.cover, 'https://img/1.jpg');
    });

    test('tavsif tilга qarab, zaxira inglizcha', () {
      final hotel = Hotel.fromJson(hotelJson);
      expect(hotel.describe('ko'), '현대적');
      expect(hotel.describe('xx'), 'Modern'); // yo'q til -> en
    });

    test('Room.typeKey tarjima kaliti', () {
      final room = Hotel.fromJson(hotelJson).rooms.single;
      expect(room.typeKey, 'courtyard_suite');
    });

    test('Catalog hududlar, turkum, taklif', () {
      final catalog = Catalog([Hotel.fromJson(hotelJson)], const []);
      expect(catalog.regions, ['tashkent']);
      expect(catalog.inCategory('city').length, 1);
      expect(catalog.inCategory('ski'), isEmpty);
      expect(catalog.hotel('mikas-city')!.name, contains('Mikas'));
      expect(catalog.offerFor('R1')!.hotel.id, 'mikas-city');
      expect(catalog.offerFor('ZZ'), isNull);
    });

    test('Restaurant.fromJson', () {
      final r = Restaurant.fromJson({
        'id': 'plov-1',
        'name': 'Mikas Plov House',
        'region': 'tashkent',
        'city': 'tashkent',
        'cuisine': 'uzbek',
        'priceLevel': 2,
        'rating': 8.8,
        'reviews': 420,
        'hotelId': 'mikas-city',
        'address': 'Chilonzor 5',
        'openingHours': '10:00–23:00',
        'image': 'https://img/p.jpg',
        'latitude': 41.3,
        'longitude': 69.2,
      });
      expect(r.cuisine, 'uzbek');
      expect(r.priceLevel, 2);
      expect(r.hotelId, 'mikas-city');
    });

    test('Reservation.phase bosqichlari', () {
      Reservation res(String status, String checkIn, String checkOut) => Reservation(
            id: 'b1', room: 'R1', checkIn: checkIn, checkOut: checkOut, status: status,
            specialRequest: null, version: const {}, guestName: 'A', guestEmail: 'a@b.c',
            guestPhone: null, adults: 2, children: 0, nights: 2, deposit: 240,
          );
      final today = DateTime(2026, 12, 10);
      expect(res('Cancelled', '2026-12-01', '2026-12-03').phase(today), StayPhase.cancelled);
      expect(res('Pending', '2026-12-20', '2026-12-22').phase(today), StayPhase.pending);
      expect(res('Confirmed', '2026-12-20', '2026-12-22').phase(today), StayPhase.upcoming);
      expect(res('Confirmed', '2026-12-09', '2026-12-12').phase(today), StayPhase.inStay);
      expect(res('Confirmed', '2026-12-01', '2026-12-03').phase(today), StayPhase.completed);
    });
  });

  group('API yordamchilari', () {
    test('isoDay nol bilan to\'ldiradi', () {
      expect(isoDay(DateTime(2026, 1, 5)), '2026-01-05');
    });

    test('BookingRequest JSON: bo\'sh telefon tushib qoladi, sana ISO kun', () {
      final json = BookingRequest(
        guestName: 'A', guestEmail: 'a@b.c', room: 'R1',
        checkIn: DateTime(2026, 12, 4), checkOut: DateTime(2026, 12, 6), adults: 2, children: 1,
      ).toJson();
      expect(json['room'], 'R1');
      expect(json.containsKey('guestPhone'), isFalse);
      expect(json['adults'], 2);
      expect(json['checkIn'], '2026-12-04');
    });

    test('idempotency kaliti k- bilan boshlanadi', () {
      expect(newIdempotencyKey().startsWith('k-'), isTrue);
    });

    test('ApiException tarjima kaliti', () {
      expect(const ApiException(409, 'Unavailable', '').messageKey, 'err.Unavailable');
      expect(const ApiException(500, 'Boom', '').messageKey, 'err.server');
      expect(const ApiException(400, 'Boom', '').messageKey, 'err.request');
    });
  });

  group('Tarjimalar (i18n)', () {
    test('har bir kalit 4 tilda', () {
      strings.forEach((key, values) {
        expect(values.length, 4, reason: '$key uchun 4 ta tarjima kerak');
        for (final v in values) {
          expect(v, isNotEmpty, reason: '$key bo\'sh tarjimaga ega');
        }
      });
    });

    test('o\'rinbosarlar almashtiriladi', () {
      expect(translate(AppLang.en, 'unit.nights', {'n': 3}), contains('3'));
    });

    test('noma\'lum kalit o\'zini qaytaradi', () {
      expect(translate(AppLang.uz, 'no.such.key'), 'no.such.key');
    });

    test('AppLang locale va qisqa nomi', () {
      expect(AppLang.ko.locale.languageCode, 'ko');
      expect(AppLang.uz.short, 'UZ');
    });
  });
}

