import 'dart:async';

import 'package:material_ui/material_ui.dart';

void main() => runApp(const AlarmClockApp());

const ink = Color(0xFF111612);
const panel = Color(0xFF1A211B);
const muted = Color(0xFF9BA69D);
const lime = Color(0xFFC9F36A);

class AlarmClockApp extends StatelessWidget {
  const AlarmClockApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Alarm Clock',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          brightness: Brightness.dark,
          scaffoldBackgroundColor: ink,
          colorScheme: const ColorScheme.dark(
            primary: lime,
            surface: panel,
            onPrimary: ink,
          ),
          useMaterial3: true,
          fontFamily: 'Roboto',
        ),
        home: const AlarmHomePage(),
      );
}

class Alarm {
  Alarm({required this.time, required this.label, required this.days, this.enabled = true});
  TimeOfDay time;
  String label;
  Set<int> days;
  bool enabled;
}

class AlarmHomePage extends StatefulWidget {
  const AlarmHomePage({super.key});

  @override
  State<AlarmHomePage> createState() => _AlarmHomePageState();
}

class _AlarmHomePageState extends State<AlarmHomePage> {
  late DateTime now;
  late final Timer ticker;
  final List<Alarm> alarms = [
    Alarm(time: const TimeOfDay(hour: 6, minute: 30), label: 'Early start', days: {1, 2, 3, 4, 5}),
    Alarm(time: const TimeOfDay(hour: 7, minute: 15), label: 'Slow morning', days: {6, 7}, enabled: false),
  ];

  @override
  void initState() {
    super.initState();
    now = DateTime.now();
    ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => now = DateTime.now());
    });
  }

  @override
  void dispose() {
    ticker.cancel();
    super.dispose();
  }

  String get _time => '${_two(now.hour % 12 == 0 ? 12 : now.hour % 12)}:${_two(now.minute)}';
  String get _period => now.hour < 12 ? 'AM' : 'PM';
  String get _date => '${_weekday(now.weekday)}, ${_month(now.month)} ${now.day}';

  Alarm? get _nextAlarm {
    final enabled = alarms.where((a) => a.enabled).toList();
    if (enabled.isEmpty) return null;
    enabled.sort((a, b) => _until(a).compareTo(_until(b)));
    return enabled.first;
  }

  Duration _until(Alarm alarm) {
    for (var offset = 0; offset < 8; offset++) {
      final day = (now.weekday - 1 + offset) % 7 + 1;
      if (alarm.days.isNotEmpty && !alarm.days.contains(day)) continue;
      final candidate = DateTime(now.year, now.month, now.day + offset, alarm.time.hour, alarm.time.minute);
      if (candidate.isAfter(now)) return candidate.difference(now);
    }
    return const Duration(days: 365);
  }

  String _untilText(Alarm alarm) {
    final duration = _until(alarm);
    final hours = duration.inHours;
    final minutes = duration.inMinutes % 60;
    if (hours == 0) return 'in ${minutes}m';
    if (hours < 24) return 'in ${hours}h ${minutes}m';
    return 'tomorrow';
  }

  String _alarmTime(TimeOfDay time) => '${_two(time.hourOfPeriod == 0 ? 12 : time.hourOfPeriod)}:${_two(time.minute)}';

  Future<void> _addAlarm({Alarm? existing}) async {
    final result = await showModalBottomSheet<Alarm>(
      context: context,
      isScrollControlled: true,
      backgroundColor: panel,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (_) => AlarmEditor(alarm: existing),
    );
    if (result == null || !mounted) return;
    setState(() {
      if (existing == null) {
        alarms.add(result);
      } else {
        existing.time = result.time;
        existing.label = result.label;
        existing.days = result.days;
        existing.enabled = result.enabled;
      }
      alarms.sort((a, b) => _until(a).compareTo(_until(b)));
    });
  }

  @override
  Widget build(BuildContext context) {
    final next = _nextAlarm;
    return Scaffold(
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
              sliver: SliverList.list(children: [
                Row(children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(color: panel, borderRadius: BorderRadius.circular(14)),
                    child: const Icon(Icons.alarm_rounded, color: lime, size: 23),
                  ),
                  const SizedBox(width: 12),
                  const Text('DAYBREAK', style: TextStyle(fontSize: 13, letterSpacing: 2.2, fontWeight: FontWeight.w700)),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
                    decoration: BoxDecoration(color: panel, borderRadius: BorderRadius.circular(30)),
                    child: Row(children: [
                      const Icon(Icons.wb_sunny_outlined, color: lime, size: 15),
                      const SizedBox(width: 6),
                      Text(_date, style: const TextStyle(color: muted, fontSize: 11, fontWeight: FontWeight.w600)),
                    ]),
                  ),
                ]),
                const SizedBox(height: 32),
                const Text('Good morning,', style: TextStyle(color: muted, fontSize: 16)),
                const SizedBox(height: 4),
                const Text('make today yours.', style: TextStyle(fontSize: 29, fontWeight: FontWeight.w600, letterSpacing: -0.8)),
                const SizedBox(height: 22),
                _ClockCard(time: _time, period: _period, next: next, nextText: next == null ? 'No alarms are set' : '${_alarmTime(next.time)} ${next.time.period.name.toUpperCase()}  ·  ${_untilText(next)}'),
                const SizedBox(height: 29),
                Row(children: [
                  const Text('Your alarms', style: TextStyle(fontSize: 21, fontWeight: FontWeight.w600, letterSpacing: -0.4)),
                  const SizedBox(width: 9),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(color: panel, borderRadius: BorderRadius.circular(20)),
                    child: Text('${alarms.length}', style: const TextStyle(color: muted, fontSize: 12)),
                  ),
                  const Spacer(),
                  TextButton.icon(
                    onPressed: () => _addAlarm(),
                    icon: const Icon(Icons.add, size: 18),
                    label: const Text('Add alarm'),
                    style: TextButton.styleFrom(foregroundColor: lime, textStyle: const TextStyle(fontWeight: FontWeight.w600)),
                  ),
                ]),
                const SizedBox(height: 12),
                if (alarms.isEmpty)
                  _EmptyAlarms(onAdd: () => _addAlarm())
                else
                  ...alarms.map((alarm) => Padding(
                        padding: const EdgeInsets.only(bottom: 11),
                        child: _AlarmTile(
                          alarm: alarm,
                          timeText: _alarmTime(alarm.time),
                          period: alarm.time.period.name.toUpperCase(),
                          onToggle: (value) => setState(() => alarm.enabled = value),
                          onEdit: () => _addAlarm(existing: alarm),
                          onDelete: () => setState(() => alarms.remove(alarm)),
                        ),
                      )),
                const SizedBox(height: 18),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(color: const Color(0xFF20291D), borderRadius: BorderRadius.circular(18), border: Border.all(color: const Color(0xFF313C29))),
                  child: Row(children: [
                    Container(width: 36, height: 36, decoration: BoxDecoration(color: lime.withValues(alpha: .12), borderRadius: BorderRadius.circular(12)), child: const Icon(Icons.nightlight_round, color: lime, size: 18)),
                    const SizedBox(width: 12),
                    const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('A softer way to wake up', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                      SizedBox(height: 3),
                      Text('Build a calmer morning routine.', style: TextStyle(color: muted, fontSize: 11)),
                    ])),
                    const Icon(Icons.arrow_forward_ios_rounded, color: muted, size: 14),
                  ]),
                ),
                const SizedBox(height: 20),
                const Center(child: Text('Sleep well. Wake up ready.', style: TextStyle(color: Color(0xFF68736A), fontSize: 11, letterSpacing: .3))),
              ]),
            ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _addAlarm(),
        backgroundColor: lime,
        foregroundColor: ink,
        elevation: 4,
        child: const Icon(Icons.add_rounded, size: 30),
      ),
    );
  }
}

class _ClockCard extends StatelessWidget {
  const _ClockCard({required this.time, required this.period, required this.next, required this.nextText});
  final String time;
  final String period;
  final Alarm? next;
  final String nextText;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(23, 24, 23, 19),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(26),
          gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF293426), Color(0xFF19221B)]),
          border: Border.all(color: const Color(0xFF374332)),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Icon(Icons.access_time_rounded, color: lime, size: 16),
            const SizedBox(width: 7),
            const Text('LOCAL TIME', style: TextStyle(color: muted, fontSize: 10, letterSpacing: 1.5, fontWeight: FontWeight.w600)),
            const Spacer(),
            Container(width: 7, height: 7, decoration: const BoxDecoration(color: lime, shape: BoxShape.circle)),
            const SizedBox(width: 6),
            const Text('LIVE', style: TextStyle(color: lime, fontSize: 10, letterSpacing: 1.3, fontWeight: FontWeight.w700)),
          ]),
          const SizedBox(height: 16),
          Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text(time, style: const TextStyle(fontSize: 63, height: 1, letterSpacing: -3.5, fontWeight: FontWeight.w300, fontFeatures: [FontFeature.tabularFigures()])),
            Padding(padding: const EdgeInsets.only(left: 9, bottom: 8), child: Text(period, style: const TextStyle(color: lime, fontSize: 15, fontWeight: FontWeight.w600))),
          ]),
          const SizedBox(height: 20),
          Container(height: 1, color: Colors.white.withValues(alpha: .09)),
          const SizedBox(height: 14),
          Row(children: [
            const Icon(Icons.notifications_active_outlined, color: muted, size: 16),
            const SizedBox(width: 8),
            const Text('NEXT ALARM', style: TextStyle(color: muted, fontSize: 10, letterSpacing: 1.1, fontWeight: FontWeight.w600)),
            const Spacer(),
            Text(nextText, style: TextStyle(color: next == null ? muted : lime, fontSize: 12, fontWeight: FontWeight.w600)),
          ]),
        ]),
      );
}

class _AlarmTile extends StatelessWidget {
  const _AlarmTile({required this.alarm, required this.timeText, required this.period, required this.onToggle, required this.onEdit, required this.onDelete});
  final Alarm alarm;
  final String timeText;
  final String period;
  final ValueChanged<bool> onToggle;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  String get dayText {
    if (alarm.days.isEmpty) return 'Once';
    if (alarm.days.length == 7) return 'Every day';
    if (alarm.days.length == 5 && alarm.days.containsAll({1, 2, 3, 4, 5})) return 'Weekdays';
    if (alarm.days.length == 2 && alarm.days.containsAll({6, 7})) return 'Weekends';
    const short = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
    return alarm.days.map((d) => short[d - 1]).join('  ');
  }

  @override
  Widget build(BuildContext context) => Material(
        color: panel,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onEdit,
          onLongPress: onDelete,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(17, 15, 12, 15),
            child: Row(children: [
              Container(width: 40, height: 40, decoration: BoxDecoration(color: alarm.enabled ? lime.withValues(alpha: .12) : const Color(0xFF252D26), borderRadius: BorderRadius.circular(14)), child: Icon(Icons.alarm_rounded, color: alarm.enabled ? lime : const Color(0xFF69736A), size: 20)),
              const SizedBox(width: 13),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  Text(timeText, style: TextStyle(color: alarm.enabled ? Colors.white : const Color(0xFF758078), fontSize: 27, height: 1.1, letterSpacing: -1, fontWeight: FontWeight.w500, fontFeatures: const [FontFeature.tabularFigures()])),
                  const SizedBox(width: 5),
                  Padding(padding: const EdgeInsets.only(bottom: 3), child: Text(period, style: TextStyle(color: alarm.enabled ? lime : muted, fontSize: 11, fontWeight: FontWeight.w600))),
                ]),
                const SizedBox(height: 4),
                Text('${alarm.label}  ·  $dayText', style: const TextStyle(color: muted, fontSize: 11), overflow: TextOverflow.ellipsis),
              ])),
              Switch(value: alarm.enabled, onChanged: onToggle, activeTrackColor: lime, activeThumbColor: ink, inactiveTrackColor: const Color(0xFF343C36), inactiveThumbColor: const Color(0xFF939B94)),
              PopupMenuButton<String>(
                icon: const Icon(Icons.more_vert, size: 19, color: muted),
                color: const Color(0xFF28302A),
                onSelected: (value) => value == 'edit' ? onEdit() : onDelete(),
                itemBuilder: (_) => const [PopupMenuItem(value: 'edit', child: Text('Edit alarm')), PopupMenuItem(value: 'delete', child: Text('Delete'))],
              ),
            ]),
          ),
        ),
      );
}

class _EmptyAlarms extends StatelessWidget {
  const _EmptyAlarms({required this.onAdd});
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(color: panel, borderRadius: BorderRadius.circular(20)),
        child: Column(children: [
          const Icon(Icons.alarm_off_rounded, color: muted, size: 28),
          const SizedBox(height: 9),
          const Text('No alarms yet', style: TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 4),
          const Text('Set one to make tomorrow easier.', style: TextStyle(color: muted, fontSize: 12)),
          const SizedBox(height: 12),
          TextButton(onPressed: onAdd, child: const Text('Create an alarm')),
        ]),
      );
}

class AlarmEditor extends StatefulWidget {
  const AlarmEditor({super.key, this.alarm});
  final Alarm? alarm;

  @override
  State<AlarmEditor> createState() => _AlarmEditorState();
}

class _AlarmEditorState extends State<AlarmEditor> {
  late TimeOfDay time;
  late Set<int> days;
  late TextEditingController label;
  late bool enabled;

  @override
  void initState() {
    super.initState();
    time = widget.alarm?.time ?? TimeOfDay.now();
    days = Set.of(widget.alarm?.days ?? {});
    label = TextEditingController(text: widget.alarm?.label ?? 'Wake up');
    enabled = widget.alarm?.enabled ?? true;
  }

  @override
  void dispose() {
    label.dispose();
    super.dispose();
  }

  String get timeText => '${_two(time.hourOfPeriod == 0 ? 12 : time.hourOfPeriod)}:${_two(time.minute)}';

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.fromLTRB(24, 13, 24, 24 + MediaQuery.viewInsetsOf(context).bottom),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Center(child: Container(width: 38, height: 4, decoration: BoxDecoration(color: const Color(0xFF505950), borderRadius: BorderRadius.circular(4)))),
          const SizedBox(height: 23),
          Row(children: [
            Text(widget.alarm == null ? 'New alarm' : 'Edit alarm', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w600)),
            const Spacer(),
            IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close, color: muted)),
          ]),
          const SizedBox(height: 4),
          Center(child: GestureDetector(
            onTap: () async {
              final picked = await showTimePicker(context: context, initialTime: time, builder: (context, child) => Theme(data: ThemeData.dark().copyWith(colorScheme: const ColorScheme.dark(primary: lime, onPrimary: ink, surface: panel, onSurface: Colors.white)), child: child!));
              if (picked != null) setState(() => time = picked);
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 13),
              decoration: BoxDecoration(color: const Color(0xFF252E26), borderRadius: BorderRadius.circular(18)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Text(timeText, style: const TextStyle(fontSize: 44, height: 1.1, fontWeight: FontWeight.w400, letterSpacing: -2, fontFeatures: [FontFeature.tabularFigures()])),
                const SizedBox(width: 9),
                Text(time.period.name.toUpperCase(), style: const TextStyle(color: lime, fontSize: 14, fontWeight: FontWeight.w700)),
                const SizedBox(width: 12),
                const Icon(Icons.edit_outlined, color: muted, size: 17),
              ]),
            ),
          )),
          const SizedBox(height: 21),
          const Text('REPEAT', style: TextStyle(color: muted, fontSize: 10, letterSpacing: 1.3, fontWeight: FontWeight.w700)),
          const SizedBox(height: 10),
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: List.generate(7, (index) {
            final day = index + 1;
            const labels = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
            final selected = days.contains(day);
            return GestureDetector(
              onTap: () => setState(() => selected ? days.remove(day) : days.add(day)),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                width: 38,
                height: 38,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: selected ? lime : const Color(0xFF252E26), shape: BoxShape.circle),
                child: Text(labels[index], style: TextStyle(color: selected ? ink : muted, fontSize: 12, fontWeight: FontWeight.w700)),
              ),
            );
          })),
          const SizedBox(height: 19),
          TextField(
            controller: label,
            style: const TextStyle(fontSize: 14),
            decoration: InputDecoration(
              labelText: 'Alarm label',
              labelStyle: const TextStyle(color: muted, fontSize: 13),
              prefixIcon: const Icon(Icons.edit_note_rounded, color: muted, size: 20),
              filled: true,
              fillColor: const Color(0xFF252E26),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
              contentPadding: const EdgeInsets.symmetric(vertical: 13, horizontal: 15),
            ),
          ),
          const SizedBox(height: 13),
          SwitchListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 4),
            title: const Text('Alarm enabled', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500)),
            subtitle: const Text('Turn this alarm on or off', style: TextStyle(color: muted, fontSize: 11)),
            value: enabled,
            activeTrackColor: lime,
            activeThumbColor: ink,
            onChanged: (value) => setState(() => enabled = value),
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            height: 52,
            child: FilledButton(
              style: FilledButton.styleFrom(backgroundColor: lime, foregroundColor: ink, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15))),
              onPressed: () => Navigator.pop(context, Alarm(time: time, label: label.text.trim().isEmpty ? 'Alarm' : label.text.trim(), days: days, enabled: enabled)),
              child: Text(widget.alarm == null ? 'Save alarm' : 'Update alarm', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
            ),
          ),
        ]),
      );
}

String _two(int value) => value.toString().padLeft(2, '0');
String _weekday(int value) => const ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'][value - 1];
String _month(int value) => const ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'][value - 1];
