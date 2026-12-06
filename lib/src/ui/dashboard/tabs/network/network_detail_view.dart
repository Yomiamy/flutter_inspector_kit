import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/flutter_inspector.dart';
import '../../../../models/network_entry.dart';
import '../../../../utils/agent_prompt.dart';
import '../../../../utils/network_formatters.dart';
import '../../../../utils/share_text.dart';
import '../../../widgets/detail_section.dart';
import '../../../widgets/json_tree_viewer.dart';
import '../../../widgets/key_value_table.dart';
import '../../../theme/theme.dart';

/// Actions exposed in the detail view's share menu.
enum _ShareAction { curl, text, share, agentPrompt }

/// A full-screen, structured view of a single [NetworkEntry], showing request
/// and response sections plus sharing (cURL / plain text / system share).
class NetworkDetailView extends StatelessWidget {
  const NetworkDetailView({
    required this.entry,
    bool redactSensitiveData = true,
    this.inspector,
    super.key,
  }) : _redactParam = redactSensitiveData;

  final NetworkEntry entry;

  /// Supplies the merged timeline an agent prompt traces back through. When
  /// null — a detail view built outside the dashboard — the agent-prompt menu
  /// item is hidden rather than offered with no route history behind it.
  final FlutterInspector? inspector;

  /// Whether share/export paths mask sensitive headers. Defaults to `true`
  /// (secure by default) so a NetworkDetailView built without this value still
  /// redacts.
  ///
  /// [inspector] wins when it is supplied: the host's
  /// [FlutterInspector.redactSensitiveData] is the real setting, and letting a
  /// stale bool override it would silently unmask a host that had opted in.
  final bool _redactParam;

  /// The redaction setting actually applied, resolving the two inputs above.
  bool get redactSensitiveData =>
      inspector?.redactSensitiveData ?? _redactParam;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('[${entry.method}] ${_shortUrl(entry.url)}'),
        actions: [
          _ResendAction(entry: entry),
          PopupMenuButton<_ShareAction>(
            icon: const Icon(Icons.share),
            onSelected: (action) => _onShare(context, action),
            itemBuilder: (context) => [
              const PopupMenuItem(
                value: _ShareAction.curl,
                child: Text('Copy as cURL'),
              ),
              const PopupMenuItem(
                value: _ShareAction.text,
                child: Text('Copy as text'),
              ),
              const PopupMenuItem(
                value: _ShareAction.share,
                child: Text('Share…'),
              ),
              if (inspector != null)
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
          if (entry.queryParameters.isNotEmpty)
            DetailSection(
              title: 'Query Parameters',
              child: KeyValueTable(data: entry.queryParameters),
            ),
          DetailSection(
            title: 'Request Headers',
            copyText: _headersCopy(entry.requestHeaders),
            child: KeyValueTable(data: entry.requestHeaders),
          ),
          if (_hasBody(entry.requestBody))
            _bodySection(
              context,
              'Request Body',
              entry.requestBody!,
              entry.isRequestJson,
            ),
          DetailSection(
            title: 'Response Headers',
            copyText: _headersCopy(entry.responseHeaders),
            child: KeyValueTable(data: entry.responseHeaders),
          ),
          if (entry.responseImageBytes case final bytes?)
            DetailSection(
              title: 'Response Preview',
              child: _ImagePreview(bytes),
            ),
          if (_hasBody(entry.responseBody))
            _bodySection(
              context,
              'Response Body',
              entry.responseBody!,
              entry.isResponseJson,
            ),
          if (entry.error != null ||
              entry.errorType != null ||
              (entry.errorStackTrace != null &&
                  entry.errorStackTrace!.isNotEmpty))
            _exceptionDetailsSection(context),
        ],
      ),
    );
  }

  Widget _generalSection(BuildContext context) {
    final statusColor = ThemeColor.statusColor(
      entry.statusCode,
      hasError: entry.error != null,
    );
    return DetailSection(
      title: 'General',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          DetailKeyValueRow.text('Method', entry.method),
          DetailKeyValueRow.text('URL', entry.url),
          DetailKeyValueRow.text('Origin', entry.origin.name),
          if (entry.pageUrl case final pageUrl?)
            DetailKeyValueRow.text('Page URL', pageUrl),
          DetailKeyValueRow(
            label: 'Status',
            valueWidget: SelectableText(
              entry.isComplete ? '${entry.statusCode ?? '-'}' : 'Pending',
              style: TextStyle(color: statusColor, fontWeight: FontWeight.w600),
            ),
          ),
          DetailKeyValueRow.text(
            'Duration',
            '${entry.duration?.inMilliseconds ?? '-'} ms',
          ),
          DetailKeyValueRow.text(
            'Request size',
            formatBytes(entry.requestSizeBytes),
          ),
          DetailKeyValueRow.text(
            'Response size',
            formatBytes(entry.responseSizeBytes),
          ),
          // A cut body with a recorded length already shows its real size.
          if ((entry.isRequestTruncated && entry.requestBodyLength == null) ||
              ((entry.responseBody?.endsWith(kTruncatedMarker) ?? false) &&
                  entry.responseBodyLength == null))
            Padding(
              padding: const EdgeInsets.only(top: ThemeSize.space4),
              child: Text(
                // The marker also tags summaries/placeholders (FormData,
                // binary, stream), so "truncated" alone would be wrong.
                '⚠ Body truncated or summarized — size reflects the stored text',
                style: TextStyle(
                  fontSize: ThemeFontSize.fontSize12,
                  color: Theme.of(context).colorScheme.error,
                ),
              ),
            ),
          DetailKeyValueRow.text('Time', entry.timestamp.toIso8601String()),
        ],
      ),
    );
  }

  Widget _bodySection(
    BuildContext context,
    String title,
    String body,
    bool isJson,
  ) {
    // Decode failure falls back to the plain-text path below, so a truncated
    // or non-JSON body still renders instead of throwing.
    final decoded = isJson ? _tryDecode(body) : null;
    return DetailSection(
      title: title,
      copyText: () => isJson ? prettyJson(body) : body,
      child: Container(
        width: double.infinity,
        padding: ThemePadding.paddingAll8,
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(ThemeSize.radius4),
        ),
        child: decoded == null
            ? SelectableText(
                isJson ? prettyJson(body) : body,
                style: ThemeTextStyle.monospaceStyle,
              )
            : JsonTreeViewer(decoded),
      ),
    );
  }

  /// Returns null when [body] is not valid JSON (or is the literal `null`,
  /// which renders identically either way).
  Object? _tryDecode(String body) {
    try {
      return jsonDecode(body);
    } on FormatException {
      return null;
    }
  }

  Widget _exceptionDetailsSection(BuildContext context) {
    return DetailSection(
      title: 'Exception Details',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (entry.errorType != null) ...[
            if (entry.statusCode == null)
              DetailKeyValueRow.text(
                'Kind',
                '傳輸層失敗 (transport failure — request did not reach server)',
              )
            else
              DetailKeyValueRow.text(
                'Kind',
                'Server 錯誤回應 (server responded with error)',
              ),
            DetailKeyValueRow.text('Error Type', entry.errorType!.name),
          ],
          if (entry.error != null)
            DetailKeyValueRow(
              label: 'Error',
              valueWidget: SelectableText(
                entry.error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          if (entry.errorStackTrace case final stackTrace?
              when stackTrace.isNotEmpty) ...[
            const SizedBox(height: ThemeSize.space12),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Stack Trace',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                DetailCopyButton(
                  title: 'Stack Trace',
                  copyText: () => stackTrace,
                ),
              ],
            ),
            const SizedBox(height: ThemeSize.space8),
            Container(
              width: double.infinity,
              padding: ThemePadding.paddingAll8,
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(ThemeSize.radius4),
              ),
              child: SelectableText(
                stackTrace,
                style: ThemeTextStyle.monospaceStyle,
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// Null for absent headers: copying the `(none)` placeholder would only
  /// overwrite whatever the user already had on the clipboard.
  ValueGetter<String>? _headersCopy(Map<String, dynamic>? headers) =>
      headers == null || headers.isEmpty
      ? null
      : () => formatHeaders(headers, redact: redactSensitiveData);

  bool _hasBody(String? body) => body != null && body.isNotEmpty;

  String _shortUrl(String url) {
    final uri = Uri.tryParse(url);
    return uri?.path.isNotEmpty == true ? uri!.path : url;
  }

  Future<void> _onShare(BuildContext context, _ShareAction action) async {
    final messenger = ScaffoldMessenger.of(context);
    switch (action) {
      case _ShareAction.agentPrompt:
        final host = inspector;
        if (host == null) return;
        await Clipboard.setData(
          ClipboardData(
            text: buildAgentPrompt(
              entry,
              timeline: host.mergedTimeline(),
              redact: redactSensitiveData,
              maxTraceBackEntries: host.maxTraceBackEntries,
            ),
          ),
        );
        messenger.showSnackBar(
          const SnackBar(content: Text('Agent prompt copied to clipboard')),
        );
      case _ShareAction.curl:
        await Clipboard.setData(
          ClipboardData(text: buildCurl(entry, redact: redactSensitiveData)),
        );
        messenger.showSnackBar(
          const SnackBar(content: Text('cURL copied to clipboard')),
        );
      case _ShareAction.text:
        await Clipboard.setData(
          ClipboardData(
            text: buildPlainText(entry, redact: redactSensitiveData),
          ),
        );
        messenger.showSnackBar(
          const SnackBar(content: Text('Details copied to clipboard')),
        );
      case _ShareAction.share:
        try {
          await shareText(buildPlainText(entry, redact: redactSensitiveData));
        } catch (_) {
          // Fallback to clipboard when the platform has no share sheet.
          await Clipboard.setData(
            ClipboardData(
              text: buildPlainText(entry, redact: redactSensitiveData),
            ),
          );
          messenger.showSnackBar(
            const SnackBar(
              content: Text('Share unavailable — copied to clipboard'),
            ),
          );
        }
    }
  }
}

// ---------------------------------------------------------------------------
// Resend action – a small StatefulWidget so only it holds loading state.
// ---------------------------------------------------------------------------
class _ResendAction extends StatefulWidget {
  const _ResendAction({required this.entry});

  final NetworkEntry entry;

  @override
  State<_ResendAction> createState() => _ResendActionState();
}

class _ResendActionState extends State<_ResendAction> {
  bool _inFlight = false;

  bool get _disabled =>
      widget.entry.sourceDio?.target == null ||
      !widget.entry.isComplete ||
      widget.entry.isRequestTruncated ||
      _inFlight;

  @override
  Widget build(BuildContext context) {
    final String tooltip;
    if (widget.entry.isRequestTruncated) {
      tooltip = 'Cannot resend: request body truncated or summarized';
    } else if (widget.entry.sourceDio?.target == null) {
      tooltip = 'Cannot resend: source Dio not available';
    } else {
      tooltip = 'Resend';
    }

    return IconButton(
      tooltip: tooltip,
      onPressed: _disabled ? null : () => _resend(context),
      icon: _inFlight
          ? const SizedBox(
              width: ThemeSize.size18,
              height: ThemeSize.size18,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : const Icon(Icons.replay),
    );
  }

  Future<void> _resend(BuildContext context) async {
    final dio = widget.entry.sourceDio?.target;
    if (dio == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Resend failed: source Dio not available'),
        ),
      );
      return;
    }
    setState(() => _inFlight = true);
    final messenger = ScaffoldMessenger.of(context);
    final req = buildReplayRequest(widget.entry);
    int? statusCode;
    String? failureText;
    try {
      final response = await dio.request<dynamic>(
        req.url,
        data: req.body,
        options: Options(
          method: req.method,
          headers: req.headers,
          extra: <String, dynamic>{'_inspector_is_replay': true},
        ),
      );
      statusCode = response.statusCode;
    } on DioException catch (e) {
      if (e.type == DioExceptionType.badResponse) {
        statusCode = e.response?.statusCode;
      } else {
        failureText = 'Resend failed: ${e.type.name}';
      }
    } catch (_) {
      failureText = 'Resend failed';
    } finally {
      if (mounted) setState(() => _inFlight = false);
    }
    final text =
        failureText ??
        (statusCode != null ? 'Resent → $statusCode' : 'Request resent');
    messenger.showSnackBar(SnackBar(content: Text(text)));
  }
}

class _ImagePreview extends StatefulWidget {
  const _ImagePreview(this.bytes);

  final Uint8List bytes;

  @override
  State<_ImagePreview> createState() => _ImagePreviewState();
}

class _ImagePreviewState extends State<_ImagePreview> {
  // A box, not a width: a 1024 x 30000 PNG would otherwise decode in full.
  static const int _decodeLimit = 1024;
  static const double _height = 200;

  late final ImageProvider _image = ResizeImage(
    MemoryImage(widget.bytes),
    width: _decodeLimit,
    height: _decodeLimit,
    policy: ResizeImagePolicy.fit,
  );

  @override
  void dispose() {
    _image.evict();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Image(
      image: _image,
      height: _height,
      fit: BoxFit.contain,
      alignment: Alignment.centerLeft,
      errorBuilder: (_, _, _) =>
          const Text('Preview unavailable: the image could not be decoded'),
    );
  }
}
