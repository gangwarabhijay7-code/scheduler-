import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:intl/intl.dart';

import '../../../../core/database/database.dart';
import '../../../../core/theme/app_theme.dart';

/// A day planner: hours run top to bottom (morning at the top, night at the bottom)
/// and each time block is drawn at its time, as tall as it lasts.
class TimeChart extends StatefulWidget {
  const TimeChart({
    super.key,
    required this.date,
    required this.blocks,
    required this.onBlockTap,
    required this.onBlockComplete,
    required this.onAddAt,
    required this.onBlockMove,
  });

  final DateTime date;
  final List<TimeBlock> blocks;
  final void Function(TimeBlock block) onBlockTap;
  final void Function(TimeBlock block, bool completed) onBlockComplete;
  final void Function(int hour) onAddAt;

  /// Called when a block was moved (press and hold, then drag) or resized (drag its bottom edge).
  final void Function(TimeBlock block, DateTime start, DateTime end) onBlockMove;

  @override
  State<TimeChart> createState() => _TimeChartState();
}

class _Placed {
  _Placed(this.block, this.start, this.end);

  final TimeBlock block;
  final DateTime start;
  final DateTime end;
  int column = 0;
  int columns = 1;
}

enum _DragMode { move, resize }

class _Drag {
  _Drag(this.block, this.mode, this.grabMinutes)
      : start = block.startTime,
        end = block.endTime;

  final TimeBlock block;
  final _DragMode mode;
  final int grabMinutes;
  DateTime start;
  DateTime end;
}

class _TimeChartState extends State<TimeChart> {
  static const double _hourHeight = 64;
  static const double _gutter = 58;

  late final ScrollController _scroll;
  final GlobalKey _stackKey = GlobalKey();
  final GlobalKey _viewportKey = GlobalKey();
  final Map<String, (DateTime, DateTime)> _pending = {};
  _Drag? _drag;
  Offset _pointer = Offset.zero;
  Timer? _autoScroll;
  Timer? _clock;
  DateTime _now = DateTime.now();

  bool _sameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;

  double get _startOffset {
    final hour = _sameDay(widget.date, DateTime.now()) ? DateTime.now().hour - 1 : 6;
    return hour.clamp(0, 18).toInt() * _hourHeight;
  }

  @override
  void initState() {
    super.initState();
    _scroll = ScrollController(initialScrollOffset: _startOffset);
    _clock = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
  }

  DateTime get _dayStart => DateTime(widget.date.year, widget.date.month, widget.date.day);

  DateTime _at(int minutes) => DateTime(widget.date.year, widget.date.month, widget.date.day, 0, minutes);

  int _minutesAt(Offset global) {
    final box = _stackKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null) return 0;
    return (box.globalToLocal(global).dy / _hourHeight * 60).round();
  }

  int _snap(int minutes) => (minutes / 15).round() * 15;

  void _beginDrag(TimeBlock block, _DragMode mode, Offset global) {
    final startMinutes = block.startTime.difference(_dayStart).inMinutes;
    _drag = _Drag(block, mode, _minutesAt(global) - startMinutes);
    _pointer = global;
    _autoScroll?.cancel();
    _autoScroll = Timer.periodic(const Duration(milliseconds: 16), (_) => _edgeScroll());
    HapticFeedback.mediumImpact();
    setState(() {});
  }

  void _updateDrag(Offset global) {
    _pointer = global;
    _recompute();
  }

  void _recompute() {
    final d = _drag;
    if (d == null) return;
    final pointerMinutes = _minutesAt(_pointer);
    var start = d.block.startTime;
    var end = d.block.endTime;
    if (d.mode == _DragMode.move) {
      final length = d.block.endTime.difference(d.block.startTime).inMinutes;
      final s = _snap(pointerMinutes - d.grabMinutes).clamp(0, 24 * 60 - length).toInt();
      start = _at(s);
      end = _at(s + length);
    } else {
      final startMinutes = d.block.startTime.difference(_dayStart).inMinutes;
      end = _at(_snap(pointerMinutes).clamp(startMinutes + 15, 24 * 60).toInt());
    }
    if (start != d.start || end != d.end) {
      HapticFeedback.selectionClick();
      setState(() {
        d.start = start;
        d.end = end;
      });
    }
  }

  /// Scrolls the chart while a block is held near the top or bottom edge.
  void _edgeScroll() {
    final box = _viewportKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || _drag == null || !_scroll.hasClients) return;
    final top = box.localToGlobal(Offset.zero).dy;
    final bottom = top + box.size.height;
    const edge = 56.0;
    var speed = 0.0;
    if (_pointer.dy < top + edge) {
      speed = -(top + edge - _pointer.dy) / edge * 14;
    } else if (_pointer.dy > bottom - edge) {
      speed = (_pointer.dy - (bottom - edge)) / edge * 14;
    }
    if (speed == 0) return;
    final target = (_scroll.offset + speed).clamp(0.0, _scroll.position.maxScrollExtent).toDouble();
    if (target != _scroll.offset) {
      _scroll.jumpTo(target);
      _recompute();
    }
  }

  void _endDrag({required bool commit}) {
    final d = _drag;
    _autoScroll?.cancel();
    _autoScroll = null;
    if (d != null && commit && (d.start != d.block.startTime || d.end != d.block.endTime)) {
      _pending[d.block.id] = (d.start, d.end);
      widget.onBlockMove(d.block, d.start, d.end);
    }
    setState(() => _drag = null);
  }

  @override
  void didUpdateWidget(TimeChart old) {
    super.didUpdateWidget(old);
    if (!identical(old.blocks, widget.blocks)) _pending.clear();
    if (!_sameDay(old.date, widget.date) && _scroll.hasClients) {
      _scroll.jumpTo(_startOffset.clamp(0, _scroll.position.maxScrollExtent).toDouble());
    }
  }

  @override
  void dispose() {
    _clock?.cancel();
    _autoScroll?.cancel();
    _scroll.dispose();
    super.dispose();
  }

  Color _blockColor(TimeBlock block, ColorScheme scheme) {
    final hex = block.color;
    if (hex != null && hex.startsWith('#') && hex.length == 7) {
      final value = int.tryParse(hex.substring(1), radix: 16);
      if (value != null) return Color(0xFF000000 | value);
    }
    return scheme.primary;
  }

  List<_Placed> _layout(DateTime dayStart, DateTime dayEnd) {
    final items = <_Placed>[];
    for (final b in widget.blocks) {
      if (_drag?.block.id == b.id) continue;
      final times = _pending[b.id];
      final bStart = times?.$1 ?? b.startTime;
      final bEnd = times?.$2 ?? b.endTime;
      final s = bStart.isBefore(dayStart) ? dayStart : bStart;
      var e = bEnd.isAfter(dayEnd) ? dayEnd : bEnd;
      if (!e.isAfter(s)) e = s.add(const Duration(minutes: 15));
      items.add(_Placed(b, s, e));
    }
    items.sort((a, b) => a.start.compareTo(b.start));

    var cluster = <_Placed>[];
    DateTime? clusterEnd;
    void flush() {
      final columnEnds = <DateTime>[];
      for (final item in cluster) {
        var col = columnEnds.indexWhere((end) => !end.isAfter(item.start));
        if (col == -1) {
          columnEnds.add(item.end);
          col = columnEnds.length - 1;
        } else {
          columnEnds[col] = item.end;
        }
        item.column = col;
      }
      for (final item in cluster) {
        item.columns = columnEnds.length;
      }
    }

    for (final item in items) {
      if (clusterEnd != null && !item.start.isBefore(clusterEnd)) {
        flush();
        cluster = <_Placed>[];
        clusterEnd = null;
      }
      cluster.add(item);
      if (clusterEnd == null || item.end.isAfter(clusterEnd)) clusterEnd = item.end;
    }
    flush();
    return items;
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final text = context.text;
    final dayStart = DateTime(widget.date.year, widget.date.month, widget.date.day);
    final dayEnd = dayStart.add(const Duration(days: 1));
    final placed = _layout(dayStart, dayEnd);
    final isToday = _sameDay(widget.date, _now);

    return SingleChildScrollView(
      key: _viewportKey,
      controller: _scroll,
      padding: const EdgeInsets.only(bottom: 88),
      child: SizedBox(
        height: 24 * _hourHeight,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final trackWidth = constraints.maxWidth - _gutter - 12;
            return Stack(
              key: _stackKey,
              children: [
                // Hour rows: labels, lines, and a soft tint for night hours
                for (var h = 0; h < 24; h++)
                  Positioned(
                    top: h * _hourHeight,
                    left: 0,
                    right: 0,
                    height: _hourHeight,
                    child: Container(
                      decoration: BoxDecoration(
                        color: (h < 6 || h >= 21) ? colors.onSurface.withAlpha(10) : null,
                        border: Border(top: BorderSide(color: colors.outline.withAlpha(120))),
                      ),
                      child: Align(
                        alignment: Alignment.topLeft,
                        child: SizedBox(
                          width: _gutter,
                          child: Padding(
                            padding: const EdgeInsets.only(left: 12, top: 4),
                            child: Text(
                              DateFormat.j().format(DateTime(2000, 1, 1, h)),
                              style: text.labelSmall?.copyWith(color: colors.onSurfaceVariant),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                // Tap an empty spot to add a block at that hour
                Positioned.fill(
                  left: _gutter,
                  child: GestureDetector(
                    behavior: HitTestBehavior.translucent,
                    onTapUp: (details) => widget.onAddAt((details.localPosition.dy / _hourHeight).floor().clamp(0, 23).toInt()),
                  ),
                ),
                // The blocks
                for (final p in placed) _buildBlock(p, dayStart, dayEnd, trackWidth, colors, text),
                if (_drag != null) _buildGhost(_drag!, dayStart, trackWidth, colors, text),
                // "Now" line
                if (isToday)
                  Positioned(
                    top: (_now.hour * 60 + _now.minute) / 60 * _hourHeight - 4,
                    left: _gutter - 5,
                    right: 0,
                    child: IgnorePointer(
                      child: Row(
                        children: [
                          Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(color: colors.error, shape: BoxShape.circle),
                          ),
                          Expanded(child: Container(height: 2, color: colors.error)),
                        ],
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildGhost(_Drag d, DateTime dayStart, double trackWidth, ColorScheme colors, TextTheme text) {
    final base = _blockColor(d.block, colors);
    final onColor = ThemeData.estimateBrightnessForColor(base) == Brightness.dark ? Colors.white : Colors.black87;
    final top = d.start.difference(dayStart).inMinutes / 60 * _hourHeight;
    final height = (d.end.difference(d.start).inMinutes / 60 * _hourHeight).clamp(28, 24 * _hourHeight).toDouble();
    return Positioned(
      top: top + 1,
      left: _gutter + 2,
      width: trackWidth - 4,
      height: height - 2,
      child: IgnorePointer(
        child: Material(
          elevation: 8,
          color: base,
          borderRadius: BorderRadius.circular(8),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 4, 8, 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  d.block.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: text.labelLarge?.copyWith(color: onColor, fontWeight: FontWeight.w600),
                ),
                if (height >= 46)
                  Text(
                    '${DateFormat.jm().format(d.start)} - ${DateFormat.jm().format(d.end)}',
                    style: text.labelSmall?.copyWith(color: onColor.withAlpha(230)),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBlock(_Placed p, DateTime dayStart, DateTime dayEnd, double trackWidth, ColorScheme colors, TextTheme text) {
    final block = p.block;
    final top = p.start.difference(dayStart).inMinutes / 60 * _hourHeight;
    final height = (p.end.difference(p.start).inMinutes / 60 * _hourHeight).clamp(28, 24 * _hourHeight).toDouble();
    final columnWidth = trackWidth / p.columns;
    final base = _blockColor(block, colors);
    final background = block.isCompleted ? base.withAlpha(110) : base;
    final onColor = ThemeData.estimateBrightnessForColor(base) == Brightness.dark ? Colors.white : Colors.black87;
    final timeRange = '${DateFormat.jm().format(p.start)} - ${DateFormat.jm().format(p.end)}';
    final canDrag = !block.startTime.isBefore(dayStart) && !block.endTime.isAfter(dayEnd);

    return Positioned(
      top: top + 1,
      left: _gutter + p.column * columnWidth + 2,
      width: columnWidth - 4,
      height: height - 2,
      child: GestureDetector(
        onLongPressStart: canDrag ? (d) => _beginDrag(block, _DragMode.move, d.globalPosition) : null,
        onLongPressMoveUpdate: canDrag ? (d) => _updateDrag(d.globalPosition) : null,
        onLongPressEnd: canDrag ? (_) => _endDrag(commit: true) : null,
        child: Material(
        color: background,
        borderRadius: BorderRadius.circular(8),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => widget.onBlockTap(block),
          child: Stack(children: [
            Padding(
            padding: const EdgeInsets.fromLTRB(8, 4, 2, 4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        block.title,
                        maxLines: height >= 56 ? 2 : 1,
                        overflow: TextOverflow.ellipsis,
                        style: text.labelLarge?.copyWith(
                          color: onColor,
                          fontWeight: FontWeight.w600,
                          decoration: block.isCompleted ? TextDecoration.lineThrough : null,
                        ),
                      ),
                      if (height >= 46)
                        Text(
                          timeRange,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: text.labelSmall?.copyWith(color: onColor.withAlpha(220)),
                        ),
                    ],
                  ),
                ),
                InkWell(
                  onTap: () => widget.onBlockComplete(block, !block.isCompleted),
                  customBorder: const CircleBorder(),
                  child: Padding(
                    padding: const EdgeInsets.all(2),
                    child: Icon(
                      block.isCompleted ? Icons.check_circle : Icons.radio_button_unchecked,
                      size: 20,
                      color: onColor,
                    ),
                  ),
                ),
              ],
            ),
          ),
            if (canDrag && height >= 40)
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                height: 16,
                child: GestureDetector(
                  behavior: HitTestBehavior.translucent,
                  onVerticalDragStart: (d) => _beginDrag(block, _DragMode.resize, d.globalPosition),
                  onVerticalDragUpdate: (d) => _updateDrag(d.globalPosition),
                  onVerticalDragEnd: (_) => _endDrag(commit: true),
                  onVerticalDragCancel: () => _endDrag(commit: false),
                  child: Center(
                    child: Container(
                      width: 28,
                      height: 4,
                      decoration: BoxDecoration(color: onColor.withAlpha(140), borderRadius: BorderRadius.circular(2)),
                    ),
                  ),
                ),
              ),
          ]),
        ),
        ),
      ),
    );
  }
}
