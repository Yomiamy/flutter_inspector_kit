import 'timestamped_entry.dart';

int _entrySequence = 0;

/// Generates a process-local, monotonically increasing entry id formatted as
/// `<source>_<seq>`.
///
/// Internal implementation detail: callers must not parse the prefix, and ids
/// are valid only for the current app lifecycle.
String nextEntryId(TimelineSource source) =>
    '${source.name}_${++_entrySequence}';
