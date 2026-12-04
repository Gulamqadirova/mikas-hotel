import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hotel_app/core/api.dart';
import 'package:hotel_app/core/app_scope.dart';
import 'package:hotel_app/core/models.dart';
import 'package:hotel_app/core/payment_card.dart';
import 'package:hotel_app/core/search_query.dart';
import 'package:hotel_app/core/theme.dart';
import 'package:hotel_app/l10n/l10n.dart';
import 'package:hotel_app/screens/confirmation_screen.dart';
import 'package:hotel_app/widgets/common.dart';
import 'package:hotel_app/widgets/page.dart';

/// Bronni rasmiylashtirish: mehmon ma'lumotlari, karta va xulosa.
class CheckoutScreen extends StatefulWidget {
  final Offer offer;
  final SearchQuery query;

  const CheckoutScreen({super.key, required this.offer, required this.query});

  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  final _form = GlobalKey<FormState>();
  final _firstName = TextEditingController();
  final _lastName = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController(text: '+998 ');
  final _request = TextEditingController();
  final _cardNumber = TextEditingController();
  final _cardHolder = TextEditingController();
  final _expiry = TextEditingController();
  final _cvc = TextEditingController();
  String _arrival = 'unknown';
  bool _agreed = false;
  bool _busy = false;
  String? _error;
  final String _idempotencyKey = newIdempotencyKey();

  static const _arrivals = ['unknown', '12:00–14:00', '14:00–16:00', '16:00–18:00', '18:00–20:00', '20:00–24:00', 'night'];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_email.text.isEmpty) _email.text = context.settings.lastEmail;
  }

  @override
  void dispose() {
    for (final c in [_firstName, _lastName, _email, _phone, _request, _cardNumber, _cardHolder, _expiry, _cvc]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _req(String? v) => (v == null || v.trim().isEmpty) ? context.t('err.required') : null;

  String? _validateEmail(String? v) =>
      RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(v?.trim() ?? '') ? null : context.t('err.emailBad');

  String? _validatePhone(String? v) {
    final digits = digitsOnly(v ?? '');
    return digits.length >= 9 && digits.length <= 15 ? null : context.t('err.phoneBad');
  }

  String? _tr(String? key) => key == null ? null : context.t(key);

  String _arrivalLabel(String value) => switch (value) {
        'unknown' => context.t('checkout.arrival.unknown'),
        'night' => context.t('checkout.arrival.night'),
        _ => value,
      };

  Future<void> _submit() async {
    setState(() => _error = null);
    if (!_form.currentState!.validate()) {
      setState(() => _error = context.t('checkout.fixErrors'));
      return;
    }
    if (!_agreed) {
      setState(() => _error = context.t('checkout.mustAgree'));
      return;
    }
    setState(() => _busy = true);
    final scope = AppScope.of(context);
    final email = _email.text.trim().toLowerCase();
    final parts = [
      if (_request.text.trim().isNotEmpty) _request.text.trim(),
      if (_arrival != 'unknown') 'Arrival: ${_arrivalLabel(_arrival)}',
    ];
    final special = parts.join('. ');
    try {
      final id = await scope.api.book(
        BookingRequest(
          guestName: '${_firstName.text.trim()} ${_lastName.text.trim()}',
          guestEmail: email,
          guestPhone: _phone.text.trim(),
          room: widget.offer.room.number,
          checkIn: widget.query.checkIn,
          checkOut: widget.query.checkOut,
          adults: widget.query.adults,
          children: widget.query.children,
        ),
        idempotencyKey: _idempotencyKey,
      );
      scope.settings.lastEmail = email;
      var requestSaved = true;
      if (special.isNotEmpty) {
        try {
          await scope.api.editSpecialRequest(id, special.length > 200 ? special.substring(0, 200) : special, const {});
        } on ApiException {
          requestSaved = false;
        }
      }
      if (!mounted) return;
      await Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute<void>(
          builder: (_) => ConfirmationScreen(
            reservationId: id,
            offer: widget.offer,
            query: widget.query,
            guestName: _firstName.text.trim(),
            email: email,
            cardLabel: '${brandOf(_cardNumber.text).label} •••• ${last4(_cardNumber.text)}',
            specialRequestSaved: requestSaved,
          ),
        ),
        (route) => route.isFirst,
      );
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = context.t(error.messageKey));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _section(String number, String title, List<Widget> children) => Card(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(children: [
                Container(
                  width: 30,
                  height: 30,
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(gradient: Brand.accent, shape: BoxShape.circle),
                  child: Text(number, style: const TextStyle(fontWeight: FontWeight.w800, color: Colors.white)),
                ),
                const SizedBox(width: 12),
                Text(title, style: Theme.of(context).textTheme.titleLarge),
              ]),
              const SizedBox(height: 18),
              ...children,
            ],
          ),
        ),
      );

  Widget _pair(Widget a, Widget b) => isWide(context)
      ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: a),
          const SizedBox(width: 14),
          Expanded(child: b),
        ])
      : Column(children: [a, const SizedBox(height: 14), b]);

  @override
  Widget build(BuildContext context) {
    final offer = widget.offer;
    final query = widget.query;
    final price = PriceBreakdown(offer.room.pricePerNight, query.nights);
    final brand = brandOf(_cardNumber.text);

    final guest = _section('1', context.t('checkout.guest'), [
      _pair(
        TextFormField(
          controller: _firstName,
          textCapitalization: TextCapitalization.words,
          decoration: InputDecoration(labelText: '${context.t('checkout.firstName')} *'),
          validator: _req,
        ),
        TextFormField(
          controller: _lastName,
          textCapitalization: TextCapitalization.words,
          decoration: InputDecoration(labelText: '${context.t('checkout.lastName')} *'),
          validator: _req,
        ),
      ),
      const SizedBox(height: 14),
      _pair(
        TextFormField(
          controller: _email,
          keyboardType: TextInputType.emailAddress,
          decoration: InputDecoration(labelText: '${context.t('checkout.email')} *', helperText: context.t('checkout.emailHelp')),
          validator: _validateEmail,
        ),
        TextFormField(
          controller: _phone,
          keyboardType: TextInputType.phone,
          decoration: InputDecoration(labelText: '${context.t('checkout.phone')} *', helperText: context.t('checkout.phoneHelp')),
          validator: _validatePhone,
        ),
      ),
      const SizedBox(height: 14),
      DropdownButtonFormField<String>(
        initialValue: _arrival,
        dropdownColor: context.colors.surfaceHigh,
        isExpanded: true,
        decoration: InputDecoration(labelText: context.t('checkout.arrival')),
        items: [for (final a in _arrivals) DropdownMenuItem(value: a, child: Text(_arrivalLabel(a)))],
        onChanged: (value) => setState(() => _arrival = value ?? _arrival),
      ),
      const SizedBox(height: 14),
      TextFormField(
        controller: _request,
        maxLines: 3,
        maxLength: 150,
        decoration: InputDecoration(labelText: context.t('checkout.request'), hintText: context.t('checkout.requestHint')),
      ),
    ]);

    final payment = _section('2', context.t('checkout.payment'), [
      Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Brand.red.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Brand.red.withValues(alpha: 0.4)),
        ),
        child: Row(children: [
          Icon(Icons.shield_outlined, color: context.colors.accentText),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              context.t('checkout.depositNote',
                  {'deposit': context.money(price.deposit), 'rest': context.money(price.payAtHotel)}),
              style: const TextStyle(height: 1.4),
            ),
          ),
        ]),
      ),
      const SizedBox(height: 16),
      TextFormField(
        controller: _cardNumber,
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(19), _CardNumberFormatter()],
        onChanged: (_) => setState(() {}),
        decoration: InputDecoration(
          labelText: '${context.t('checkout.cardNumber')} *',
          hintText: '0000 0000 0000 0000',
          prefixIcon: const Icon(Icons.credit_card_rounded),
          suffixIcon: brand == CardBrand.unknown
              ? null
              : Padding(
                  padding: const EdgeInsets.only(right: 14),
                  child: Center(
                      widthFactor: 1,
                      child: Text(brand.label, style: const TextStyle(fontWeight: FontWeight.w800, color: Brand.gold)))),
        ),
        validator: (v) => _tr(validateCardNumber(v)),
      ),
      const SizedBox(height: 14),
      TextFormField(
        controller: _cardHolder,
        textCapitalization: TextCapitalization.characters,
        decoration: InputDecoration(labelText: '${context.t('checkout.cardHolder')} *', hintText: context.t('checkout.cardHolderHint')),
        validator: _req,
      ),
      const SizedBox(height: 14),
      _pair(
        TextFormField(
          controller: _expiry,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(4), _ExpiryFormatter()],
          decoration: InputDecoration(labelText: '${context.t('checkout.expiry')} *', hintText: 'MM/YY'),
          validator: (v) => _tr(validateExpiry(v)),
        ),
        TextFormField(
          controller: _cvc,
          keyboardType: TextInputType.number,
          obscureText: true,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(4)],
          decoration: InputDecoration(labelText: '${context.t('checkout.cvc')} *', hintText: '•••'),
          validator: (v) => _tr(validateCvc(v)),
        ),
      ),
      const SizedBox(height: 12),
      Row(children: [
        const Icon(Icons.lock_rounded, size: 16, color: Brand.success),
        const SizedBox(width: 8),
        Expanded(child: Text(context.t('checkout.cardSafe'), style: TextStyle(color: context.colors.muted, fontSize: 12))),
      ]),
    ]);

    final terms = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CheckboxListTile(
          value: _agreed,
          onChanged: (value) => setState(() => _agreed = value ?? false),
          controlAffinity: ListTileControlAffinity.leading,
          contentPadding: EdgeInsets.zero,
          title: Text(context.t('checkout.agree'), style: const TextStyle(fontSize: 14)),
        ),
        if (_error != null)
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.error.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Theme.of(context).colorScheme.error.withValues(alpha: 0.5)),
            ),
            child: Row(children: [
              Icon(Icons.error_outline_rounded, color: Theme.of(context).colorScheme.error),
              const SizedBox(width: 10),
              Expanded(child: Text(_error!)),
            ]),
          ),
        PrimaryButton(
          label: context.t('checkout.pay', {'deposit': context.money(price.deposit)}),
          icon: Icons.lock_outline_rounded,
          busy: _busy,
          expand: true,
          onPressed: _submit,
        ),
      ],
    );

    final summary = Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          NetImage(offer.image, height: 170),
          Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Stars(offer.hotel.stars, size: 14),
                const SizedBox(height: 4),
                Text(offer.hotel.name, style: Theme.of(context).textTheme.titleMedium),
                Text(context.roomType(offer.room.typeKey), style: TextStyle(color: context.colors.muted)),
                const Divider(height: 28),
                _SummaryRow(context.t('hotel.checkIn'), '${context.longDate(query.checkIn)}, ${offer.hotel.checkInTime}'),
                _SummaryRow(context.t('hotel.checkOut'), '${context.longDate(query.checkOut)}, ${offer.hotel.checkOutTime}'),
                _SummaryRow(context.t('details.duration'), context.nights(query.nights)),
                _SummaryRow(context.t('search.guests'), context.guests(query.adults, query.children)),
                const Divider(height: 28),
                PriceLine(context.t('price.line', {'price': context.money(offer.room.pricePerNight), 'nights': context.nights(query.nights)}),
                    context.money(price.total)),
                const SizedBox(height: 6),
                PriceLine(context.t('price.payNow'), context.money(price.deposit), highlight: true),
                const SizedBox(height: 6),
                PriceLine(context.t('price.payHotel'), context.money(price.payAtHotel)),
                const Divider(height: 28),
                PriceLine(context.t('price.total'), context.money(price.total), bold: true),
              ],
            ),
          ),
        ],
      ),
    );

    final formColumn =
        Form(key: _form, child: Column(children: [guest, const SizedBox(height: 18), payment, const SizedBox(height: 18), terms]));

    return PageFrame(children: [
      const SizedBox(height: 28),
      ContentWidth(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(context.t('checkout.title'), style: Theme.of(context).textTheme.headlineMedium),
          const SizedBox(height: 6),
          Text(context.t('checkout.subtitle'), style: TextStyle(color: context.colors.muted)),
          const SizedBox(height: 24),
          if (isWide(context))
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: formColumn),
              const SizedBox(width: 28),
              SizedBox(width: 380, child: summary),
            ])
          else
            Column(children: [summary, const SizedBox(height: 20), formColumn]),
        ]),
      ),
    ]);
  }
}

class _SummaryRow extends StatelessWidget {
  final String label;
  final String value;

  const _SummaryRow(this.label, this.value);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(width: 90, child: Text(label, style: TextStyle(color: context.colors.muted))),
          Expanded(child: Text(value, style: const TextStyle(fontWeight: FontWeight.w600))),
        ]),
      );
}

class _CardNumberFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final grouped = groupCardNumber(newValue.text);
    return TextEditingValue(text: grouped, selection: TextSelection.collapsed(offset: grouped.length));
  }
}

class _ExpiryFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final digits = digitsOnly(newValue.text);
    final text = digits.length <= 2 ? digits : '${digits.substring(0, 2)}/${digits.substring(2)}';
    return TextEditingValue(text: text, selection: TextSelection.collapsed(offset: text.length));
  }
}
