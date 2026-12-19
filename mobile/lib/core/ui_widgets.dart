import 'package:flutter/material.dart';

import '../main.dart';

/// Shared NOVA editorial UI building blocks.
///
/// Uses only the existing [NovaColors] palette (midnight slate, editorial gold,
/// warm paper, and subtle stone borders) for a cohesive, refined layout.

/// Compact rounded pill badge used instead of tall default Material chips.
class NovaBadge extends StatelessWidget {
  final String label;
  final IconData? icon;
  final bool dark;
  final bool goldTint;

  const NovaBadge({
    super.key,
    required this.label,
    this.icon,
    this.dark = false,
    this.goldTint = false,
  });

  @override
  Widget build(BuildContext context) {
    final Color bg;
    final Color fg;
    final Color borderColor;

    if (dark) {
      bg = NovaColors.slate;
      fg = NovaColors.gold;
      borderColor = NovaColors.slate;
    } else if (goldTint) {
      bg = NovaColors.gold.withValues(alpha: 0.14);
      fg = NovaColors.slate;
      borderColor = NovaColors.gold.withValues(alpha: 0.5);
    } else {
      bg = NovaColors.paper;
      fg = NovaColors.slate.withValues(alpha: 0.85);
      borderColor = NovaColors.border;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: borderColor, width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: fg),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: fg,
                fontSize: 11,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.2,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Sleek offline banner styled with the NOVA slate/gold palette.
class NovaOfflineBanner extends StatelessWidget {
  const NovaOfflineBanner({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: NovaColors.gold.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: NovaColors.gold.withValues(alpha: 0.6)),
      ),
      child: const Row(
        children: [
          Icon(Icons.wifi_off_rounded, size: 18, color: NovaColors.slate),
          SizedBox(width: 10),
          Expanded(
            child: Text(
              'Offline - showing saved data',
              style: TextStyle(
                color: NovaColors.slate,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Rounded, border-softened search field for feeds.
class NovaSearchBar extends StatelessWidget {
  final TextEditingController controller;
  final String hintText;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;

  const NovaSearchBar({
    super.key,
    required this.controller,
    required this.hintText,
    required this.onChanged,
    required this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: controller,
      builder: (context, value, _) {
        return TextField(
          controller: controller,
          onChanged: onChanged,
          textInputAction: TextInputAction.search,
          style: const TextStyle(fontSize: 14, color: NovaColors.slate),
          decoration: InputDecoration(
            hintText: hintText,
            hintStyle:
                TextStyle(color: NovaColors.slate.withValues(alpha: 0.45)),
            prefixIcon: Icon(
              Icons.search_rounded,
              color: NovaColors.slate.withValues(alpha: 0.6),
              size: 20,
            ),
            suffixIcon: value.text.isNotEmpty
                ? IconButton(
                    tooltip: 'Clear search',
                    icon: const Icon(Icons.close_rounded, size: 18),
                    onPressed: onClear,
                  )
                : null,
            filled: true,
            fillColor: Colors.white,
            isDense: true,
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: NovaColors.border),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: NovaColors.border),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: NovaColors.gold, width: 1.5),
            ),
          ),
        );
      },
    );
  }
}

/// Centered empty / error state with circular icon, heading, message, and optional retry.
class NovaEmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? message;
  final VoidCallback? onRetry;

  const NovaEmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.message,
    this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 68,
              height: 68,
              decoration: BoxDecoration(
                color: NovaColors.slate.withValues(alpha: 0.06),
                shape: BoxShape.circle,
                border: Border.all(color: NovaColors.border),
              ),
              child: Icon(icon, size: 30, color: NovaColors.slate),
            ),
            const SizedBox(height: 16),
            Text(
              title,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: NovaColors.slate,
                    fontWeight: FontWeight.bold,
                  ),
            ),
            if (message != null && message!.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                message!,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: NovaColors.slate.withValues(alpha: 0.65),
                  fontSize: 13.5,
                ),
              ),
            ],
            if (onRetry != null) ...[
              const SizedBox(height: 18),
              FilledButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: const Text('Retry'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Small dark-slate hero banner used at the top of key screens.
class NovaHeroBanner extends StatelessWidget {
  final String eyebrow;
  final String title;
  final String subtitle;
  final Widget? trailing;

  const NovaHeroBanner({
    super.key,
    required this.eyebrow,
    required this.title,
    required this.subtitle,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: NovaColors.slate,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: NovaColors.gold.withValues(alpha: 0.35)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  eyebrow.toUpperCase(),
                  style: const TextStyle(
                    color: NovaColors.gold,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.4,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 19,
                    fontWeight: FontWeight.bold,
                    height: 1.2,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.72),
                    fontSize: 12.5,
                  ),
                ),
              ],
            ),
          ),
          if (trailing != null) ...[
            const SizedBox(width: 12),
            trailing!,
          ],
        ],
      ),
    );
  }
}

/// Estimates reading time in minutes from article body text.
String estimateReadTime(String text) {
  final words = text.trim().isEmpty
      ? 0
      : text.trim().split(RegExp(r'\s+')).length;
  final minutes = (words / 180).ceil().clamp(1, 99);
  return '$minutes min read';
}

/// Formats an ISO-8601 date string as human-friendly text, e.g. `Sat, 20 Dec · 4:00 PM`.
String formatHumanDate(String? iso) {
  if (iso == null || iso.isEmpty) return '';
  final dt = DateTime.tryParse(iso)?.toLocal();
  if (dt == null) return iso;
  const weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  const months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];
  final hour24 = dt.hour;
  final period = hour24 >= 12 ? 'PM' : 'AM';
  final hour12 = hour24 % 12 == 0 ? 12 : hour24 % 12;
  final min = dt.minute.toString().padLeft(2, '0');
  return '${weekdays[dt.weekday - 1]}, ${dt.day} ${months[dt.month - 1]} · $hour12:$min $period';
}
