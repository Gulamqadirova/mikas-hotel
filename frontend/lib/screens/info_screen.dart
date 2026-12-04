import 'package:flutter/material.dart';
import 'package:hotel_app/core/theme.dart';
import 'package:hotel_app/l10n/l10n.dart';
import 'package:hotel_app/widgets/common.dart';
import 'package:hotel_app/widgets/page.dart';

/// Oddiy ma'lumot sahifasi (biz haqimizda, yordam, qoidalar, maxfiylik).
class InfoScreen extends StatelessWidget {
  final String topic;

  const InfoScreen({super.key, required this.topic});

  @override
  Widget build(BuildContext context) => PageFrame(children: [
        const SizedBox(height: 32),
        ContentWidth(
          maxWidth: 760,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(context.t('info.$topic.title'), style: Theme.of(context).textTheme.headlineMedium),
              const SizedBox(height: 16),
              Text(context.t('info.$topic.body'), style: const TextStyle(fontSize: 16, height: 1.7)),
              const SizedBox(height: 24),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Brand.gold.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Brand.gold.withValues(alpha: 0.4)),
                ),
                child: Row(children: [
                  const Icon(Icons.info_outline_rounded, color: Brand.gold),
                  const SizedBox(width: 12),
                  Expanded(child: Text(context.t('info.demoNote'))),
                ]),
              ),
            ],
          ),
        ),
      ]);
}
