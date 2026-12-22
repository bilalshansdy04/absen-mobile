import 'package:flutter/material.dart';

const requestStatuses = ['Menunggu', 'Disetujui', 'Ditolak'];

class StatusFilter extends StatelessWidget {
  const StatusFilter({
    super.key,
    required this.value,
    required this.onChanged,
    this.options = requestStatuses,
  });
  final String value;
  final List<String> options;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final accent = scheme.brightness == Brightness.dark
        ? scheme.primaryContainer
        : scheme.primary;
    return Material(
      color: scheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(17),
        side: BorderSide(color: scheme.outlineVariant.withValues(alpha: .45)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: LayoutBuilder(
          builder: (context, box) {
            final style = Theme.of(context).textTheme.labelLarge!
                .copyWith(fontWeight: FontWeight.w700, fontSize: 13);
            final widths = options.map((s) {
              final painter = TextPainter(
                text: TextSpan(text: s, style: style),
                textDirection: TextDirection.ltr,
                textScaler: MediaQuery.textScalerOf(context),
              )..layout();
              final width = painter.width.ceilToDouble() + 14;
              painter.dispose();
              return width;
            }).toList();
            final sum = widths.reduce((a, b) => a + b);
            final vertical = sum > box.maxWidth;
            final buttons = [
              for (final (i, s) in options.indexed)
                SizedBox(
                  width: vertical
                      ? box.maxWidth
                      : widths[i] + (box.maxWidth - sum) / options.length,
                  child: Semantics(
                    selected: s == value,
                    child: TextButton(
                      style: TextButton.styleFrom(
                        backgroundColor: s == value
                            ? accent
                            : Colors.transparent,
                        foregroundColor: s == value
                            ? (scheme.brightness == Brightness.dark
                                  ? scheme.onPrimaryContainer
                                  : scheme.onPrimary)
                            : scheme.onSurfaceVariant,
                        minimumSize: const Size(0, 48),
                        padding: EdgeInsets.zero,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(13),
                        ),
                        textStyle: style,
                      ),
                      onPressed: () {
                        if (s != value) onChanged(s);
                      },
                      child: Text(s),
                    ),
                  ),
                ),
            ];
            return vertical
                ? Column(children: buttons)
                : Row(children: buttons);
          },
        ),
      ),
    );
  }
}
