import 'package:flutter/material.dart';

import '../../utils/clipboard_utils.dart';
import '../theme/theme.dart';

/// A standard card container for sections in detail views.
///
/// The title row is a [Wrap]: when [trailing] and the copy button do not fit
/// beside the title (narrow width, large text scale) they drop to the next
/// line instead of overflowing. It needs a bounded width (a [ListView] or a
/// finite-width [Column], as every caller has).
class DetailSection extends StatelessWidget {
  const DetailSection({
    required this.title,
    required this.child,
    this.trailing,
    this.copyText,
    super.key,
  });

  final String title;
  final Widget child;
  final Widget? trailing;

  /// Produces the text the title row's copy button puts on the clipboard;
  /// null hides the button. Read on tap only, so build never pays for it.
  final ValueGetter<String>? copyText;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: ThemeSize.space12),
      child: Padding(
        padding: ThemePadding.paddingAll12,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              // Full width, so spaceBetween pins the controls to the right edge.
              width: double.infinity,
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(title, style: Theme.of(context).textTheme.titleSmall),
                  if (trailing != null || copyText != null)
                    Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        ?trailing,
                        if (copyText case final copy?)
                          DetailCopyButton(title: title, copyText: copy),
                      ],
                    ),
                ],
              ),
            ),
            const SizedBox(height: ThemeSize.space8),
            child,
          ],
        ),
      ),
    );
  }
}

/// Copy button for a detail-view heading. Its `Copy <title>` tooltip is also
/// the screen-reader label.
class DetailCopyButton extends StatelessWidget {
  const DetailCopyButton({
    required this.title,
    required this.copyText,
    super.key,
  });

  final String title;
  final ValueGetter<String> copyText;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: 'Copy $title',
      iconSize: ThemeSize.size18,
      icon: const Icon(Icons.copy),
      onPressed: () => safeCopyToClipboard(context, copyText()),
    );
  }
}

/// A standard two-column key-value row for detail views.
class DetailKeyValueRow extends StatelessWidget {
  const DetailKeyValueRow({
    required this.label,
    required this.valueWidget,
    super.key,
  });

  DetailKeyValueRow.text(String label, String value, {Key? key})
    : this(label: label, valueWidget: SelectableText(value), key: key);

  final String label;
  final Widget valueWidget;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: ThemeSize.space2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: ThemeSize.size120,
            child: Text(
              '$label:',
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w600),
            ),
          ),
          const SizedBox(width: ThemeSize.space8),
          Expanded(child: valueWidget),
        ],
      ),
    );
  }
}
