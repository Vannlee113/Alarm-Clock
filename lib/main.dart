import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' show ImageFilter;

import 'package:audioplayers/audioplayers.dart';
import 'package:crop_your_image/crop_your_image.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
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
  'Pink': _AppPalette(
    accent: Color(0xFFFF86B7),
    background: Color(0xFF160D13),
    panel: Color(0xFF241620),
    card: Color(0xFF301B29),
    field: Color(0xFF39212F),
    border: Color(0xFF4A2D3B),
  ),
  'Brown': _AppPalette(
    accent: Color(0xFFD6A56B),
    background: Color(0xFF15110D),
    panel: Color(0xFF211B15),
    card: Color(0xFF2B2118),
    field: Color(0xFF35281D),
    border: Color(0xFF473626),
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

  Map<String, Object?> toJson() => {
    'hour': time.hour,
    'minute': time.minute,
    'label': label,
    'days': days.toList()..sort(),
    'enabled': enabled,
    'sound': sound,
    if (customSoundBytes != null)
      'customSoundBytes': base64Encode(customSoundBytes!),
  };

  static Alarm fromJson(Map<String, dynamic> json) => Alarm(
    time: TimeOfDay(
      hour: (json['hour'] as num).toInt(),
      minute: (json['minute'] as num).toInt(),
    ),
    label: json['label'] as String? ?? 'Alarm',
    days: (json['days'] as List<dynamic>? ?? const [])
        .map((day) => (day as num).toInt())
        .where((day) => day >= 1 && day <= 7)
        .toSet(),
    enabled: json['enabled'] as bool? ?? true,
    sound: json['sound'] as String? ?? 'Classic beeps',
    customSoundBytes: json['customSoundBytes'] is String
        ? base64Decode(json['customSoundBytes'] as String)
        : null,
  );
}

class AlarmHomePage extends StatefulWidget {
  const AlarmHomePage({super.key});

  @override
  State<AlarmHomePage> createState() => _AlarmHomePageState();
}

class _AlarmHomePageState extends State<AlarmHomePage> {
  static const _storageKey = 'alarm_clock.secure_state.v1';
  static const _secureStorage = FlutterSecureStorage();
  Future<void> _saveQueue = Future<void>.value();
  bool _storageErrorShown = false;
  bool _storageReady = false;
  bool _pendingSave = false;
  late DateTime now;
  late final Timer ticker;
  Timer? vibrationTicker;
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
  bool showLiveClock = true;
  bool showGreeting = true;
  bool showDailyGoal = true;
  String alarmDisplay = 'Full screen';
  String defaultAlarmSound = 'Classic beeps';
  String morningGreeting = 'Good morning,';
  String afternoonGreeting = 'Good afternoon,';
  String eveningGreeting = 'Good evening,';
  String homeHeadline = 'make today yours.';
  String dailyGoal = 'Take one small step toward something you care about.';
  Uint8List? clockBackgroundBytes;
  final Set<String> completedGoalDays = {};
  final Map<String, Uint8List> customAlarmSounds = {};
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
    unawaited(_loadStoredData());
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
    vibrationTicker?.cancel();
    unawaited(alarmPlayer.dispose());
    super.dispose();
  }

  Future<void> _loadStoredData() async {
    try {
      final encoded = await _secureStorage.read(key: _storageKey);
      if (encoded == null || !mounted) return;
      final stored = jsonDecode(encoded) as Map<String, dynamic>;
      final settings = stored['settings'] as Map<String, dynamic>? ?? const {};
      final loadedSounds = <String, Uint8List>{};
      final rawSounds =
          stored['customSounds'] as Map<String, dynamic>? ?? const {};
      for (final entry in rawSounds.entries) {
        if (entry.value is String) {
          loadedSounds[entry.key] = base64Decode(entry.value as String);
        }
      }
      final loadedAlarms = (stored['alarms'] as List<dynamic>? ?? const [])
          .map((item) => Alarm.fromJson(item as Map<String, dynamic>))
          .toList();
      for (final alarm in loadedAlarms) {
        alarm.customSoundBytes ??= loadedSounds[alarm.sound];
        if (alarm.customSoundBytes == null &&
            !alarmSoundAssets.containsKey(alarm.sound)) {
          alarm.sound = 'Classic beeps';
        }
      }
      if (!mounted) return;
      setState(() {
        if (stored['alarms'] is List) {
          alarms
            ..clear()
            ..addAll(loadedAlarms);
        }
        customAlarmSounds
          ..clear()
          ..addAll(loadedSounds);
        use24HourTime = settings['use24HourTime'] as bool? ?? use24HourTime;
        vibrationEnabled =
            settings['vibrationEnabled'] as bool? ?? vibrationEnabled;
        final storedSnooze = (settings['snoozeMinutes'] as num?)?.toInt();
        if ([5, 9, 10, 15, 20].contains(storedSnooze)) {
          snoozeMinutes = storedSnooze!;
        }
        if (settings['timeZone'] == 'Auto' || settings['timeZone'] == 'UTC') {
          timeZone = settings['timeZone'] as String;
        }
        accentName = appPalettes.containsKey(settings['accentName'])
            ? settings['accentName'] as String
            : accentName;
        _appPalette.value = appPalettes[accentName]!;
        showSeconds = settings['showSeconds'] as bool? ?? showSeconds;
        showNextAlarm = settings['showNextAlarm'] as bool? ?? showNextAlarm;
        showAlarmDetails =
            settings['showAlarmDetails'] as bool? ?? showAlarmDetails;
        showLiveClock = settings['showLiveClock'] as bool? ?? showLiveClock;
        showGreeting = settings['showGreeting'] as bool? ?? showGreeting;
        showDailyGoal = settings['showDailyGoal'] as bool? ?? showDailyGoal;
        morningGreeting =
            settings['morningGreeting'] as String? ?? morningGreeting;
        afternoonGreeting =
            settings['afternoonGreeting'] as String? ?? afternoonGreeting;
        eveningGreeting =
            settings['eveningGreeting'] as String? ?? eveningGreeting;
        homeHeadline = settings['homeHeadline'] as String? ?? homeHeadline;
        final storedBackground = settings['clockBackground'];
        if (storedBackground is String) {
          clockBackgroundBytes = base64Decode(storedBackground);
        }
        if (settings['alarmDisplay'] == 'Full screen' ||
            settings['alarmDisplay'] == 'Heads-up notification') {
          alarmDisplay = settings['alarmDisplay'] as String;
        }
        final storedDefaultSound = settings['defaultAlarmSound'];
        if (storedDefaultSound is String &&
            (alarmSoundAssets.containsKey(storedDefaultSound) ||
                loadedSounds.containsKey(storedDefaultSound))) {
          defaultAlarmSound = storedDefaultSound;
        }
        dailyGoal = settings['dailyGoal'] as String? ?? dailyGoal;
        completedGoalDays
          ..clear()
          ..addAll(
            (stored['completedGoalDays'] as List<dynamic>? ?? const [])
                .whereType<String>(),
          );
        now = _clockNow();
      });
    } catch (_) {
      // Keep the default alarms available if secure storage is unavailable.
    } finally {
      _storageReady = true;
      if (mounted && _pendingSave) {
        _pendingSave = false;
        _saveStoredData();
      }
    }
  }

  void _saveStoredData() {
    if (!_storageReady) {
      _pendingSave = true;
      return;
    }
    final snapshot = jsonEncode({
      'settings': {
        'use24HourTime': use24HourTime,
        'vibrationEnabled': vibrationEnabled,
        'snoozeMinutes': snoozeMinutes,
        'timeZone': timeZone,
        'accentName': accentName,
        'showSeconds': showSeconds,
        'showNextAlarm': showNextAlarm,
        'showAlarmDetails': showAlarmDetails,
        'showLiveClock': showLiveClock,
        'showGreeting': showGreeting,
        'showDailyGoal': showDailyGoal,
        'morningGreeting': morningGreeting,
        'afternoonGreeting': afternoonGreeting,
        'eveningGreeting': eveningGreeting,
        'homeHeadline': homeHeadline,
        if (clockBackgroundBytes != null)
          'clockBackground': base64Encode(clockBackgroundBytes!),
        'alarmDisplay': alarmDisplay,
        'defaultAlarmSound': defaultAlarmSound,
        'dailyGoal': dailyGoal,
      },
      'alarms': alarms.map((alarm) => alarm.toJson()).toList(),
      'completedGoalDays': completedGoalDays.toList(),
      'customSounds': customAlarmSounds.map(
        (name, bytes) => MapEntry(name, base64Encode(bytes)),
      ),
    });
    _saveQueue = _saveQueue
        .catchError((Object _) {})
        .then((_) => _secureStorage.write(key: _storageKey, value: snapshot))
        .catchError((Object _) {
          if (mounted && !_storageErrorShown) {
            _storageErrorShown = true;
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Could not securely save alarms and settings.'),
              ),
            );
          }
        });
  }

  void _updateSetting(VoidCallback update) {
    setState(update);
    _saveStoredData();
  }

  void _setVibrationEnabled(bool value) {
    _updateSetting(() => vibrationEnabled = value);
    if (ringingAlarm == null) return;
    if (value) {
      _startAlarmVibration();
    } else {
      _stopAlarmVibration();
    }
  }

  void _startAlarmVibration() {
    _stopAlarmVibration();
    if (!vibrationEnabled) return;
    unawaited(_pulseAlarmVibration());
    vibrationTicker = Timer.periodic(
      const Duration(milliseconds: 1100),
      (_) => unawaited(_pulseAlarmVibration()),
    );
  }

  Future<void> _pulseAlarmVibration() async {
    if (!mounted || ringingAlarm == null || !vibrationEnabled) return;
    try {
      await HapticFeedback.vibrate();
    } catch (_) {
      // Sound and alarm controls remain available if haptics are unsupported.
    }
  }

  void _stopAlarmVibration() {
    vibrationTicker?.cancel();
    vibrationTicker = null;
  }

  Future<void> _confirmDeleteAlarm(Alarm alarm) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: panel,
        title: const Text('Delete alarm?'),
        content: Text('“${alarm.label}” will be removed.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      _updateSetting(() => alarms.remove(alarm));
    }
  }

  String _dayKey(DateTime date) =>
      '${date.year}-${_two(date.month)}-${_two(date.day)}';

  bool get _goalCompletedToday => completedGoalDays.contains(_dayKey(now));

  int get _goalStreak {
    DateTime day = timeZone == 'UTC'
        ? DateTime.utc(now.year, now.month, now.day)
        : DateTime(now.year, now.month, now.day);
    if (!completedGoalDays.contains(_dayKey(day))) {
      day = timeZone == 'UTC'
          ? DateTime.utc(day.year, day.month, day.day - 1)
          : DateTime(day.year, day.month, day.day - 1);
    }
    var streak = 0;
    while (completedGoalDays.contains(_dayKey(day))) {
      streak++;
      day = timeZone == 'UTC'
          ? DateTime.utc(day.year, day.month, day.day - 1)
          : DateTime(day.year, day.month, day.day - 1);
    }
    return streak;
  }

  Future<void> _editDailyGoal() async {
    final controller = TextEditingController(text: dailyGoal);
    final result = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: panel,
        title: const Text('Set today’s goal'),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 100,
          decoration: const InputDecoration(
            hintText: 'One small thing you want to do today',
          ),
          onSubmitted: (value) => Navigator.of(dialogContext).pop(value),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(controller.text),
            child: const Text('Save goal'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (result == null || !mounted) return;
    final cleaned = result.trim();
    if (cleaned.isEmpty) return;
    _updateSetting(() => dailyGoal = cleaned);
  }

  void _toggleDailyGoal() {
    final today = _dayKey(now);
    _updateSetting(() {
      if (!completedGoalDays.add(today)) completedGoalDays.remove(today);
    });
  }

  Future<void> _pickClockBackground() async {
    try {
      final file = await FilePicker.pickFile(type: FileType.image);
      if (file == null || !mounted) return;
      final length = await file.length();
      if (!mounted) return;
      if (length != null && length > 3 * 1024 * 1024) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Choose an image under 3 MB.')),
        );
        return;
      }
      final bytes = await file.readAsBytes();
      if (!mounted) return;
      final clockAspectRatio = (MediaQuery.sizeOf(context).width - 48) / 190;
      final cropped = await showDialog<Uint8List>(
        context: context,
        builder: (_) => _ClockImageCropDialog(
          imageBytes: bytes,
          aspectRatio: clockAspectRatio,
        ),
      );
      if (cropped == null || !mounted) return;
      if (cropped.length > 3 * 1024 * 1024) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'The cropped image is over 3 MB. Choose a smaller crop.',
            ),
          ),
        );
        return;
      }
      _updateSetting(() => clockBackgroundBytes = cropped);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open that image.')),
      );
    }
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
      if (alarm.days.isEmpty) {
        setState(() => alarm.enabled = false);
        _saveStoredData();
      }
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
      customSoundBytes != null
          ? BytesSource(customSoundBytes)
          : AssetSource(alarmSoundAssets[sound]!),
    );
  }

  Future<void> _ringAlarm(Alarm alarm) async {
    if (!mounted || ringingAlarm != null) return;
    setState(() => ringingAlarm = alarm);
    _startAlarmVibration();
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
    _stopAlarmVibration();
    if (mounted) setState(() => ringingAlarm = null);
    await alarmPlayer.stop();
    if (mounted) ScaffoldMessenger.of(context).hideCurrentMaterialBanner();
  }

  Future<void> _snoozeAlarm() async {
    snoozedAlarm = ringingAlarm;
    snoozeUntil = _clockNow().add(Duration(minutes: snoozeMinutes));
    _stopAlarmVibration();
    if (mounted) setState(() => ringingAlarm = null);
    await alarmPlayer.stop();
    if (mounted) ScaffoldMessenger.of(context).hideCurrentMaterialBanner();
  }

  String get _time => use24HourTime
      ? '${_two(now.hour)}:${_two(now.minute)}${showSeconds ? ':${_two(now.second)}' : ''}'
      : '${_two(now.hour % 12 == 0 ? 12 : now.hour % 12)}:${_two(now.minute)}${showSeconds ? ':${_two(now.second)}' : ''}';
  String get _period => now.hour < 12 ? 'AM' : 'PM';
  String get _greeting => now.hour < 12
      ? morningGreeting
      : now.hour < 17
      ? afternoonGreeting
      : eveningGreeting;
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
        showLiveClock: showLiveClock,
        showGreeting: showGreeting,
        showDailyGoal: showDailyGoal,
        morningGreeting: morningGreeting,
        afternoonGreeting: afternoonGreeting,
        eveningGreeting: eveningGreeting,
        homeHeadline: homeHeadline,
        hasClockBackground: clockBackgroundBytes != null,
        alarmDisplay: alarmDisplay,
        defaultAlarmSound: defaultAlarmSound,
        customAlarmSounds: customAlarmSounds,
        on24HourChanged: (value) => _updateSetting(() => use24HourTime = value),
        onVibrationChanged: _setVibrationEnabled,
        onSnoozeChanged: (value) => _updateSetting(() => snoozeMinutes = value),
        onTimeZoneChanged: (value) => _updateSetting(() {
          timeZone = value;
          now = _clockNow();
        }),
        onAccentChanged: (value) => _updateSetting(() {
          accentName = value;
          _appPalette.value = appPalettes[value]!;
        }),
        onShowSecondsChanged: (value) =>
            _updateSetting(() => showSeconds = value),
        onShowNextAlarmChanged: (value) =>
            _updateSetting(() => showNextAlarm = value),
        onShowAlarmDetailsChanged: (value) =>
            _updateSetting(() => showAlarmDetails = value),
        onShowLiveClockChanged: (value) =>
            _updateSetting(() => showLiveClock = value),
        onShowGreetingChanged: (value) =>
            _updateSetting(() => showGreeting = value),
        onShowDailyGoalChanged: (value) =>
            _updateSetting(() => showDailyGoal = value),
        onHomeTextChanged: (morning, afternoon, evening, headline) =>
            _updateSetting(() {
              morningGreeting = morning;
              afternoonGreeting = afternoon;
              eveningGreeting = evening;
              homeHeadline = headline;
            }),
        onPickClockBackground: _pickClockBackground,
        onRemoveClockBackground: () =>
            _updateSetting(() => clockBackgroundBytes = null),
        onAlarmDisplayChanged: (value) =>
            _updateSetting(() => alarmDisplay = value),
        onDefaultAlarmSoundChanged: (value) =>
            _updateSetting(() => defaultAlarmSound = value),
        onAddCustomSound: (name, bytes) => _updateSetting(() {
          customAlarmSounds[name] = bytes;
          defaultAlarmSound = name;
        }),
        onTestSound: (sound, bytes) => unawaited(_testAlarmSound(sound, bytes)),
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
        defaultSound: defaultAlarmSound,
        customSounds: customAlarmSounds,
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
    _saveStoredData();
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
                  if (showGreeting) ...[
                    const SizedBox(height: 32),
                    Text(
                      _greeting,
                      style: const TextStyle(color: muted, fontSize: 16),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      homeHeadline,
                      style: const TextStyle(
                        fontSize: 29,
                        fontWeight: FontWeight.w600,
                        letterSpacing: -0.8,
                      ),
                    ),
                  ],
                  if (showLiveClock) ...[
                    SizedBox(height: showGreeting ? 22 : 32),
                    LayoutBuilder(
                      builder: (context, constraints) => AspectRatio(
                        aspectRatio: constraints.maxWidth / 190,
                        child: _ClockCard(
                          time: _time,
                          period: use24HourTime ? '' : _period,
                          next: next,
                          backgroundBytes: clockBackgroundBytes,
                          nextText: next == null
                              ? 'No alarms are set'
                              : '${_alarmTime(next.time)}${use24HourTime ? '' : ' ${next.time.period.name.toUpperCase()}'}  ·  ${_untilText(next)}',
                          showNextAlarm: showNextAlarm,
                          zoneLabel: timeZone == 'UTC'
                              ? 'UTC TIME'
                              : 'AUTO · ${now.timeZoneName.toUpperCase()}',
                        ),
                      ),
                    ),
                  ],
                  if (showDailyGoal) ...[
                    SizedBox(height: showLiveClock ? 14 : 22),
                    _DailyGoalCard(
                      goal: dailyGoal,
                      completed: _goalCompletedToday,
                      streak: _goalStreak,
                      onEdit: () => unawaited(_editDailyGoal()),
                      onToggle: _toggleDailyGoal,
                    ),
                  ],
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
                              _updateSetting(() => alarm.enabled = value),
                          onEdit: () => _addAlarm(existing: alarm),
                          onDelete: () => unawaited(_confirmDeleteAlarm(alarm)),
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

class _ClockImageCropDialog extends StatefulWidget {
  const _ClockImageCropDialog({
    required this.imageBytes,
    required this.aspectRatio,
  });

  final Uint8List imageBytes;
  final double aspectRatio;

  @override
  State<_ClockImageCropDialog> createState() => _ClockImageCropDialogState();
}

class _ClockImageCropDialogState extends State<_ClockImageCropDialog> {
  final CropController controller = CropController();
  bool isReady = false;
  bool isCropping = false;
  String? errorText;

  void _crop() {
    setState(() {
      isCropping = true;
      errorText = null;
    });
    controller.crop();
  }

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    return AlertDialog(
      backgroundColor: panel,
      title: const Text('Crop clock background'),
      content: SizedBox(
        width: 560,
        height: 350,
        child: Column(
          children: [
            const Text(
              'Drag the corners to fit the live clock, then move the crop to frame the picture.',
              style: TextStyle(color: muted, fontSize: 12),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: Crop(
                  image: widget.imageBytes,
                  controller: controller,
                  aspectRatio: widget.aspectRatio,
                  baseColor: ink,
                  maskColor: Colors.black.withValues(alpha: .58),
                  progressIndicator: CircularProgressIndicator(color: accent),
                  onCropped: (result) {
                    if (!mounted) return;
                    if (result is CropSuccess) {
                      Navigator.of(context).pop(result.croppedImage);
                    } else if (result is CropFailure) {
                      setState(() {
                        isReady = true;
                        isCropping = false;
                        errorText = 'Could not crop this image. Try another.';
                      });
                    }
                  },
                  onStatusChanged: (status) {
                    if (!mounted) return;
                    setState(() {
                      isReady = status == CropStatus.ready;
                      isCropping = status == CropStatus.cropping;
                    });
                  },
                ),
              ),
            ),
            if (errorText != null) ...[
              const SizedBox(height: 8),
              Text(
                errorText!,
                style: const TextStyle(color: Color(0xFFFF8A8A), fontSize: 12),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: isCropping ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton.icon(
          onPressed: isReady && !isCropping ? _crop : null,
          icon: isCropping
              ? const SizedBox.square(
                  dimension: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.crop_rounded, size: 18),
          label: const Text('Use picture'),
        ),
      ],
    );
  }
}

class _DailyGoalCard extends StatelessWidget {
  const _DailyGoalCard({
    required this.goal,
    required this.completed,
    required this.streak,
    required this.onEdit,
    required this.onToggle,
  });

  final String goal;
  final bool completed;
  final int streak;
  final VoidCallback onEdit;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final palette = _appPalette.value;
    final accent = Theme.of(context).colorScheme.primary;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(
        color: palette.card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.flag_outlined, color: accent, size: 17),
              const SizedBox(width: 7),
              const Text(
                'TODAY’S GOAL',
                style: TextStyle(
                  color: muted,
                  fontSize: 10,
                  letterSpacing: 1.2,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Spacer(),
              Icon(
                Icons.local_fire_department_rounded,
                color: streak > 0 ? accent : muted,
                size: 16,
              ),
              const SizedBox(width: 3),
              Text(
                '$streak day streak',
                style: TextStyle(
                  color: streak > 0 ? accent : muted,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  goal,
                  style: const TextStyle(
                    fontSize: 15,
                    height: 1.35,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Edit today’s goal',
                onPressed: onEdit,
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.edit_outlined, size: 17),
                color: muted,
              ),
            ],
          ),
          const SizedBox(height: 5),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: onToggle,
              icon: Icon(
                completed
                    ? Icons.check_circle_rounded
                    : Icons.radio_button_unchecked_rounded,
                size: 18,
              ),
              label: Text(completed ? 'Goal complete' : 'Mark goal complete'),
              style: OutlinedButton.styleFrom(
                foregroundColor: completed ? accent : Colors.white,
                side: BorderSide(
                  color: completed
                      ? accent.withValues(alpha: .5)
                      : palette.border,
                ),
              ),
            ),
          ),
        ],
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
    required this.backgroundBytes,
  });
  final String time;
  final String period;
  final Alarm? next;
  final String nextText;
  final bool showNextAlarm;
  final String zoneLabel;
  final Uint8List? backgroundBytes;

  @override
  Widget build(BuildContext context) {
    final palette = _appPalette.value;
    final accent = Theme.of(context).colorScheme.primary;
    return Container(
      width: double.infinity,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [palette.card, palette.panel],
        ),
        border: Border.all(color: palette.border),
      ),
      child: Stack(
        children: [
          if (backgroundBytes != null) ...[
            Positioned.fill(
              child: ImageFiltered(
                imageFilter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                child: Image.memory(backgroundBytes!, fit: BoxFit.cover),
              ),
            ),
            Positioned.fill(
              child: Image.memory(
                backgroundBytes!,
                fit: BoxFit.contain,
                color: Colors.black.withValues(alpha: .22),
                colorBlendMode: BlendMode.darken,
              ),
            ),
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.black.withValues(alpha: .3),
                      Colors.black.withValues(alpha: .52),
                    ],
                  ),
                ),
              ),
            ),
          ],
          Padding(
            padding: const EdgeInsets.fromLTRB(23, 24, 23, 17),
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
                  Container(
                    height: 1,
                    color: Colors.white.withValues(alpha: .09),
                  ),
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
          ),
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
    required this.showLiveClock,
    required this.showGreeting,
    required this.showDailyGoal,
    required this.morningGreeting,
    required this.afternoonGreeting,
    required this.eveningGreeting,
    required this.homeHeadline,
    required this.hasClockBackground,
    required this.alarmDisplay,
    required this.defaultAlarmSound,
    required this.customAlarmSounds,
    required this.on24HourChanged,
    required this.onVibrationChanged,
    required this.onSnoozeChanged,
    required this.onTimeZoneChanged,
    required this.onAccentChanged,
    required this.onShowSecondsChanged,
    required this.onShowNextAlarmChanged,
    required this.onShowAlarmDetailsChanged,
    required this.onShowLiveClockChanged,
    required this.onShowGreetingChanged,
    required this.onShowDailyGoalChanged,
    required this.onHomeTextChanged,
    required this.onPickClockBackground,
    required this.onRemoveClockBackground,
    required this.onAlarmDisplayChanged,
    required this.onDefaultAlarmSoundChanged,
    required this.onAddCustomSound,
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
  final bool showLiveClock;
  final bool showGreeting;
  final bool showDailyGoal;
  final String morningGreeting;
  final String afternoonGreeting;
  final String eveningGreeting;
  final String homeHeadline;
  final bool hasClockBackground;
  final String alarmDisplay;
  final String defaultAlarmSound;
  final Map<String, Uint8List> customAlarmSounds;
  final ValueChanged<bool> on24HourChanged;
  final ValueChanged<bool> onVibrationChanged;
  final ValueChanged<int> onSnoozeChanged;
  final ValueChanged<String> onTimeZoneChanged;
  final ValueChanged<String> onAccentChanged;
  final ValueChanged<bool> onShowSecondsChanged;
  final ValueChanged<bool> onShowNextAlarmChanged;
  final ValueChanged<bool> onShowAlarmDetailsChanged;
  final ValueChanged<bool> onShowLiveClockChanged;
  final ValueChanged<bool> onShowGreetingChanged;
  final ValueChanged<bool> onShowDailyGoalChanged;
  final void Function(
    String morning,
    String afternoon,
    String evening,
    String headline,
  )
  onHomeTextChanged;
  final VoidCallback onPickClockBackground;
  final VoidCallback onRemoveClockBackground;
  final ValueChanged<String> onAlarmDisplayChanged;
  final ValueChanged<String> onDefaultAlarmSoundChanged;
  final void Function(String name, Uint8List bytes) onAddCustomSound;
  final void Function(String sound, Uint8List? bytes) onTestSound;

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
  late bool showLiveClock;
  late bool showGreeting;
  late bool showDailyGoal;
  late String alarmDisplay;
  late String defaultAlarmSound;
  late String morningGreeting;
  late String afternoonGreeting;
  late String eveningGreeting;
  late String homeHeadline;

  Uint8List? get _selectedCustomSound =>
      widget.customAlarmSounds[defaultAlarmSound];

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
    showLiveClock = widget.showLiveClock;
    showGreeting = widget.showGreeting;
    showDailyGoal = widget.showDailyGoal;
    morningGreeting = widget.morningGreeting;
    afternoonGreeting = widget.afternoonGreeting;
    eveningGreeting = widget.eveningGreeting;
    homeHeadline = widget.homeHeadline;
    alarmDisplay = widget.alarmDisplay;
    defaultAlarmSound = widget.defaultAlarmSound;
  }

  Future<void> _editHomeText() async {
    final morning = TextEditingController(text: morningGreeting);
    final afternoon = TextEditingController(text: afternoonGreeting);
    final evening = TextEditingController(text: eveningGreeting);
    final headline = TextEditingController(text: homeHeadline);
    final result = await showDialog<List<String>>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: panel,
        scrollable: true,
        title: const Text('Edit home screen text'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: morning,
              maxLength: 60,
              decoration: const InputDecoration(labelText: 'Morning greeting'),
            ),
            TextField(
              controller: afternoon,
              maxLength: 60,
              decoration: const InputDecoration(
                labelText: 'Afternoon greeting',
              ),
            ),
            TextField(
              controller: evening,
              maxLength: 60,
              decoration: const InputDecoration(labelText: 'Evening greeting'),
            ),
            TextField(
              controller: headline,
              maxLength: 80,
              decoration: const InputDecoration(labelText: 'Headline'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop([
              morning.text.trim(),
              afternoon.text.trim(),
              evening.text.trim(),
              headline.text.trim(),
            ]),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    morning.dispose();
    afternoon.dispose();
    evening.dispose();
    headline.dispose();
    if (result == null || !mounted) return;
    setState(() {
      morningGreeting = result[0];
      afternoonGreeting = result[1];
      eveningGreeting = result[2];
      homeHeadline = result[3];
    });
    widget.onHomeTextChanged(
      morningGreeting,
      afternoonGreeting,
      eveningGreeting,
      homeHeadline,
    );
  }

  Future<void> _addCustomSound() async {
    try {
      final file = await FilePicker.pickFile(type: FileType.audio);
      if (file == null || !mounted) return;
      final length = await file.length();
      if (!mounted) return;
      if (length != null && length > 20 * 1024 * 1024) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Choose an audio file under 20 MB.')),
        );
        return;
      }
      final bytes = await file.readAsBytes();
      if (!mounted) return;
      final baseName = file.name.trim().isEmpty ? 'Custom sound' : file.name;
      var name = baseName;
      var suffix = 2;
      while (alarmSoundAssets.containsKey(name) ||
          widget.customAlarmSounds.containsKey(name)) {
        name = '$baseName ($suffix)';
        suffix++;
      }
      setState(() => defaultAlarmSound = name);
      widget.onAddCustomSound(name, bytes);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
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
              const _SettingHeading(
                icon: Icons.dashboard_customize_outlined,
                label: 'HOME SCREEN',
              ),
              SwitchListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 3),
                title: const Text(
                  'Live clock',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
                ),
                subtitle: const Text(
                  'Show the current time and next alarm',
                  style: TextStyle(color: muted, fontSize: 11),
                ),
                value: showLiveClock,
                activeTrackColor: accent,
                activeThumbColor: ink,
                onChanged: (value) {
                  setState(() => showLiveClock = value);
                  widget.onShowLiveClockChanged(value);
                },
              ),
              SwitchListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 3),
                title: const Text(
                  'Greeting',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
                ),
                subtitle: const Text(
                  'Show the greeting and “make today yours” text',
                  style: TextStyle(color: muted, fontSize: 11),
                ),
                value: showGreeting,
                activeTrackColor: accent,
                activeThumbColor: ink,
                onChanged: (value) {
                  setState(() => showGreeting = value);
                  widget.onShowGreetingChanged(value);
                },
              ),
              SwitchListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 3),
                title: const Text(
                  'Today’s Goal',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
                ),
                subtitle: const Text(
                  'Show your daily goal and streak',
                  style: TextStyle(color: muted, fontSize: 11),
                ),
                value: showDailyGoal,
                activeTrackColor: accent,
                activeThumbColor: ink,
                onChanged: (value) {
                  setState(() => showDailyGoal = value);
                  widget.onShowDailyGoalChanged(value);
                },
              ),
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 3),
                title: const Text(
                  'Greeting and headline',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
                ),
                subtitle: Text(
                  '$morningGreeting · $homeHeadline',
                  style: const TextStyle(color: muted, fontSize: 11),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: TextButton.icon(
                  onPressed: _editHomeText,
                  icon: const Icon(Icons.edit_outlined, size: 16),
                  label: const Text('Edit'),
                ),
              ),
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 3),
                leading: Icon(
                  Icons.wallpaper_outlined,
                  color: accent,
                  size: 20,
                ),
                title: const Text(
                  'Live clock background',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
                ),
                subtitle: Text(
                  widget.hasClockBackground
                      ? 'Custom picture selected'
                      : 'Use a picture behind the live clock',
                  style: const TextStyle(color: muted, fontSize: 11),
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextButton.icon(
                      onPressed: widget.onPickClockBackground,
                      icon: const Icon(Icons.upload_file_rounded, size: 16),
                      label: Text(widget.hasClockBackground ? 'Change' : 'Add'),
                    ),
                    if (widget.hasClockBackground)
                      IconButton(
                        tooltip: 'Remove clock background',
                        onPressed: widget.onRemoveClockBackground,
                        icon: const Icon(Icons.close_rounded, size: 18),
                      ),
                  ],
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
                leading: Icon(
                  Icons.music_note_rounded,
                  color: accent,
                  size: 20,
                ),
                title: const Text(
                  'Default alarm sound',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
                ),
                subtitle: const Text(
                  'Used when you create a new alarm',
                  style: TextStyle(color: muted, fontSize: 11),
                ),
                trailing: DropdownButton<String>(
                  value: defaultAlarmSound,
                  dropdownColor: palette.field,
                  underline: const SizedBox.shrink(),
                  style: TextStyle(
                    color: accent,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                  items:
                      [
                            ...alarmSoundAssets.keys,
                            ...widget.customAlarmSounds.keys,
                          ]
                          .map(
                            (name) => DropdownMenuItem(
                              value: name,
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(
                                  maxWidth: 145,
                                ),
                                child: Text(
                                  name,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ),
                          )
                          .toList(),
                  onChanged: (value) {
                    if (value == null) return;
                    setState(() => defaultAlarmSound = value);
                    widget.onDefaultAlarmSoundChanged(value);
                  },
                ),
              ),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () => widget.onTestSound(
                    defaultAlarmSound,
                    _selectedCustomSound,
                  ),
                  icon: const Icon(Icons.volume_up_rounded, size: 18),
                  label: const Text('Test default alarm sound'),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _addCustomSound,
                      icon: const Icon(Icons.upload_file_rounded, size: 18),
                      label: const Text('Add sound'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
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
                  'Pulse while an alarm is ringing on supported devices',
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
    required this.defaultSound,
    required this.customSounds,
    required this.onTestSound,
  });
  final Alarm? alarm;
  final bool use24HourTime;
  final String defaultSound;
  final Map<String, Uint8List> customSounds;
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
    sound = widget.alarm?.sound ?? widget.defaultSound;
    customSoundBytes =
        widget.alarm?.customSoundBytes ?? widget.customSounds[sound];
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
                                      ...widget.customSounds.keys,
                                      if (customSoundBytes != null &&
                                          !alarmSoundAssets.containsKey(
                                            sound,
                                          ) &&
                                          !widget.customSounds.containsKey(
                                            sound,
                                          ))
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
                                  customSoundBytes = widget.customSounds[value];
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
