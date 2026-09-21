import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../l10n/l10n.dart';
import '../models/pr.dart';
import '../state/fit_state.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import 'celebration.dart';

const _prConfetti = [
  Color(0xFFFFC93C),
  Color(0xFFFF8A3D),
  Color(0xFFFF4D6D),
  Color(0xFF4CC3FF),
  Color(0xFFF4F6FA),
];

/// A short, loud "new record" card that drops in from the top, throws
/// confetti and gets out of the way on its own (or on tap).
void showPrPopup(BuildContext context, PrEvent pr) {
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  if (overlay == null) return;
  final themes = InheritedTheme.capture(from: context, to: overlay.context);
  late final OverlayEntry entry;
  entry = OverlayEntry(
    builder: (_) => themes.wrap(PrPopup(pr: pr, onDone: () => entry.remove())),
  );
  overlay.insert(entry);
  celebrate(context, colors: _prConfetti);
}

class PrPopup extends StatefulWidget {
  const PrPopup({super.key, required this.pr, required this.onDone});

  final PrEvent pr;
  final VoidCallback onDone;

  static const stay = Duration(milliseconds: 3600);

  @override
  State<PrPopup> createState() => _PrPopupState();
}

class _PrPopupState extends State<PrPopup> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 620),
    reverseDuration: const Duration(milliseconds: 260),
  );
  late final Animation<double> _drop = CurvedAnimation(
    parent: _c,
    curve: const Cubic(0.2, 1.4, 0.4, 1),
    reverseCurve: Curves.easeInCubic,
  );
  late final Animation<double> _fade = CurvedAnimation(parent: _c, curve: Curves.easeOut);
  Timer? _leave;
  bool _closing = false;

  @override
  void initState() {
    super.initState();
    _c.forward();
    _leave = Timer(PrPopup.stay, _close);
  }

  Future<void> _close() async {
    if (_closing) return;
    _closing = true;
    _leave?.cancel();
    if (mounted) await _c.reverse();
    widget.onDone();
  }

  @override
  void dispose() {
    _leave?.cancel();
    _c.dispose();
    super.dispose();
  }

  String get _title => switch (widget.pr.kind) {
        PrKind.weight => t.prKindWeight,
        PrKind.oneRm => t.prKindOneRm,
        PrKind.reps => t.prKindReps,
        PrKind.volume => t.prKindVolume,
      };

  String get _line {
    final pr = widget.pr;
    final id = pr.exerciseId;
    return switch (pr.kind) {
      PrKind.weight => '${fit.weightLabelFor(id, pr.weightKg)} × ${pr.reps}',
      PrKind.oneRm => '${fit.weightLabelFor(id, pr.weightKg)} × ${pr.reps} · '
          '${t.oneRmEst(fit.weightLabelFor(id, pr.value))}',
      PrKind.reps => '${pr.reps} × ${fit.weightLabelFor(id, pr.weightKg)}',
      PrKind.volume => fit.weightLabelFor(id, pr.value),
    };
  }

  String get _before {
    final pr = widget.pr;
    if (pr.previous <= 0) return '';
    final was = switch (pr.kind) {
      PrKind.reps => '${pr.previous.round()}',
      _ => fit.weightLabelFor(pr.exerciseId, pr.previous),
    };
    return t.prWas(was);
  }

  String get _cheer {
    final lines = [t.prCheer1, t.prCheer2, t.prCheer3, t.prCheer4, t.prCheer5];
    return lines[widget.pr.name.hashCode.abs() % lines.length];
  }

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    final top = MediaQuery.viewPaddingOf(context).top;
    final before = _before;
    return Positioned(
      left: 16,
      right: 16,
      top: top + 10,
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, child) {
          final v = _drop.value;
          return Opacity(
            opacity: _fade.value.clamp(0.0, 1.0),
            child: Transform.translate(
              offset: Offset(0, -28 * (1 - v)),
              child: Transform.scale(scale: 0.92 + 0.08 * v, child: child),
            ),
          );
        },
        child: Semantics(
          liveRegion: true,
          button: true,
          label: '$_title · ${t.catalogName(widget.pr.exerciseId, widget.pr.name)} · $_line',
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {
              HapticFeedback.selectionClick();
              _close();
            },
            child: Container(
              padding: const EdgeInsets.fromLTRB(16, 14, 18, 14),
              decoration: BoxDecoration(
                color: gc.bgRaised,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: gc.brass.withValues(alpha: 0.55), width: 1.2),
                boxShadow: [
                  BoxShadow(color: gc.brass.withValues(alpha: 0.28), blurRadius: 28, offset: const Offset(0, 10)),
                  const BoxShadow(color: Color(0x66000000), blurRadius: 24, offset: Offset(0, 12)),
                ],
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [gc.brass, gc.accent],
                      ),
                    ),
                    child: Icon(PhosphorIconsFill.trophy, size: 22, color: gc.bg),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(_title.toUpperCase(),
                            style: AppTheme.f(10.5, weight: FontWeight.w800, color: gc.brass, letterSpacing: 1.4)),
                        const SizedBox(height: 3),
                        Text(t.catalogName(widget.pr.exerciseId, widget.pr.name),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTheme.f(16, weight: FontWeight.w800, color: gc.text)),
                        const SizedBox(height: 2),
                        Text(before.isEmpty ? _line : '$_line · $before',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTheme.f(12.5, weight: FontWeight.w600, color: gc.textSecondary)),
                        const SizedBox(height: 5),
                        Text(_cheer,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTheme.f(12, weight: FontWeight.w600, color: gc.accent)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
