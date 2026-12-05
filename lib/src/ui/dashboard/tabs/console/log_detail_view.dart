import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/flutter_inspector.dart';
import '../../../../models/log_entry.dart';
import '../../../../utils/agent_prompt.dart';
import '../../../../utils/log_formatters.dart';
import '../../../../utils/share_text.dart';
import '../../../widgets/detail_section.dart';
import '../../../widgets/json_tree_viewer.dart';
import '../../../theme/theme.dart';

/// Actions exposed in the detail view's share menu.
enum _ShareAction { copyConcise, copyRaw, shareConcise, shareRaw, agentPrompt }

/// A full-screen, structured view of a single [LogEntry], showing General
/// info, an optional Stack Trace section, and a Data section plus sharing
/// (plain text / system share).
class LogDetailView extends StatefulWidget {
  const LogDetailView({required this.entry, this.inspector, super.key});

  final LogEntry entry;

  /// Supplies the merged timeline and redaction/cap settings the agent prompt
  /// needs — the entry alone cannot answer "what else happened on this route".
  ///
  /// Optional, and null hides the agent-prompt menu item: a detail view built
  /// outside the dashboard has no timeline to trace back through, and offering
  /// the action with nothing behind it would hand over an empty history as
  /// though it were a complete one.
  final FlutterInspector? inspector;

  @override
  State<LogDetailView> createState() => _LogDetailViewState();
}

class _LogDetailViewState extends State<LogDetailView> {
  bool _isConcise = true;

  @override
  Widget build(BuildContext context) {
    final shortTs = _shortTimestamp(widget.entry.timestamp);
    return Scaffold(
      appBar: AppBar(
        title: Text('[${widget.entry.level.name}] $shortTs'),
        actions: [
          PopupMenuButton<_ShareAction>(
            icon: const Icon(Icons.share),
            onSelected: (action) => _onShare(context, action),
            itemBuilder: (context) => [
              const PopupMenuItem(
                value: _ShareAction.copyConcise,
                child: Text('Copy concise'),
              ),
              const PopupMenuItem(
                value: _ShareAction.copyRaw,
                child: Text('Copy raw'),
              ),
              const PopupMenuItem(
                value: _ShareAction.shareConcise,
                child: Text('Share concise…'),
              ),
              const PopupMenuItem(
                value: _ShareAction.shareRaw,
                child: Text('Share raw…'),
              ),
              if (widget.inspector != null)
                const PopupMenuItem(
                  value: _ShareAction.agentPrompt,
                  child: Text('Copy prompt for AI agent'),
                ),
            ],
          ),
        ],
      ),
      body: ListView(
        padding: ThemePadding.paddingAll12,
        children: [
          _generalSection(context),
          if (widget.entry.stackTrace?.isNotEmpty ?? false)
            _stackTraceSection(context),
          _dataSection(context),
        ],
      ),
    );
  }

  Widget _generalSection(BuildContext context) {
    final data = widget.entry.data;
    final isOverflow = data?['isRenderFlexOverflow'] == true;
    final overflowPixels = data?['overflowPixels'];
    final overflowDirection = data?['overflowDirection'];
    final errorWidget = data?['errorCausingWidget'];
    final errorLocation = data?['errorLocation'];

    return DetailSection(
      title: 'General',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          DetailKeyValueRow.text('Message', widget.entry.message),
          DetailKeyValueRow.text('Level', widget.entry.level.name),
          DetailKeyValueRow.text(
            'Timestamp',
            widget.entry.timestamp.toIso8601String(),
          ),
          if (widget.entry.activeRoute != null)
            DetailKeyValueRow.text('Active Route', widget.entry.activeRoute!),
          if (isOverflow && overflowDirection != null)
            DetailKeyValueRow.text(
              'Overflow Context',
              overflowPixels != null
                  ? '$overflowPixels px on the $overflowDirection'
                  : 'on the $overflowDirection',
            ),
          if (errorWidget is String)
            DetailKeyValueRow.text('Error Widget', errorWidget),
          if (errorLocation is String)
            DetailKeyValueRow.text('Error Location', errorLocation),
        ],
      ),
    );
  }

  Widget _stackTraceSection(BuildContext context) {
    final stackTrace = widget.entry.stackTrace!;
    final displayedStackTrace = _isConcise
        ? normalizeStackTrace(stackTrace)
        : stackTrace;

    return DetailSection(
      title: 'Stack Trace',
      trailing: TextButton.icon(
        onPressed: () {
          setState(() {
            _isConcise = !_isConcise;
          });
        },
        icon: Icon(_isConcise ? Icons.unfold_more : Icons.unfold_less),
        label: Text(_isConcise ? 'Show raw' : 'Show concise'),
      ),
      copyText: () => displayedStackTrace,
      child: Container(
        width: double.infinity,
        padding: ThemePadding.paddingAll8,
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(ThemeSize.radius4),
        ),
        child: SelectableText(
          displayedStackTrace,
          style: ThemeTextStyle.monospaceStyle,
        ),
      ),
    );
  }

  Widget _dataSection(BuildContext context) {
    final data = widget.entry.data;
    return DetailSection(
      title: 'Data',
      // An empty section has nothing worth replacing the clipboard with.
      copyText: data == null || data.isEmpty ? null : () => rawJson(data),
      child: JsonTreeViewer(data, emptyLabel: '(no data)'),
    );
  }

  String _shortTimestamp(DateTime ts) {
    return '${ts.year}-${_p(ts.month)}-${_p(ts.day)} '
        '${_p(ts.hour)}:${_p(ts.minute)}:${_p(ts.second)}';
  }

  String _p(int n) => n.toString().padLeft(2, '0');

  Future<void> _onShare(BuildContext context, _ShareAction action) async {
    final messenger = ScaffoldMessenger.of(context);

    final bool isConcise =
        action == _ShareAction.copyConcise ||
        action == _ShareAction.shareConcise;

    final host = widget.inspector;
    final String logText = (action == _ShareAction.agentPrompt && host != null)
        ? buildAgentPrompt(
            widget.entry,
            timeline: host.mergedTimeline(),
            redact: host.redactSensitiveData,
            maxTraceBackEntries: host.maxTraceBackEntries,
          )
        : buildLogPlainText(widget.entry, isConcise: isConcise);

    switch (action) {
      case _ShareAction.agentPrompt:
        if (host == null) return;
        await Clipboard.setData(ClipboardData(text: logText));
        messenger.showSnackBar(
          const SnackBar(content: Text('Agent prompt copied to clipboard')),
        );
      case _ShareAction.copyConcise:
      case _ShareAction.copyRaw:
        await Clipboard.setData(ClipboardData(text: logText));
        messenger.showSnackBar(
          const SnackBar(content: Text('Details copied to clipboard')),
        );
      case _ShareAction.shareConcise:
      case _ShareAction.shareRaw:
        try {
          await shareText(logText);
        } catch (_) {
          // Fallback to clipboard when the platform has no share sheet.
          await Clipboard.setData(ClipboardData(text: logText));
          messenger.showSnackBar(
            const SnackBar(
              content: Text('Share unavailable — copied to clipboard'),
            ),
          );
        }
    }
  }
}
