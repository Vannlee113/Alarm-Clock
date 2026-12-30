import 'dart:async';
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';
import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';

void main() => runApp(const AlarmClockApp());

const muted = Color(0xFFA9A1B2);

class _AppPalette {
  const _AppPalette({
    required this.accent,
    required this.background,
    required this.panel,
    required this.card,
    required this.field,
    required this.border,
  });

  final Color accent;
  final Color background;
  final Color panel;
  final Color card;
  final Color field;
  final Color border;
}

const appPalettes = <String, _AppPalette>{
  'Lime': _AppPalette(
    accent: Color(0xFFC9F36A),
    background: Color(0xFF10130F),
    panel: Color(0xFF1A2018),
    card: Color(0xFF20291D),
    field: Color(0xFF252E26),
    border: Color(0xFF313C29),
  ),
  'Sky': _AppPalette(
    accent: Color(0xFF79D9FF),
    background: Color(0xFF0D1319),
    panel: Color(0xFF151D26),
    card: Color(0xFF192633),
    field: Color(0xFF202D3A),
    border: Color(0xFF2D3E4D),
  ),
  'Coral': _AppPalette(
    accent: Color(0xFFFF987A),
    background: Color(0xFF160F0F),
    panel: Color(0xFF231816),
    card: Color(0xFF301E1B),
    field: Color(0xFF38231F),
    border: Color(0xFF4B2D27),
  ),
  'Purple': _AppPalette(
    accent: Color(0xFFB58AFF),
    background: Color(0xFF100D15),
    panel: Color(0xFF1B1721),
    card: Color(0xFF251B31),
    field: Color(0xFF282330),
    border: Color(0xFF3D2D4A),
  ),
  'Red': _AppPalette(
    accent: Color(0xFFFF5D73),
    background: Color(0xFF140D11),
    panel: Color(0xFF21161C),
    card: Color(0xFF2D1A24),
    field: Color(0xFF35202A),
    border: Color(0xFF49303B),
  ),
  'Orange': _AppPalette(
    accent: Color(0xFFFFB15C),
    background: Color(0xFF15100B),
    panel: Color(0xFF211A13),
    card: Color(0xFF2D2116),
    field: Color(0xFF35271A),
    border: Color(0xFF483523),
  ),
  'Yellow': _AppPalette(
    accent: Color(0xFFFFD45A),
    background: Color(0xFF151209),
    panel: Color(0xFF211C12),
    card: Color(0xFF2C2515),
    field: Color(0xFF362E1A),
    border: Color(0xFF4A4023),
  ),
  'Blue': _AppPalette(
    accent: Color(0xFF72A7FF),
    background: Color(0xFF0D111A),
    panel: Color(0xFF151C2A),
    card: Color(0xFF1A2638),
    field: Color(0xFF202D42),
    border: Color(0xFF2D405A),
  ),
};
final ValueNotifier<_AppPalette> _appPalette = ValueNotifier<_AppPalette>(
  appPalettes['Purple']!,
);
Color get ink => _appPalette.value.background;
Color get panel => _appPalette.value.panel;
const alarmSoundAssets = <String, String>{
  'Classic beeps': 'sounds/alarm.wav',
  'Gentle pulses': 'sounds/pulse.wav',
  'Bright chime': 'sounds/chime.wav',
};

class AlarmClockApp extends StatelessWidget {
  const AlarmClockApp({super.key});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<_AppPalette>(
    valueListenable: _appPalette,
    builder: (context, palette, _) => MaterialApp(
      title: 'Alarm Clock',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: palette.background,
        colorScheme: ColorScheme.dark(
          primary: palette.accent,
          surface: palette.panel,
          onPrimary: palette.background,
        ),
        useMaterial3: true,
        fontFamily: 'Roboto',
      ),
      home: const AlarmHomePage(),
    ),
  );
}

class Alarm {
  Alarm({
    required this.time,
    required this.label,
    required this.days,
    this.enabled = true,
    this.sound = 'Classic beeps',
    this.customSoundBytes,
  });
  TimeOfDay time;
  String label;
  Set<int> days;
  bool enabled;
  String sound;
  Uint8List? customSoundBytes;
}

class AlarmHomePage extends StatefulWidget {
  const AlarmHomePage({super.key});

  @override
  State<AlarmHomePage> createState() => _AlarmHomePageState();
}

class _AlarmHomePageState extends State<AlarmHomePage> {
  late DateTime now;
  late final Timer ticker;
  late final AudioPlayer alarmPlayer;
  Alarm? ringingAlarm;
  Alarm? snoozedAlarm;
  DateTime? snoozeUntil;
  DateTime? lastEvaluatedMinute;
  bool use24HourTime = false;
  bool vibrationEnabled = true;
  int snoozeMinutes = 9;
  String timeZone = 'Auto';
  String accentName = 'Purple';
  bool showSeconds = false;
  bool showNextAlarm = true;
  bool showAlarmDetails = true;
  String alarmDisplay = 'Full screen';
  final List<Alarm> alarms = [
    Alarm(
      time: const TimeOfDay(hour: 6, minute: 30),
      label: 'Early start',
      days: {1, 2, 3, 4, 5},
    ),
    Alarm(
      time: const TimeOfDay(hour: 7, minute: 15),
      label: 'Slow morning',
      days: {6, 7},
      enabled: false,
    ),
  ];

  @override
  void initState() {
    super.initState();
    alarmPlayer = AudioPlayer();
    now = _clockNow();
    ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      final current = _clockNow();
      setState(() => now = current);
      _checkAlarms(current);
    });
  }

  @override
  void dispose() {
    ticker.cancel();
    unawaited(alarmPlayer.dispose());
    super.dispose();
  }

  DateTime _minuteKey(DateTime date) => timeZone == 'UTC'
      ? DateTime.utc(date.year, date.month, date.day, date.hour, date.minute)
      : DateTime(date.year, date.month, date.day, date.hour, date.minute);

  void _checkAlarms(DateTime current) {
    if (ringingAlarm != null) return;
    if (snoozeUntil != null && !current.isBefore(snoozeUntil!)) {
      final alarm = snoozedAlarm;
      snoozedAlarm = null;
      snoozeUntil = null;
      if (alarm != null) unawaited(_ringAlarm(alarm));
      return;
    }
    final minute = _minuteKey(current);
    if (minute == lastEvaluatedMinute) return;
    lastEvaluatedMinute = minute;
    for (final alarm in alarms) {
      if (!alarm.enabled ||
          alarm.time.hour != current.hour ||
          alarm.time.minute != current.minute ||
          (alarm.days.isNotEmpty && !alarm.days.contains(current.weekday))) {
        continue;
      }
      if (alarm.days.isEmpty) setState(() => alarm.enabled = false);
      unawaited(_ringAlarm(alarm));
      return;
    }
  }

  Future<void> _testAlarmSound([
    String sound = 'Classic beeps',
    Uint8List? customSoundBytes,
  ]) async {
    await alarmPlayer.stop();
    await alarmPlayer.setReleaseMode(ReleaseMode.stop);
    await alarmPlayer.play(
      customSoundBytes == null
          ? AssetSource(alarmSoundAssets[sound]!)
          : BytesSource(customSoundBytes),
    );
  }

  Future<void> _ringAlarm(Alarm alarm) async {
    if (!mounted || ringingAlarm != null) return;
    setState(() => ringingAlarm = alarm);
    try {
      await alarmPlayer.setReleaseMode(ReleaseMode.loop);
      await alarmPlayer.play(
        alarm.customSoundBytes == null
            ? AssetSource(alarmSoundAssets[alarm.sound]!)
            : BytesSource(alarm.customSoundBytes!),
      );
    } catch (_) {
      // Keep the alarm controls available if a platform cannot start playback.
    }
    if (!mounted) return;
    if (alarmDisplay == 'Heads-up notification') {
      ScaffoldMessenger.of(context).showMaterialBanner(
        MaterialBanner(
          backgroundColor: panel,
          leading: Icon(
            Icons.alarm_rounded,
            color: Theme.of(context).colorScheme.primary,
          ),
          content: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Alarm ringing',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              Text('${alarm.label} · ${_alarmTime(alarm.time)}'),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => unawaited(_snoozeAlarm()),
              child: Text('Snooze $snoozeMinutes min'),
            ),
            FilledButton(
              onPressed: () => unawaited(_dismissAlarm()),
              child: const Text('Stop'),
            ),
          ],
        ),
      );
      return;
    }
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => Dialog.fullscreen(
        backgroundColor: ink,
        child: _RingingScreen(
          time: _alarmTime(alarm.time),
          period: use24HourTime ? '' : alarm.time.period.name.toUpperCase(),
          label: alarm.label,
          snoozeMinutes: snoozeMinutes,
          onSnooze: () async {
            await _snoozeAlarm();
            if (dialogContext.mounted) Navigator.of(dialogContext).pop();
          },
          onStop: () async {
            await _dismissAlarm();
            if (dialogContext.mounted) Navigator.of(dialogContext).pop();
          },
        ),
      ),
    );
  }

  Future<void> _dismissAlarm() async {
    snoozedAlarm = null;
    snoozeUntil = null;
    if (mounted) setState(() => ringingAlarm = null);
    await alarmPlayer.stop();
    if (mounted) ScaffoldMessenger.of(context).hideCurrentMaterialBanner();
  }

  Future<void> _snoozeAlarm() async {
    snoozedAlarm = ringingAlarm;
    snoozeUntil = _clockNow().add(Duration(minutes: snoozeMinutes));
    if (mounted) setState(() => ringingAlarm = null);
    await alarmPlayer.stop();
    if (mounted) ScaffoldMessenger.of(context).hideCurrentMaterialBanner();
  }

  String get _time => use24HourTime
      ? '${_two(now.hour)}:${_two(now.minute)}${showSeconds ? ':${_two(now.second)}' : ''}'
      : '${_two(now.hour % 12 == 0 ? 12 : now.hour % 12)}:${_two(now.minute)}${showSeconds ? ':${_two(now.second)}' : ''}';
  String get _period => now.hour < 12 ? 'AM' : 'PM';
  String get _greeting => now.hour < 12
      ? 'Good morning,'
      : now.hour < 17
      ? 'Good afternoon,'
      : 'Good evening,';
  String get _date =>
      '${_weekday(now.weekday)}, ${_month(now.month)} ${now.day}';

  DateTime _clockNow() =>
      timeZone == 'UTC' ? DateTime.now().toUtc() : DateTime.now();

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
      final candidate = timeZone == 'UTC'
          ? DateTime.utc(
              now.year,
              now.month,
              now.day + offset,
              alarm.time.hour,
              alarm.time.minute,
            )
          : DateTime(
              now.year,
              now.month,
              now.day + offset,
              alarm.time.hour,
              alarm.time.minute,
            );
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

  String _alarmTime(TimeOfDay time) => use24HourTime
      ? '${_two(time.hour)}:${_two(time.minute)}'
      : '${_two(time.hourOfPeriod == 0 ? 12 : time.hourOfPeriod)}:${_two(time.minute)}';

  Future<void> _openSettings() async {
    final preview = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: panel,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => _SettingsPanel(
        use24HourTime: use24HourTime,
        vibrationEnabled: vibrationEnabled,
        snoozeMinutes: snoozeMinutes,
        timeZone: timeZone,
        accentName: accentName,
        showSeconds: showSeconds,
        showNextAlarm: showNextAlarm,
        showAlarmDetails: showAlarmDetails,
        alarmDisplay: alarmDisplay,
        on24HourChanged: (value) => setState(() => use24HourTime = value),
        onVibrationChanged: (value) => setState(() => vibrationEnabled = value),
        onSnoozeChanged: (value) => setState(() => snoozeMinutes = value),
        onTimeZoneChanged: (value) => setState(() {
          timeZone = value;
          now = _clockNow();
        }),
        onAccentChanged: (value) => setState(() {
          accentName = value;
          _appPalette.value = appPalettes[value]!;
        }),
        onShowSecondsChanged: (value) => setState(() => showSeconds = value),
        onShowNextAlarmChanged: (value) =>
            setState(() => showNextAlarm = value),
        onShowAlarmDetailsChanged: (value) =>
            setState(() => showAlarmDetails = value),
        onAlarmDisplayChanged: (value) => setState(() => alarmDisplay = value),
        onTestSound: () => unawaited(_testAlarmSound()),
      ),
    );
    if (preview == true && mounted) await _previewAlarmDisplay();
  }

  Future<void> _previewAlarmDisplay() async {
    if (alarmDisplay == 'Full screen') {
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => Dialog.fullscreen(
          backgroundColor: ink,
          child: _RingingScreen(
            time: '06:30',
            period: use24HourTime ? '' : 'AM',
            label: 'Morning alarm',
            snoozeMinutes: snoozeMinutes,
            isPreview: true,
            onSnooze: () => Navigator.of(dialogContext).pop(),
            onStop: () => Navigator.of(dialogContext).pop(),
          ),
        ),
      );
      return;
    }

    final messenger = ScaffoldMessenger.of(context);
    messenger.showMaterialBanner(
      MaterialBanner(
        backgroundColor: panel,
        leading: Icon(
          Icons.alarm_rounded,
          color: Theme.of(context).colorScheme.primary,
        ),
        content: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Alarm ringing',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            Text('Morning alarm · 06:30'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: messenger.hideCurrentMaterialBanner,
            child: const Text('Dismiss preview'),
          ),
        ],
      ),
    );
    Timer(const Duration(seconds: 8), messenger.hideCurrentMaterialBanner);
  }

  Future<void> _addAlarm({Alarm? existing}) async {
    final result = await showModalBottomSheet<Alarm>(
      context: context,
      isScrollControlled: true,
      backgroundColor: panel,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => AlarmEditor(
        alarm: existing,
        use24HourTime: use24HourTime,
        onTestSound: (sound, bytes) => unawaited(_testAlarmSound(sound, bytes)),
      ),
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
        existing.sound = result.sound;
        existing.customSoundBytes = result.customSoundBytes;
      }
      alarms.sort((a, b) => _until(a).compareTo(_until(b)));
    });
  }

  @override
  Widget build(BuildContext context) {
    final palette = _appPalette.value;
    final accent = Theme.of(context).colorScheme.primary;
    final next = _nextAlarm;
    return Scaffold(
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
              sliver: SliverList.list(
                children: [
                  Row(
                    children: [
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: panel,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Icon(
                          Icons.alarm_rounded,
                          color: accent,
                          size: 23,
                        ),
                      ),
                      const SizedBox(width: 12),
                      const Text(
                        'DAYBREAK',
                        style: TextStyle(
                          fontSize: 13,
                          letterSpacing: 2.2,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const Spacer(),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 11,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: panel,
                          borderRadius: BorderRadius.circular(30),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.wb_sunny_outlined,
                              color: accent,
                              size: 15,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              _date,
                              style: const TextStyle(
                                color: muted,
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 7),
                      IconButton(
                        tooltip: 'Settings',
                        onPressed: _openSettings,
                        style: IconButton.styleFrom(
                          backgroundColor: panel,
                          foregroundColor: muted,
                          minimumSize: const Size(38, 38),
                          padding: EdgeInsets.zero,
                        ),
                        icon: const Icon(Icons.tune_rounded, size: 18),
                      ),
                    ],
                  ),
                  const SizedBox(height: 32),
                  Text(
                    _greeting,
                    style: const TextStyle(color: muted, fontSize: 16),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'make today yours.',
                    style: TextStyle(
                      fontSize: 29,
                      fontWeight: FontWeight.w600,
                      letterSpacing: -0.8,
                    ),
                  ),
                  const SizedBox(height: 22),
                  _ClockCard(
                    time: _time,
                    period: use24HourTime ? '' : _period,
                    next: next,
                    nextText: next == null
                        ? 'No alarms are set'
                        : '${_alarmTime(next.time)}${use24HourTime ? '' : ' ${next.time.period.name.toUpperCase()}'}  ·  ${_untilText(next)}',
                    showNextAlarm: showNextAlarm,
                    zoneLabel: timeZone == 'UTC'
                        ? 'UTC TIME'
                        : 'AUTO · ${now.timeZoneName.toUpperCase()}',
                  ),
                  const SizedBox(height: 29),
                  Row(
                    children: [
                      const Text(
                        'Your alarms',
                        style: TextStyle(
                          fontSize: 21,
                          fontWeight: FontWeight.w600,
                          letterSpacing: -0.4,
                        ),
                      ),
                      const SizedBox(width: 9),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: panel,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          '${alarms.length}',
                          style: const TextStyle(color: muted, fontSize: 12),
                        ),
                      ),
                      const Spacer(),
                      TextButton.icon(
                        onPressed: () => _addAlarm(),
                        icon: const Icon(Icons.add, size: 18),
                        label: const Text('Add alarm'),
                        style: TextButton.styleFrom(
                          foregroundColor: accent,
                          textStyle: const TextStyle(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (alarms.isEmpty)
                    _EmptyAlarms(onAdd: () => _addAlarm())
                  else
                    ...alarms.map(
                      (alarm) => Padding(
                        padding: const EdgeInsets.only(bottom: 11),
                        child: _AlarmTile(
                          alarm: alarm,
                          timeText: _alarmTime(alarm.time),
                          period: use24HourTime
                              ? ''
                              : alarm.time.period.name.toUpperCase(),
                          soundText: alarm.sound,
                          showDetails: showAlarmDetails,
                          onToggle: (value) =>
                              setState(() => alarm.enabled = value),
                          onEdit: () => _addAlarm(existing: alarm),
                          onDelete: () => setState(() => alarms.remove(alarm)),
                        ),
                      ),
                    ),
                  const SizedBox(height: 18),
                  Material(
                    color: Colors.transparent,
                    borderRadius: BorderRadius.circular(18),
                    child: InkWell(
                      onTap: _openSettings,
                      borderRadius: BorderRadius.circular(18),
                      child: Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: palette.card,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: palette.border),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                color: accent.withValues(alpha: .12),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Icon(
                                Icons.tune_rounded,
                                color: accent,
                                size: 18,
                              ),
                            ),
                            const SizedBox(width: 12),
                            const Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Make alarms yours',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  SizedBox(height: 3),
                                  Text(
                                    'Customize sound, snooze, and display.',
                                    style: TextStyle(
                                      color: muted,
                                      fontSize: 11,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const Icon(
                              Icons.arrow_forward_ios_rounded,
                              color: muted,
                              size: 14,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  const Center(
                    child: Text(
                      'Sleep well. Wake up ready.',
                      style: TextStyle(
                        color: Color(0xFF8B8294),
                        fontSize: 11,
                        letterSpacing: .3,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _addAlarm(),
        tooltip: 'New alarm',
        backgroundColor: Theme.of(context).colorScheme.primary,
        foregroundColor: ink,
        elevation: 4,
        child: const Icon(Icons.add_rounded, size: 30),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
    );
  }
}

class _RingingScreen extends StatefulWidget {
  const _RingingScreen({
    required this.time,
    required this.period,
    required this.label,
    required this.snoozeMinutes,
    required this.onSnooze,
    required this.onStop,
    this.isPreview = false,
  });

  final String time;
  final String period;
  final String label;
  final int snoozeMinutes;
  final bool isPreview;
  final VoidCallback onSnooze;
  final VoidCallback onStop;

  @override
  State<_RingingScreen> createState() => _RingingScreenState();
}

class _RingingScreenState extends State<_RingingScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController pulse;

  @override
  void initState() {
    super.initState();
    pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = _appPalette.value;
    final accent = Theme.of(context).colorScheme.primary;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [palette.card, palette.background, palette.panel],
        ),
      ),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 14, 24, 22),
          child: Column(
            children: [
              Row(
                children: [
                  Icon(Icons.alarm_on_rounded, color: accent, size: 20),
                  const SizedBox(width: 8),
                  const Text(
                    'DAYBREAK',
                    style: TextStyle(
                      fontSize: 11,
                      letterSpacing: 1.8,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: .12),
                      borderRadius: BorderRadius.circular(30),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 6,
                          height: 6,
                          decoration: BoxDecoration(
                            color: accent,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          widget.isPreview ? 'PREVIEW' : 'RINGING',
                          style: TextStyle(
                            color: accent,
                            fontSize: 9,
                            letterSpacing: 1,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              Expanded(
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AnimatedBuilder(
                        animation: pulse,
                        builder: (context, child) => Transform.scale(
                          scale: 1 + pulse.value * .08,
                          child: Container(
                            width: 116,
                            height: 116,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: accent.withValues(alpha: .08),
                              border: Border.all(
                                color: accent.withValues(alpha: .22),
                                width: 1,
                              ),
                            ),
                            child: Center(
                              child: Container(
                                width: 76,
                                height: 76,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: accent.withValues(alpha: .16),
                                ),
                                child: Icon(
                                  Icons.alarm_rounded,
                                  size: 35,
                                  color: accent,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 27),
                      const Text(
                        'TIME TO WAKE UP',
                        style: TextStyle(
                          color: muted,
                          fontSize: 10,
                          letterSpacing: 2,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 9),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              widget.time,
                              style: const TextStyle(
                                fontSize: 76,
                                height: 1,
                                letterSpacing: -4,
                                fontWeight: FontWeight.w300,
                                fontFeatures: [FontFeature.tabularFigures()],
                              ),
                            ),
                            if (widget.period.isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.only(
                                  left: 8,
                                  bottom: 9,
                                ),
                                child: Text(
                                  widget.period,
                                  style: TextStyle(
                                    color: accent,
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 13),
                      Text(
                        widget.label,
                        style: const TextStyle(
                          color: Color(0xFFE1DAE9),
                          fontSize: 18,
                          fontWeight: FontWeight.w500,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
              ),
              SizedBox(
                width: double.infinity,
                height: 52,
                child: OutlinedButton.icon(
                  onPressed: widget.onSnooze,
                  icon: const Icon(Icons.snooze_rounded),
                  label: Text('Snooze  ·  ${widget.snoozeMinutes} min'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    side: BorderSide(
                      color: Colors.white.withValues(alpha: .18),
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                height: 56,
                child: FilledButton.icon(
                  onPressed: widget.onStop,
                  icon: const Icon(Icons.stop_rounded),
                  label: const Text(
                    'Stop alarm',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  style: FilledButton.styleFrom(
                    backgroundColor: accent,
                    foregroundColor: ink,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                ),
              ),
              if (widget.isPreview) ...[
                const SizedBox(height: 11),
                const Text(
                  'PREVIEW ONLY · NO ALARM WILL BE SCHEDULED',
                  style: TextStyle(
                    color: muted,
                    fontSize: 9,
                    letterSpacing: .8,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _ClockCard extends StatelessWidget {
  const _ClockCard({
    required this.time,
    required this.period,
    required this.next,
    required this.nextText,
    required this.showNextAlarm,
    required this.zoneLabel,
  });
  final String time;
  final String period;
  final Alarm? next;
  final String nextText;
  final bool showNextAlarm;
  final String zoneLabel;

  @override
  Widget build(BuildContext context) {
    final palette = _appPalette.value;
    final accent = Theme.of(context).colorScheme.primary;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(23, 24, 23, 19),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [palette.card, palette.panel],
        ),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.access_time_rounded, color: accent, size: 16),
              const SizedBox(width: 7),
              Text(
                zoneLabel,
                style: const TextStyle(
                  color: muted,
                  fontSize: 10,
                  letterSpacing: 1.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const Spacer(),
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(
                  color: accent,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                'LIVE',
                style: TextStyle(
                  color: accent,
                  fontSize: 10,
                  letterSpacing: 1.3,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                time,
                style: const TextStyle(
                  fontSize: 63,
                  height: 1,
                  letterSpacing: -3.5,
                  fontWeight: FontWeight.w300,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
              if (period.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(left: 9, bottom: 8),
                  child: Text(
                    period,
                    style: TextStyle(
                      color: accent,
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
            ],
          ),
          if (showNextAlarm) ...[
            const SizedBox(height: 20),
            Container(height: 1, color: Colors.white.withValues(alpha: .09)),
            const SizedBox(height: 14),
            Row(
              children: [
                const Icon(
                  Icons.notifications_active_outlined,
                  color: muted,
                  size: 16,
                ),
                const SizedBox(width: 8),
                const Text(
                  'NEXT ALARM',
                  style: TextStyle(
                    color: muted,
                    fontSize: 10,
                    letterSpacing: 1.1,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const Spacer(),
                Text(
                  nextText,
                  style: TextStyle(
                    color: next == null ? muted : accent,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _AlarmTile extends StatelessWidget {
  const _AlarmTile({
    required this.alarm,
    required this.timeText,
    required this.period,
    required this.soundText,
    required this.showDetails,
    required this.onToggle,
    required this.onEdit,
    required this.onDelete,
  });
  final Alarm alarm;
  final String timeText;
  final String period;
  final String soundText;
  final bool showDetails;
  final ValueChanged<bool> onToggle;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  String get dayText {
    if (alarm.days.isEmpty) return 'Once';
    if (alarm.days.length == 7) return 'Every day';
    if (alarm.days.length == 5 && alarm.days.containsAll({1, 2, 3, 4, 5})) {
      return 'Weekdays';
    }
    if (alarm.days.length == 2 && alarm.days.containsAll({6, 7})) {
      return 'Weekends';
    }
    const short = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
    return alarm.days.map((d) => short[d - 1]).join('  ');
  }

  @override
  Widget build(BuildContext context) {
    final palette = _appPalette.value;
    final accent = Theme.of(context).colorScheme.primary;
    return Material(
      color: panel,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onEdit,
        onLongPress: onDelete,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(17, 15, 12, 15),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: alarm.enabled
                      ? accent.withValues(alpha: .12)
                      : palette.field,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  Icons.alarm_rounded,
                  color: alarm.enabled ? accent : const Color(0xFF77717F),
                  size: 20,
                ),
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          timeText,
                          style: TextStyle(
                            color: alarm.enabled
                                ? Colors.white
                                : const Color(0xFF8A8490),
                            fontSize: 27,
                            height: 1.1,
                            letterSpacing: -1,
                            fontWeight: FontWeight.w500,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                        const SizedBox(width: 5),
                        if (period.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 3),
                            child: Text(
                              period,
                              style: TextStyle(
                                color: alarm.enabled ? accent : muted,
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                      ],
                    ),
                    if (showDetails) ...[
                      const SizedBox(height: 4),
                      Text(
                        '${alarm.label}  ·  $dayText  ·  $soundText',
                        style: const TextStyle(color: muted, fontSize: 11),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ],
                ),
              ),
              Switch(
                value: alarm.enabled,
                onChanged: onToggle,
                activeTrackColor: accent,
                activeThumbColor: ink,
                inactiveTrackColor: palette.border,
                inactiveThumbColor: const Color(0xFF9B95A0),
              ),
              PopupMenuButton<String>(
                icon: const Icon(Icons.more_vert, size: 19, color: muted),
                color: palette.field,
                onSelected: (value) => value == 'edit' ? onEdit() : onDelete(),
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'edit', child: Text('Edit alarm')),
                  PopupMenuItem(value: 'delete', child: Text('Delete')),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyAlarms extends StatelessWidget {
  const _EmptyAlarms({required this.onAdd});
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(22),
    decoration: BoxDecoration(
      color: panel,
      borderRadius: BorderRadius.circular(20),
    ),
    child: Column(
      children: [
        const Icon(Icons.alarm_off_rounded, color: muted, size: 28),
        const SizedBox(height: 9),
        const Text(
          'No alarms yet',
          style: TextStyle(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 4),
        const Text(
          'Set one to make tomorrow easier.',
          style: TextStyle(color: muted, fontSize: 12),
        ),
        const SizedBox(height: 12),
        TextButton(onPressed: onAdd, child: const Text('Create an alarm')),
      ],
    ),
  );
}

class _SettingsPanel extends StatefulWidget {
  const _SettingsPanel({
    required this.use24HourTime,
    required this.vibrationEnabled,
    required this.snoozeMinutes,
    required this.timeZone,
    required this.accentName,
    required this.showSeconds,
    required this.showNextAlarm,
    required this.showAlarmDetails,
    required this.alarmDisplay,
    required this.on24HourChanged,
    required this.onVibrationChanged,
    required this.onSnoozeChanged,
    required this.onTimeZoneChanged,
    required this.onAccentChanged,
    required this.onShowSecondsChanged,
    required this.onShowNextAlarmChanged,
    required this.onShowAlarmDetailsChanged,
    required this.onAlarmDisplayChanged,
    required this.onTestSound,
  });

  final bool use24HourTime;
  final bool vibrationEnabled;
  final int snoozeMinutes;
  final String timeZone;
  final String accentName;
  final bool showSeconds;
  final bool showNextAlarm;
  final bool showAlarmDetails;
  final String alarmDisplay;
  final ValueChanged<bool> on24HourChanged;
  final ValueChanged<bool> onVibrationChanged;
  final ValueChanged<int> onSnoozeChanged;
  final ValueChanged<String> onTimeZoneChanged;
  final ValueChanged<String> onAccentChanged;
  final ValueChanged<bool> onShowSecondsChanged;
  final ValueChanged<bool> onShowNextAlarmChanged;
  final ValueChanged<bool> onShowAlarmDetailsChanged;
  final ValueChanged<String> onAlarmDisplayChanged;
  final VoidCallback onTestSound;

  @override
  State<_SettingsPanel> createState() => _SettingsPanelState();
}

class _SettingHeading extends StatelessWidget {
  const _SettingHeading({required this.icon, required this.label});
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Icon(icon, color: Theme.of(context).colorScheme.primary, size: 16),
      const SizedBox(width: 8),
      Text(
        label,
        style: const TextStyle(
          color: muted,
          fontSize: 10,
          letterSpacing: 1.2,
          fontWeight: FontWeight.w700,
        ),
      ),
    ],
  );
}

class _SettingsPanelState extends State<_SettingsPanel> {
  late bool use24HourTime;
  late bool vibrationEnabled;
  late int snoozeMinutes;
  late String timeZone;
  late String accentName;
  late bool showSeconds;
  late bool showNextAlarm;
  late bool showAlarmDetails;
  late String alarmDisplay;

  @override
  void initState() {
    super.initState();
    use24HourTime = widget.use24HourTime;
    vibrationEnabled = widget.vibrationEnabled;
    snoozeMinutes = widget.snoozeMinutes;
    timeZone = widget.timeZone;
    accentName = widget.accentName;
    showSeconds = widget.showSeconds;
    showNextAlarm = widget.showNextAlarm;
    showAlarmDetails = widget.showAlarmDetails;
    alarmDisplay = widget.alarmDisplay;
  }

  @override
  Widget build(BuildContext context) {
    final palette = _appPalette.value;
    final accent = Theme.of(context).colorScheme.primary;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        22,
        13,
        22,
        24 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * .82,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: palette.border,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const SizedBox(height: 21),
              Row(
                children: [
                  const Text(
                    'Settings',
                    style: TextStyle(fontSize: 22, fontWeight: FontWeight.w600),
                  ),
                  const Spacer(),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close, color: muted),
                  ),
                ],
              ),
              const SizedBox(height: 5),
              const Text(
                'Make your alarms feel right for you.',
                style: TextStyle(color: muted, fontSize: 13),
              ),
              const SizedBox(height: 18),
              _SettingHeading(
                icon: Icons.palette_outlined,
                label: 'COLOR SCHEME',
              ),
              const SizedBox(height: 9),
              Wrap(
                spacing: 9,
                runSpacing: 8,
                children: appPalettes.entries.map((entry) {
                  final selected = accentName == entry.key;
                  return ChoiceChip(
                    label: Text(entry.key),
                    avatar: Container(
                      width: 13,
                      height: 13,
                      decoration: BoxDecoration(
                        color: entry.value.accent,
                        shape: BoxShape.circle,
                      ),
                    ),
                    selected: selected,
                    showCheckmark: false,
                    selectedColor: entry.value.accent.withValues(alpha: .18),
                    backgroundColor: palette.field,
                    side: BorderSide(
                      color: selected ? entry.value.accent : palette.border,
                    ),
                    labelStyle: TextStyle(
                      color: selected ? entry.value.accent : Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                    onSelected: (_) {
                      setState(() => accentName = entry.key);
                      widget.onAccentChanged(entry.key);
                    },
                  );
                }).toList(),
              ),
              const SizedBox(height: 11),
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 3),
                leading: Icon(Icons.public_rounded, color: accent, size: 20),
                title: const Text(
                  'Auto-sync time zone',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
                ),
                subtitle: Text(
                  timeZone == 'UTC'
                      ? 'Fixed UTC time'
                      : 'Device zone: ${DateTime.now().timeZoneName} · ${_utcOffsetLabel(DateTime.now().timeZoneOffset)}. Enable automatic time zone in system settings for location updates.',
                  style: TextStyle(color: muted, fontSize: 11),
                ),
                trailing: DropdownButton<String>(
                  value: timeZone,
                  dropdownColor: palette.field,
                  underline: const SizedBox.shrink(),
                  style: TextStyle(
                    color: accent,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                  items: const [
                    DropdownMenuItem(value: 'Auto', child: Text('Auto')),
                    DropdownMenuItem(value: 'UTC', child: Text('UTC')),
                  ],
                  onChanged: (value) {
                    if (value == null) return;
                    setState(() => timeZone = value);
                    widget.onTimeZoneChanged(value);
                  },
                ),
              ),
              Divider(height: 1, color: palette.border),
              const SizedBox(height: 10),
              _SettingHeading(
                icon: Icons.alarm_rounded,
                label: 'ALARM DISPLAY',
              ),
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 3),
                title: const Text(
                  'Ringing alert',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
                ),
                subtitle: const Text(
                  'Choose how the alert appears while the app is open',
                  style: TextStyle(color: muted, fontSize: 11),
                ),
                trailing: DropdownButton<String>(
                  value: alarmDisplay,
                  dropdownColor: palette.field,
                  underline: const SizedBox.shrink(),
                  style: TextStyle(
                    color: accent,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                  items: const [
                    DropdownMenuItem(
                      value: 'Full screen',
                      child: Text('Full screen'),
                    ),
                    DropdownMenuItem(
                      value: 'Heads-up notification',
                      child: Text('Heads-up'),
                    ),
                  ],
                  onChanged: (value) {
                    if (value == null) return;
                    setState(() => alarmDisplay = value);
                    widget.onAlarmDisplayChanged(value);
                  },
                ),
              ),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () => Navigator.of(context).pop(true),
                  icon: const Icon(Icons.visibility_outlined, size: 18),
                  label: const Text('Preview ringing alert'),
                ),
              ),
              SwitchListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 3),
                title: const Text(
                  'Show seconds',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
                ),
                subtitle: const Text(
                  'Include seconds in the main clock',
                  style: TextStyle(color: muted, fontSize: 11),
                ),
                value: showSeconds,
                activeTrackColor: accent,
                activeThumbColor: ink,
                onChanged: (value) {
                  setState(() => showSeconds = value);
                  widget.onShowSecondsChanged(value);
                },
              ),
              SwitchListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 3),
                title: const Text(
                  'Show next alarm',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
                ),
                subtitle: const Text(
                  'Show the upcoming alarm on the clock card',
                  style: TextStyle(color: muted, fontSize: 11),
                ),
                value: showNextAlarm,
                activeTrackColor: accent,
                activeThumbColor: ink,
                onChanged: (value) {
                  setState(() => showNextAlarm = value);
                  widget.onShowNextAlarmChanged(value);
                },
              ),
              SwitchListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 3),
                title: const Text(
                  'Show labels and repeat days',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
                ),
                subtitle: const Text(
                  'Display alarm details under each time',
                  style: TextStyle(color: muted, fontSize: 11),
                ),
                value: showAlarmDetails,
                activeTrackColor: accent,
                activeThumbColor: ink,
                onChanged: (value) {
                  setState(() => showAlarmDetails = value);
                  widget.onShowAlarmDetailsChanged(value);
                },
              ),
              Divider(height: 1, color: palette.border),
              const SizedBox(height: 10),
              _SettingHeading(
                icon: Icons.tune_rounded,
                label: 'ALARM BEHAVIOR',
              ),
              SwitchListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 3),
                secondary: Icon(
                  Icons.schedule_rounded,
                  color: accent,
                  size: 20,
                ),
                title: const Text(
                  '24-hour time',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
                ),
                subtitle: const Text(
                  'Use 18:30 instead of 6:30 PM',
                  style: TextStyle(color: muted, fontSize: 11),
                ),
                value: use24HourTime,
                activeTrackColor: accent,
                activeThumbColor: ink,
                onChanged: (value) {
                  setState(() => use24HourTime = value);
                  widget.on24HourChanged(value);
                },
              ),
              Divider(height: 1, color: palette.border),
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 3),
                leading: Icon(Icons.snooze_rounded, color: accent, size: 20),
                title: const Text(
                  'Snooze length',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
                ),
                subtitle: const Text(
                  'Minutes between snoozes',
                  style: TextStyle(color: muted, fontSize: 11),
                ),
                trailing: DropdownButton<int>(
                  value: snoozeMinutes,
                  dropdownColor: palette.field,
                  underline: const SizedBox.shrink(),
                  style: TextStyle(
                    color: accent,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                  items: [5, 9, 10, 15, 20]
                      .map(
                        (minutes) => DropdownMenuItem(
                          value: minutes,
                          child: Text('$minutes min'),
                        ),
                      )
                      .toList(),
                  onChanged: (value) {
                    if (value == null) return;
                    setState(() => snoozeMinutes = value);
                    widget.onSnoozeChanged(value);
                  },
                ),
              ),
              Divider(height: 1, color: palette.border),
              SwitchListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 3),
                secondary: Icon(
                  Icons.vibration_rounded,
                  color: accent,
                  size: 20,
                ),
                title: const Text(
                  'Vibration',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
                ),
                subtitle: const Text(
                  'Requires native vibration support',
                  style: TextStyle(color: muted, fontSize: 11),
                ),
                value: vibrationEnabled,
                activeTrackColor: accent,
                activeThumbColor: ink,
                onChanged: (value) {
                  setState(() => vibrationEnabled = value);
                  widget.onVibrationChanged(value);
                },
              ),
              const SizedBox(height: 9),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: widget.onTestSound,
                  icon: const Icon(Icons.volume_up_rounded, size: 18),
                  label: const Text('Test alarm sound'),
                ),
              ),
              const SizedBox(height: 8),
              const Center(
                child: Text(
                  'Alarms ring while the app is open. Background alarms are not enabled.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Color(0xFF8B8294), fontSize: 11),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class AlarmEditor extends StatefulWidget {
  const AlarmEditor({
    super.key,
    this.alarm,
    required this.use24HourTime,
    required this.onTestSound,
  });
  final Alarm? alarm;
  final bool use24HourTime;
  final void Function(String sound, Uint8List? customSoundBytes) onTestSound;

  @override
  State<AlarmEditor> createState() => _AlarmEditorState();
}

class _AlarmEditorState extends State<AlarmEditor> {
  late TimeOfDay time;
  late Set<int> days;
  late TextEditingController label;
  late bool enabled;
  late String sound;
  Uint8List? customSoundBytes;

  @override
  void initState() {
    super.initState();
    time = widget.alarm?.time ?? TimeOfDay.now();
    days = Set.of(widget.alarm?.days ?? {});
    label = TextEditingController(text: widget.alarm?.label ?? 'Wake up');
    enabled = widget.alarm?.enabled ?? true;
    sound = widget.alarm?.sound ?? 'Classic beeps';
    customSoundBytes = widget.alarm?.customSoundBytes;
  }

  @override
  void dispose() {
    label.dispose();
    super.dispose();
  }

  String get timeText => widget.use24HourTime
      ? '${_two(time.hour)}:${_two(time.minute)}'
      : '${_two(time.hourOfPeriod == 0 ? 12 : time.hourOfPeriod)}:${_two(time.minute)}';

  Future<void> _pickCustomSound() async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final file = await FilePicker.pickFile(type: FileType.audio);
      if (file == null || !mounted) return;
      final length = await file.length();
      if (length != null && length > 20 * 1024 * 1024) {
        messenger.showSnackBar(
          const SnackBar(content: Text('Choose an audio file under 20 MB.')),
        );
        return;
      }
      final bytes = await file.readAsBytes();
      if (!mounted) return;
      setState(() {
        sound = file.name;
        customSoundBytes = bytes;
      });
    } catch (_) {
      if (!mounted) return;
      messenger.showSnackBar(
        const SnackBar(content: Text('Could not open that audio file.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = _appPalette.value;
    final accent = Theme.of(context).colorScheme.primary;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        24,
        13,
        24,
        24 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * .88,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: palette.border,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const SizedBox(height: 23),
              Row(
                children: [
                  Text(
                    widget.alarm == null ? 'New alarm' : 'Edit alarm',
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close, color: muted),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Center(
                child: GestureDetector(
                  onTap: () async {
                    final picked = await showTimePicker(
                      context: context,
                      initialTime: time,
                      builder: (context, child) => MediaQuery(
                        data: MediaQuery.of(
                          context,
                        ).copyWith(alwaysUse24HourFormat: widget.use24HourTime),
                        child: Theme(
                          data: ThemeData.dark().copyWith(
                            colorScheme: ColorScheme.dark(
                              primary: accent,
                              onPrimary: ink,
                              surface: panel,
                              onSurface: Colors.white,
                            ),
                          ),
                          child: child!,
                        ),
                      ),
                    );
                    if (picked != null) setState(() => time = picked);
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 22,
                      vertical: 13,
                    ),
                    decoration: BoxDecoration(
                      color: palette.field,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          timeText,
                          style: const TextStyle(
                            fontSize: 44,
                            height: 1.1,
                            fontWeight: FontWeight.w400,
                            letterSpacing: -2,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                        if (!widget.use24HourTime) ...[
                          const SizedBox(width: 9),
                          Text(
                            time.period.name.toUpperCase(),
                            style: TextStyle(
                              color: accent,
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                        const SizedBox(width: 12),
                        const Icon(Icons.edit_outlined, color: muted, size: 17),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 21),
              const Text(
                'REPEAT',
                style: TextStyle(
                  color: muted,
                  fontSize: 10,
                  letterSpacing: 1.3,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: List.generate(7, (index) {
                  final day = index + 1;
                  const labels = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
                  final selected = days.contains(day);
                  return GestureDetector(
                    onTap: () => setState(
                      () => selected ? days.remove(day) : days.add(day),
                    ),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 150),
                      width: 38,
                      height: 38,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: selected ? accent : palette.field,
                        shape: BoxShape.circle,
                      ),
                      child: Text(
                        labels[index],
                        style: TextStyle(
                          color: selected ? ink : muted,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  );
                }),
              ),
              const SizedBox(height: 19),
              TextField(
                controller: label,
                style: const TextStyle(fontSize: 14),
                decoration: InputDecoration(
                  labelText: 'Alarm label',
                  labelStyle: const TextStyle(color: muted, fontSize: 13),
                  prefixIcon: const Icon(
                    Icons.edit_note_rounded,
                    color: muted,
                    size: 20,
                  ),
                  filled: true,
                  fillColor: palette.field,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none,
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    vertical: 13,
                    horizontal: 15,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 13,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: palette.field,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    Icon(Icons.music_note_rounded, color: accent, size: 20),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Text(
                            'ALARM SOUND',
                            style: TextStyle(
                              color: muted,
                              fontSize: 9,
                              letterSpacing: 1.1,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          DropdownButton<String>(
                            value: sound,
                            isExpanded: true,
                            dropdownColor: palette.field,
                            underline: const SizedBox.shrink(),
                            items:
                                [
                                      ...alarmSoundAssets.keys,
                                      if (customSoundBytes != null &&
                                          !alarmSoundAssets.containsKey(sound))
                                        sound,
                                    ]
                                    .map(
                                      (name) => DropdownMenuItem(
                                        value: name,
                                        child: Text(name),
                                      ),
                                    )
                                    .toList(),
                            onChanged: (value) {
                              if (value != null) {
                                setState(() {
                                  sound = value;
                                  customSoundBytes = null;
                                });
                              }
                            },
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Preview alarm sound',
                      onPressed: () =>
                          widget.onTestSound(sound, customSoundBytes),
                      color: accent,
                      icon: const Icon(Icons.play_arrow_rounded),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              OutlinedButton.icon(
                onPressed: _pickCustomSound,
                icon: const Icon(Icons.upload_file_rounded, size: 18),
                label: const Text('Choose sound from device'),
              ),
              const SizedBox(height: 13),
              SwitchListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                title: const Text(
                  'Alarm enabled',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
                ),
                subtitle: const Text(
                  'Turn this alarm on or off',
                  style: TextStyle(color: muted, fontSize: 11),
                ),
                value: enabled,
                activeTrackColor: accent,
                activeThumbColor: ink,
                onChanged: (value) => setState(() => enabled = value),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                height: 52,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: accent,
                    foregroundColor: ink,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(15),
                    ),
                  ),
                  onPressed: () => Navigator.pop(
                    context,
                    Alarm(
                      time: time,
                      label: label.text.trim().isEmpty
                          ? 'Alarm'
                          : label.text.trim(),
                      days: days,
                      enabled: enabled,
                      sound: sound,
                      customSoundBytes: customSoundBytes,
                    ),
                  ),
                  child: Text(
                    widget.alarm == null ? 'Save alarm' : 'Update alarm',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

String _two(int value) => value.toString().padLeft(2, '0');
String _utcOffsetLabel(Duration offset) {
  final totalMinutes = offset.inMinutes;
  final sign = totalMinutes < 0 ? '-' : '+';
  final absoluteMinutes = totalMinutes.abs();
  return 'UTC$sign${_two(absoluteMinutes ~/ 60)}:${_two(absoluteMinutes % 60)}';
}

String _weekday(int value) => const [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
][value - 1];
String _month(int value) => const [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
][value - 1];
