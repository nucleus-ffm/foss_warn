import 'dart:io';

import 'package:flutter/services.dart';
import 'package:foss_warn/extensions/context.dart';
import 'package:foss_warn/logging.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

/// Read-only viewer for the JSONL log.
///
/// Only a bounded tail of the log is loaded ([_maxEntries]) and rendered with
/// a `ListView.builder`, so the screen stays responsive no matter how much has
/// been logged. The old implementation laid the whole file out as a single
/// `Text`, which is what made it slow.
class LogFileViewer extends StatefulWidget {
  const LogFileViewer({super.key});

  @override
  State<LogFileViewer> createState() => _LogFileViewerState();
}

enum _LevelFilter {
  all('All'),
  error('Errors'),
  warning('Warnings'),
  info('Info'),
  debug('Debug');

  const _LevelFilter(this.label);

  final String label;

  bool matches(Level level) {
    switch (this) {
      case _LevelFilter.all:
        return true;
      case _LevelFilter.error:
        return level >= Level.SEVERE;
      case _LevelFilter.warning:
        return level >= Level.WARNING && level < Level.SEVERE;
      case _LevelFilter.info:
        return level >= Level.INFO && level < Level.WARNING;
      case _LevelFilter.debug:
        return level < Level.INFO;
    }
  }
}

/// A list entry: either a day separator or a log record.
class _ListItem {
  const _ListItem.header(this.header) : entry = null;
  const _ListItem.entry(this.entry) : header = null;

  final DateTime? header;
  final LogEntry? entry;
}

class _LogFileViewerState extends State<LogFileViewer> {
  static const int _maxEntries = 2000;

  final ScrollController _controller = ScrollController();
  final TextEditingController _searchController = TextEditingController();
  final Set<LogEntry> _expanded = Set<LogEntry>.identity();

  List<LogEntry> _entries = const [];
  bool _loading = true;
  Object? _error;
  String _searchTerm = '';
  _LevelFilter _filter = _LevelFilter.all;
  bool _atBottom = true;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onScroll);
    _load();
  }

  @override
  void dispose() {
    _controller.removeListener(_onScroll);
    _controller.dispose();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final entries = await AppLogger.readEntries(maxEntries: _maxEntries);
      if (!mounted) return;
      setState(() {
        _entries = entries;
        _loading = false;
      });
      _scrollToBottomAfterFrame();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error;
        _loading = false;
      });
    }
  }

  void _onScroll() {
    if (!_controller.hasClients) return;
    final position = _controller.position;
    final atBottom = position.maxScrollExtent - position.pixels < 48;
    if (atBottom != _atBottom) {
      setState(() => _atBottom = atBottom);
    }
  }

  void _scrollToBottomAfterFrame() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_controller.hasClients) return;
      _controller.jumpTo(_controller.position.maxScrollExtent);
      if (!_atBottom) setState(() => _atBottom = true);
    });
  }

  List<LogEntry> get _searchFiltered {
    final term = _searchTerm.trim().toLowerCase();
    if (term.isEmpty) return _entries;
    return _entries
        .where((entry) => entry.raw.toLowerCase().contains(term))
        .toList(growable: false);
  }

  void _selectFilter(_LevelFilter filter) {
    setState(() => _filter = filter);
    // Logs are oldest first; after narrowing the list the newest match is the
    // interesting end.
    _scrollToBottomAfterFrame();
  }

  Future<void> _deleteLog() async {
    final localization = context.localizations;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(localization.error_log_button_delete),
        content: const Text('Delete all log entries?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(localization.main_dialog_abort),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(localization.error_log_button_delete),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await AppLogger.clear();
    await _load();
  }

  Future<void> _shareLog() async {
    final localization = context.localizations;
    final box = context.findRenderObject() as RenderBox?;
    final origin = box == null
        ? null
        : box.localToGlobal(Offset.zero) & box.size;

    final path = AppLogger.logFilePath;
    if (path != null && await File(path).exists()) {
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(path, mimeType: 'application/x-ndjson')],
          subject: localization.error_log_share_info,
          sharePositionOrigin: origin,
        ),
      );
      return;
    }

    // No log file yet: share whatever is on screen instead of failing.
    final text = _entries.map((entry) => entry.raw).join('\n');
    if (text.isEmpty) return;
    await SharePlus.instance.share(
      ShareParams(
        text: text,
        subject: localization.error_log_share_info,
        sharePositionOrigin: origin,
      ),
    );
  }

  Future<void> _copyEntry(LogEntry entry) async {
    final buffer = StringBuffer()
      ..writeln(
        '${entry.time?.toLocal().toIso8601String() ?? 'unknown time'} '
        '${entry.label.toUpperCase()}',
      )
      ..writeln('logger: ${entry.loggerName}')
      ..writeln()
      ..write(entry.message);
    if (entry.error != null) {
      buffer
        ..writeln()
        ..writeln()
        ..write('error: ${entry.error}');
    }
    if (entry.stackTrace != null) {
      buffer
        ..writeln()
        ..writeln()
        ..write(entry.stackTrace);
    }

    await Clipboard.setData(ClipboardData(text: buffer.toString()));
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Entry copied')));
  }

  void _toggleExpanded(LogEntry entry) {
    setState(() {
      if (!_expanded.remove(entry)) {
        _expanded.add(entry);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final localization = context.localizations;
    final searched = _searchFiltered;
    final visible = searched
        .where((entry) => _filter.matches(entry.level))
        .toList(growable: false);
    final counts = <_LevelFilter, int>{
      for (final filter in _LevelFilter.values)
        filter: searched.where((entry) => filter.matches(entry.level)).length,
    };

    return Scaffold(
      appBar: AppBar(
        title: Text(localization.error_log_viewer_title),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh),
            onPressed: _loading ? null : _load,
          ),
          IconButton(
            tooltip: localization.error_log_button_share,
            icon: const Icon(Icons.share),
            onPressed: _entries.isEmpty ? null : _shareLog,
          ),
          IconButton(
            tooltip: localization.error_log_button_delete,
            icon: const Icon(Icons.delete_outline),
            onPressed: _entries.isEmpty ? null : _deleteLog,
          ),
        ],
      ),
      floatingActionButton: !_loading && !_atBottom
          ? FloatingActionButton.small(
              tooltip: 'Jump to newest',
              onPressed: _scrollToBottomAfterFrame,
              child: const Icon(Icons.arrow_downward),
            )
          : null,
      body: Column(
        children: [
          _buildToolbar(context, counts),
          Expanded(child: _buildBody(context, visible)),
          if (!_loading && _error == null) _buildFooter(context, visible),
        ],
      ),
    );
  }

  Widget _buildToolbar(BuildContext context, Map<_LevelFilter, int> counts) {
    final theme = Theme.of(context);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
          child: TextField(
            controller: _searchController,
            decoration: InputDecoration(
              isDense: true,
              hintText: 'Filter log…',
              prefixIcon: const Icon(Icons.search, size: 20),
              suffixIcon: _searchTerm.isEmpty
                  ? null
                  : IconButton(
                      icon: const Icon(Icons.clear, size: 18),
                      onPressed: () {
                        _searchController.clear();
                        setState(() => _searchTerm = '');
                      },
                    ),
            ),
            style: theme.textTheme.bodySmall,
            onChanged: (value) => setState(() => _searchTerm = value),
          ),
        ),
        SizedBox(
          height: 42,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            children: [
              for (final filter in _LevelFilter.values)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text('${filter.label} (${counts[filter] ?? 0})'),
                    selected: _filter == filter,
                    visualDensity: VisualDensity.compact,
                    onSelected: (_) => _selectFilter(filter),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildBody(BuildContext context, List<LogEntry> visible) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return _MessageState(
        icon: Icons.error_outline,
        title: 'Could not read the log file',
        subtitle: '$_error',
        isError: true,
      );
    }
    if (_entries.isEmpty) {
      return const _MessageState(
        icon: Icons.inbox_outlined,
        title: 'No log entries yet',
        subtitle: 'Entries appear here as soon as the app logs something.',
      );
    }
    if (visible.isEmpty) {
      return const _MessageState(
        icon: Icons.search_off,
        title: 'No entries match the filter',
        subtitle: 'Try another level or clear the search.',
      );
    }

    final items = _buildItems(visible);

    return RefreshIndicator(
      onRefresh: _load,
      child: Scrollbar(
        controller: _controller,
        thumbVisibility: true,
        child: ListView.builder(
          controller: _controller,
          physics: const AlwaysScrollableScrollPhysics(),
          itemCount: items.length,
          padding: EdgeInsets.only(
            bottom: MediaQuery.paddingOf(context).bottom + 72,
          ),
          itemBuilder: (context, index) {
            final item = items[index];
            final header = item.header;
            if (header != null) return _DateHeader(date: header);

            final entry = item.entry!;
            return _LogRow(
              entry: entry,
              expanded: _expanded.contains(entry),
              onTap: () => _toggleExpanded(entry),
              onCopy: () => _copyEntry(entry),
            );
          },
        ),
      ),
    );
  }

  List<_ListItem> _buildItems(List<LogEntry> entries) {
    final items = <_ListItem>[];
    String? currentDay;

    for (final entry in entries) {
      final local = entry.time?.toLocal();
      if (local != null) {
        final day = _dayKey(local);
        if (day != currentDay) {
          items.add(_ListItem.header(local));
          currentDay = day;
        }
      }
      items.add(_ListItem.entry(entry));
    }

    return items;
  }

  Widget _buildFooter(BuildContext context, List<LogEntry> visible) {
    final theme = Theme.of(context);
    final fileSink = AppLogger.fileSink;
    final suffix = fileSink == null
        ? 'File logging unavailable'
        : 'Rotation: ${fileSink.maxFiles} × '
              '${(fileSink.maxFileBytes / 1024).round()} KB';

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              visible.length == _entries.length
                  ? 'Showing the last ${_entries.length} entries'
                  : 'Showing ${visible.length} of ${_entries.length} entries',
              style: theme.textTheme.bodySmall,
            ),
          ),
          Text(suffix, style: theme.textTheme.bodySmall),
        ],
      ),
    );
  }

  static String _dayKey(DateTime date) =>
      '${date.year}-${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';
}

class _MessageState extends StatelessWidget {
  const _MessageState({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.isError = false,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 40,
              color: isError ? theme.colorScheme.error : theme.hintColor,
            ),
            const SizedBox(height: 12),
            Text(title, style: theme.textTheme.titleMedium),
            const SizedBox(height: 4),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}

class _DateHeader extends StatelessWidget {
  const _DateHeader({required this.date});

  final DateTime date;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final label =
        '${date.year}-${date.month.toString().padLeft(2, '0')}-'
        '${date.day.toString().padLeft(2, '0')}';

    return Container(
      color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.4),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: Text(
        label,
        style: theme.textTheme.labelSmall?.copyWith(
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}

class _LogRow extends StatelessWidget {
  const _LogRow({
    required this.entry,
    required this.expanded,
    required this.onTap,
    required this.onCopy,
  });

  final LogEntry entry;
  final bool expanded;
  final VoidCallback onTap;
  final VoidCallback onCopy;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = _colorFor(entry.level, theme);
    final time = entry.time?.toLocal();
    final timeLabel = time == null
        ? ''
        : '${_two(time.hour)}:${_two(time.minute)}:${_two(time.second)}';
    final hasDetails = entry.error != null || entry.stackTrace != null;

    return InkWell(
      onTap: hasDetails ? onTap : null,
      child: Container(
        // A border instead of a stretched sibling avoids an extra layout pass
        // per row (IntrinsicHeight), which matters with thousands of entries.
        decoration: BoxDecoration(
          border: Border(
            left: BorderSide(color: color, width: 3),
            bottom: BorderSide(
              color: theme.dividerColor.withValues(alpha: 0.25),
            ),
          ),
        ),
        padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 58,
                  child: Text(
                    timeLabel,
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                SizedBox(
                  width: 58,
                  child: Text(
                    entry.label.toUpperCase(),
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: color,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (entry.loggerName.isNotEmpty)
                        Text(
                          entry.loggerName,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: theme.hintColor,
                          ),
                        ),
                      Text(
                        entry.isStructured ? entry.message : entry.raw,
                        maxLines: expanded ? null : 3,
                        overflow: expanded
                            ? TextOverflow.visible
                            : TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                if (hasDetails)
                  Icon(
                    expanded ? Icons.expand_less : Icons.expand_more,
                    size: 16,
                    color: theme.hintColor,
                  ),
              ],
            ),
            if (expanded) _buildDetails(theme),
          ],
        ),
      ),
    );
  }

  Widget _buildDetails(ThemeData theme) {
    final buffer = StringBuffer();
    if (entry.error != null) {
      buffer.write('error: ${entry.error}');
    }
    if (entry.stackTrace != null) {
      if (buffer.isNotEmpty) {
        buffer.writeln();
        buffer.writeln();
      }
      buffer.write(entry.stackTrace);
    }

    return Padding(
      padding: const EdgeInsets.only(top: 6, left: 116),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHighest.withValues(
                alpha: 0.5,
              ),
              borderRadius: BorderRadius.circular(6),
            ),
            child: SelectableText(
              buffer.isEmpty ? entry.raw : buffer.toString(),
              style: const TextStyle(fontFamily: 'monospace', fontSize: 11),
            ),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: onCopy,
              icon: const Icon(Icons.copy, size: 16),
              label: const Text('Copy'),
            ),
          ),
        ],
      ),
    );
  }

  static String _two(int value) => value.toString().padLeft(2, '0');

  static Color _colorFor(Level level, ThemeData theme) {
    if (level >= Level.SHOUT) return Colors.purple;
    if (level >= Level.SEVERE) return theme.colorScheme.error;
    if (level >= Level.WARNING) return Colors.orange;
    if (level >= Level.INFO) return Colors.blue;
    if (level >= Level.FINE) return theme.hintColor;
    return theme.disabledColor;
  }
}
