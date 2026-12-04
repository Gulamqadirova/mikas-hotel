import 'package:flutter/material.dart';
import 'package:hotel_app/core/search_query.dart';
import 'package:hotel_app/core/settings.dart';
import 'package:hotel_app/core/theme.dart';
import 'package:hotel_app/l10n/l10n.dart';
import 'package:hotel_app/widgets/common.dart';

/// Qidiruv paneli: hudud, sanalar, mehmonlar va "Qidirish".
class SearchPanel extends StatefulWidget {
  final SearchQuery initial;
  final List<String> regions;
  final ValueChanged<SearchQuery> onSearch;
  final String? buttonLabelKey;

  const SearchPanel({
    super.key,
    required this.initial,
    required this.regions,
    required this.onSearch,
    this.buttonLabelKey,
  });

  @override
  State<SearchPanel> createState() => _SearchPanelState();
}

class _SearchPanelState extends State<SearchPanel> {
  late SearchQuery _query = widget.initial;

  @override
  void didUpdateWidget(SearchPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initial != widget.initial) _query = widget.initial;
  }

  Future<void> _pickDates() async {
    final picked = await pickStay(context, _query.checkIn, _query.checkOut);
    if (picked != null) {
      setState(() => _query = _query.copyWith(checkIn: picked.start, checkOut: picked.end));
    }
  }

  Future<void> _pickGuests() async {
    final picked = await pickGuests(context, _query.adults, _query.children);
    if (picked != null) {
      setState(() => _query = _query.copyWith(adults: picked.$1, children: picked.$2));
    }
  }

  @override
  Widget build(BuildContext context) {
    final region = _Field(
      icon: Icons.location_on_outlined,
      label: context.t('search.where'),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String?>(
          value: _query.region,
          isExpanded: true,
          isDense: true,
          dropdownColor: context.colors.surfaceHigh,
          hint: Text(context.t('search.allRegions'), overflow: TextOverflow.ellipsis),
          style: TextStyle(fontWeight: FontWeight.w600, color: context.colors.text, fontSize: 15),
          items: [
            DropdownMenuItem<String?>(value: null, child: Text(context.t('search.allRegions'))),
            for (final region in widget.regions)
              DropdownMenuItem<String?>(value: region, child: Text(context.region(region))),
          ],
          onChanged: (value) => setState(() =>
              _query = value == null ? _query.copyWith(clearRegion: true) : _query.copyWith(region: value)),
        ),
      ),
    );
    final dates = _Field(
      icon: Icons.calendar_month_outlined,
      label: context.nights(_query.nights),
      onTap: _pickDates,
      child: Text('${context.shortDate(_query.checkIn)} — ${context.shortDate(_query.checkOut)}',
          style: const TextStyle(fontWeight: FontWeight.w600), overflow: TextOverflow.ellipsis),
    );
    final guests = _Field(
      icon: Icons.people_alt_outlined,
      label: context.t('search.guests'),
      onTap: _pickGuests,
      child: Text(context.guests(_query.adults, _query.children),
          style: const TextStyle(fontWeight: FontWeight.w600), overflow: TextOverflow.ellipsis),
    );
    final button = PrimaryButton(
      label: context.t(widget.buttonLabelKey ?? 'search.go'),
      icon: Icons.search_rounded,
      expand: true,
      onPressed: () => widget.onSearch(_query),
    );
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(gradient: Brand.accent, borderRadius: BorderRadius.circular(18)),
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(color: context.colors.surface, borderRadius: BorderRadius.circular(15)),
        child: isWide(context)
            ? Row(children: [
                Expanded(flex: 3, child: region),
                const SizedBox(width: 10),
                Expanded(flex: 3, child: dates),
                const SizedBox(width: 10),
                Expanded(flex: 3, child: guests),
                const SizedBox(width: 10),
                SizedBox(width: 160, child: button),
              ])
            : Column(children: [
                region,
                const SizedBox(height: 10),
                dates,
                const SizedBox(height: 10),
                guests,
                const SizedBox(height: 12),
                button,
              ]),
      ),
    );
  }
}

class _Field extends StatelessWidget {
  final IconData icon;
  final String label;
  final Widget child;
  final VoidCallback? onTap;

  const _Field({required this.icon, required this.label, required this.child, this.onTap});

  @override
  Widget build(BuildContext context) => Material(
        color: context.colors.surfaceHigh,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 62),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: context.colors.line),
            ),
            child: Row(children: [
              Icon(icon, color: context.colors.accentText),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label, style: TextStyle(color: context.colors.muted, fontSize: 12)),
                    const SizedBox(height: 2),
                    child,
                  ],
                ),
              ),
            ]),
          ),
        ),
      );
}

/// Turish sanalarini tanlash (kamida 1 tun, ko'pi bilan 30).
Future<DateTimeRange?> pickStay(BuildContext context, DateTime checkIn, DateTime checkOut) async {
  final today = DateTime.now();
  final first = DateTime(today.year, today.month, today.day);
  final picked = await showDateRangePicker(
    context: context,
    firstDate: first,
    lastDate: first.add(const Duration(days: 365 * 2)),
    initialDateRange: DateTimeRange(start: checkIn, end: checkOut),
    helpText: context.t('search.datesHelp'),
    saveText: context.t('common.done'),
    cancelText: context.t('common.cancel'),
    locale: context.lang.locale,
  );
  if (picked == null) return null;
  final nights = nightsBetween(picked.start, picked.end);
  if (nights < 1) return DateTimeRange(start: picked.start, end: picked.start.add(const Duration(days: 1)));
  if (nights > 30) return DateTimeRange(start: picked.start, end: picked.start.add(const Duration(days: 30)));
  return picked;
}

/// Kattalar va bolalar sonini tanlash.
Future<(int, int)?> pickGuests(BuildContext context, int adults, int children) =>
    showDialog<(int, int)>(
      context: context,
      builder: (context) {
        var a = adults, c = children;
        return StatefulBuilder(
          builder: (context, setState) => AlertDialog(
            title: Text(context.t('search.guests')),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _Stepper(
                    label: context.t('search.adults'),
                    hint: context.t('search.adultsHint'),
                    value: a,
                    min: 1,
                    max: 8,
                    onChanged: (v) => setState(() => a = v)),
                const SizedBox(height: 12),
                _Stepper(
                    label: context.t('search.children'),
                    hint: context.t('search.childrenHint'),
                    value: c,
                    min: 0,
                    max: 4,
                    onChanged: (v) => setState(() => c = v)),
              ],
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(context), child: Text(context.t('common.cancel'))),
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: Brand.red, foregroundColor: Colors.white),
                onPressed: () => Navigator.pop(context, (a, c)),
                child: Text(context.t('common.done')),
              ),
            ],
          ),
        );
      },
    );

class _Stepper extends StatelessWidget {
  final String label;
  final String hint;
  final int value;
  final int min;
  final int max;
  final ValueChanged<int> onChanged;

  const _Stepper({
    required this.label,
    required this.hint,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) => Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
                Text(hint, style: TextStyle(color: context.colors.muted, fontSize: 12)),
              ],
            ),
          ),
          IconButton.outlined(onPressed: value > min ? () => onChanged(value - 1) : null, icon: const Icon(Icons.remove)),
          SizedBox(
            width: 36,
            child: Text('$value',
                textAlign: TextAlign.center, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
          ),
          IconButton.outlined(onPressed: value < max ? () => onChanged(value + 1) : null, icon: const Icon(Icons.add)),
        ],
      );
}
