// lib/shared/theme/layout_spec.dart
//
// LAYOUT SPECIFICATION — precise rules for every screen size.
//
// This file is the authoritative source for all spacing, breakpoints,
// and typography scale decisions. UI files import this instead of
// hardcoding values.
//
// ─────────────────────────────────────────────────────────────────────────────
// DASHBOARD LAYOUT (exact structure)
// ─────────────────────────────────────────────────────────────────────────────
//
//  SafeArea
//    │
//    └── ListView (padding: 16 all sides)
//          │
//          ├── [A] Header row                     height: auto (~40px)
//          │     left:  app name + month label
//          │     right: logo/avatar icon (40×40)
//          │     spacing below: 16px
//          │
//          ├── [B] Balance card                   height: 152px (fixed)
//          │     padding: 24px all sides
//          │     content:
//          │       row 1: icon + "Total Balance" label   font: label 11px
//          │       row 2: balance amount                 font: displayLarge 32px bold
//          │       gap: 16px
//          │       row 3: income stat | divider | expense stat
//          │     spacing below: 16px
//          │
//          ├── [C] Stat row                       height: 76px (fixed)
//          │     two cards side by side, gap: 8px
//          │     each card padding: 14px
//          │     content:
//          │       label row: icon(14px) + label text   font: label 11px
//          │       amount: AmountDisplay                font: amountSmall 16px
//          │     spacing below: 16px
//          │
//          ├── [D] Ring chart card                height: auto (~200px)
//          │     padding: 16px
//          │     content: chart(130×130) + legend column
//          │     chart center space: 36px radius
//          │     chart section spacing: 2px
//          │     legend: max 5 rows, 3px vertical gap each row
//          │     spacing below: 16px
//          │
//          ├── [E] Section header                 height: 36px
//          │     "Recent transactions" + "See all" button
//          │
//          └── [F] Transaction tiles              height: 68px each
//                max 5 shown on dashboard
//                spacing below last tile: 80px (FAB clearance)
//
// ─────────────────────────────────────────────────────────────────────────────
// TYPOGRAPHY SCALE (exact pixel values per context)
// ─────────────────────────────────────────────────────────────────────────────
//
//  Balance card — total balance number:   32px, w700, letter-spacing: -0.5
//  Balance card — stat amounts:           16px, w600, tabular figures
//  Balance card — stat labels:            11px, w500, letter-spacing: 0.5
//  Stat card — amount:                    16px, w600, colored
//  Stat card — label:                     11px, w500
//  Section header:                        14px, w600, textSecondary
//  Transaction tile — category+notes:     13px, w400
//  Transaction tile — amount:             16px, w600, colored
//  Transaction tile — date/time:          12px, w400, textSecondary
//  Ring chart legend — category name:     12px, w400
//  Ring chart legend — percentage:        11px, w500
//
// ─────────────────────────────────────────────────────────────────────────────
// RESPONSIVE BREAKPOINTS
// ─────────────────────────────────────────────────────────────────────────────
//
//  SMALL phone:   width < 360px
//    - Balance card height: 140px (compress stat row)
//    - Ring chart: hidden (chart is replaced by a simple 3-row stat list)
//    - Transaction tiles: compact mode (no notes line, 56px height)
//    - FAB: standard bottom-right
//
//  STANDARD phone: 360px ≤ width < 600px  (default, most Android devices)
//    - Full layout as specified above
//    - No changes
//
//  LARGE phone:   600px ≤ width < 840px
//    - Ring chart + legend expand to full card width
//    - Stat row cards increase padding to 18px
//    - Transaction tiles: show notes line if present
//
//  TABLET:        width ≥ 840px
//    - Two-column layout: left column (400px) = balance + stats + chart
//    - Right column (remaining) = transaction list (full height scroll)
//    - Both columns scroll independently
//    - FAB stays bottom-right of right column
//    - Navigation bar switches to NavigationRail (left side)

import 'package:flutter/material.dart';

class LayoutSpec {
  LayoutSpec._();

  // ── Breakpoints ───────────────────────────────────────────────────────────

  static const double kSmall    = 360.0;
  static const double kStandard = 600.0;
  static const double kLarge    = 840.0;

  static ScreenSize sizeOf(BuildContext context) {
    final w = MediaQuery.of(context).size.width;
    if (w < kSmall)    return ScreenSize.small;
    if (w < kStandard) return ScreenSize.standard;
    if (w < kLarge)    return ScreenSize.large;
    return ScreenSize.tablet;
  }

  // ── Dashboard dimensions ──────────────────────────────────────────────────

  /// Balance card height by screen size.
  static double balanceCardHeight(ScreenSize size) => switch (size) {
    ScreenSize.small    => 140.0,
    ScreenSize.standard => 152.0,
    ScreenSize.large    => 152.0,
    ScreenSize.tablet   => 160.0,
  };

  /// Stat row card height.
  static const double statCardHeight = 76.0;

  /// Whether to show the ring chart.
  static bool showRingChart(ScreenSize size) => size != ScreenSize.small;

  /// Whether to use a two-column layout.
  static bool isTwoColumn(ScreenSize size) => size == ScreenSize.tablet;

  /// Left column width on tablet.
  static const double tabletLeftColumnWidth = 400.0;

  // ── Padding rules ─────────────────────────────────────────────────────────

  /// Outer screen padding.
  static EdgeInsets screenPadding(ScreenSize size) => switch (size) {
    ScreenSize.small    => const EdgeInsets.all(12),
    ScreenSize.standard => const EdgeInsets.all(16),
    ScreenSize.large    => const EdgeInsets.all(20),
    ScreenSize.tablet   => const EdgeInsets.all(24),
  };

  /// Card internal padding.
  static EdgeInsets cardPadding(ScreenSize size) => switch (size) {
    ScreenSize.small    => const EdgeInsets.all(12),
    ScreenSize.standard => const EdgeInsets.all(16),
    ScreenSize.large    => const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
    ScreenSize.tablet   => const EdgeInsets.all(20),
  };

  // ── Ring chart dimensions ─────────────────────────────────────────────────

  static double ringChartSize(ScreenSize size) => switch (size) {
    ScreenSize.small    => 0,    // hidden
    ScreenSize.standard => 130,
    ScreenSize.large    => 160,
    ScreenSize.tablet   => 180,
  };

  static double ringChartCenterRadius(ScreenSize size) => switch (size) {
    ScreenSize.small    => 0,
    ScreenSize.standard => 36,
    ScreenSize.large    => 44,
    ScreenSize.tablet   => 50,
  };

  // ── Transaction tile height ───────────────────────────────────────────────

  static double tileHeight(ScreenSize size) => switch (size) {
    ScreenSize.small    => 56.0,  // compact — no notes line
    ScreenSize.standard => 68.0,
    ScreenSize.large    => 72.0,
    ScreenSize.tablet   => 72.0,
  };

  // ── Typography adjustments ────────────────────────────────────────────────

  /// Scale factor applied to display amount font sizes.
  static double fontScale(ScreenSize size) => switch (size) {
    ScreenSize.small    => 0.88,
    ScreenSize.standard => 1.00,
    ScreenSize.large    => 1.05,
    ScreenSize.tablet   => 1.10,
  };
}

enum ScreenSize { small, standard, large, tablet }

// ─────────────────────────────────────────────────────────────────────────────
// RESPONSIVE BUILDER WIDGET
// ─────────────────────────────────────────────────────────────────────────────

/// Wraps a child that needs to adapt to screen size.
/// Usage:
///   ResponsiveBuilder(
///     builder: (context, size) => size == ScreenSize.tablet
///       ? TwoColumnLayout(...)
///       : SingleColumnLayout(...),
///   )
class ResponsiveBuilder extends StatelessWidget {
  const ResponsiveBuilder({super.key, required this.builder});

  final Widget Function(BuildContext context, ScreenSize size) builder;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (ctx, constraints) {
        final size = LayoutSpec.sizeOf(ctx);
        return builder(ctx, size);
      },
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// RESPONSIVE DASHBOARD WRAPPER
// ─────────────────────────────────────────────────────────────────────────────

/// Wraps the dashboard screen. On tablet, creates a two-column layout.
/// On phone, returns the single-column body directly.
class ResponsiveDashboardWrapper extends StatelessWidget {
  const ResponsiveDashboardWrapper({
    super.key,
    required this.leftBody,
    required this.rightBody,
  });

  final Widget leftBody;
  final Widget rightBody;

  @override
  Widget build(BuildContext context) {
    return ResponsiveBuilder(
      builder: (ctx, size) {
        if (size == ScreenSize.tablet) {
          return Row(
            children: [
              SizedBox(
                width: LayoutSpec.tabletLeftColumnWidth,
                child: leftBody,
              ),
              const VerticalDivider(width: 1, thickness: 0.5),
              Expanded(child: rightBody),
            ],
          );
        }
        // Phone: single column, leftBody is the entire screen
        return leftBody;
      },
    );
  }
}
