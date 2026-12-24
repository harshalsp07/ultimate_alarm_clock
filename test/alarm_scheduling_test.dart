import 'package:cloud_firestore/cloud_firestore.dart' as firestore;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ultimate_alarm_clock/app/data/models/alarm_model.dart';
import 'package:ultimate_alarm_clock/app/data/models/user_model.dart';
import 'package:ultimate_alarm_clock/app/utils/utils.dart';

// ignore: subtype_of_sealed_class
class _FakeDocumentSnapshot implements firestore.DocumentSnapshot<Object?> {
  _FakeDocumentSnapshot(this._id, this._data);

  final String _id;
  final Map<String, dynamic> _data;

  @override
  String get id => _id;

  @override
  Object? data() => _data;

  @override
  dynamic operator [](Object field) => _data[field];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

AlarmModel _offsetAlarm({
  required String id,
  required String baseTime,
  required List<bool> days,
  required int offsetDuration,
  required bool isOffsetBefore,
  String alarmDate = '',
  bool ringOn = false,
}) {
  final parts = baseTime.split(':');
  final baseMinutes = int.parse(parts[0]) * 60 + int.parse(parts[1]);
  final user = UserModel(
    id: 'u1',
    fullName: 'Test User',
    firstName: 'Test',
    lastName: 'User',
    email: 'test@example.com',
  );
  return AlarmModel.fromDocumentSnapshot(
    documentSnapshot: _FakeDocumentSnapshot(id, <String, dynamic>{
      'alarmTime': baseTime,
      'alarmID': id,
      'isEnabled': true,
      'isLocationEnabled': false,
      'locationConditionType': 2,
      'isSharedAlarmEnabled': true,
      'isWeatherEnabled': false,
      'weatherConditionType': 2,
      'activityConditionType': 2,
      'weatherTypes': <int>[],
      'location': '0.0,0.0',
      'isMathsEnabled': false,
      'mathsDifficulty': 0,
      'numMathsQuestions': 0,
      'isQrEnabled': false,
      'qrValue': '',
      'isShakeEnabled': false,
      'shakeTimes': 0,
      'isPedometerEnabled': false,
      'numberOfSteps': 0,
      'intervalToAlarm': 0,
      'isActivityEnabled': false,
      'activityInterval': 0,
      'minutesSinceMidnight': baseMinutes,
      'days': days,
      'sharedUserIds': <String>['u1'],
      'ownerId': 'owner-1',
      'ownerName': 'Owner',
      'lastEditedUserId': 'owner-1',
      'mutexLock': false,
      'label': id,
      'isOneTime': false,
      'snoozeDuration': 5,
      'maxSnoozeCount': 3,
      'gradient': 0,
      'ringtoneName': 'Digital Alarm 1',
      'note': '',
      'deleteAfterGoesOff': false,
      'showMotivationalQuote': false,
      'volMax': 1.0,
      'volMin': 0.0,
      'activityMonitor': 0,
      'alarmDate': alarmDate,
      'profile': 'Default',
      'isGuardian': false,
      'guardianTimer': 0,
      'guardian': '',
      'isCall': false,
      'ringOn': ringOn,
      'isSunriseEnabled': false,
      'sunriseDuration': 30,
      'sunriseIntensity': 1.0,
      'sunriseColorScheme': 0,
      'timezoneId': '',
      'isTimezoneEnabled': false,
      'targetTimezoneOffset': 0,
      'offsetDetails': {
        'u1': {
          'offsetDuration': offsetDuration,
          'isOffsetBefore': isOffsetBefore,
        },
      },
    }),
    user: user,
  );
}

AlarmModel _alarm({
  required String id,
  required String time,
  List<bool>? days,
  String alarmDate = '',
  bool ringOn = false,
  bool isEnabled = true,
  int? minutesSinceMidnight,
}) {
  final parts = time.split(':');
  final computedMinutes = parts.length >= 2 &&
          int.tryParse(parts[0]) != null &&
          int.tryParse(parts[1]) != null
      ? int.parse(parts[0]) * 60 + int.parse(parts[1])
      : 0;
  return AlarmModel(
    alarmTime: time,
    alarmID: id,
    ownerId: 'owner',
    ownerName: 'Owner',
    lastEditedUserId: 'owner',
    mutexLock: false,
    isEnabled: isEnabled,
    days: days ?? List<bool>.filled(7, false),
    intervalToAlarm: 0,
    isActivityEnabled: false,
    minutesSinceMidnight: minutesSinceMidnight ?? computedMinutes,
    isLocationEnabled: false,
    locationConditionType: 2,
    isSharedAlarmEnabled: false,
    isWeatherEnabled: false,
    weatherConditionType: 2,
    activityConditionType: 2,
    location: '0.0,0.0',
    weatherTypes: const <int>[],
    isMathsEnabled: false,
    mathsDifficulty: 0,
    numMathsQuestions: 0,
    isShakeEnabled: false,
    shakeTimes: 0,
    isQrEnabled: false,
    qrValue: '',
    isPedometerEnabled: false,
    numberOfSteps: 0,
    activityInterval: 0,
    mainAlarmTime: time,
    label: id,
    isOneTime: false,
    snoozeDuration: 5,
    gradient: 0,
    ringtoneName: 'Digital Alarm 1',
    note: '',
    deleteAfterGoesOff: false,
    showMotivationalQuote: false,
    volMax: 1.0,
    volMin: 0.0,
    activityMonitor: 0,
    ringOn: ringOn,
    alarmDate: alarmDate,
    profile: 'Default',
    isGuardian: false,
    guardianTimer: 0,
    guardian: '',
    isCall: false,
    isSunriseEnabled: false,
    sunriseDuration: 30,
    sunriseIntensity: 1.0,
    sunriseColorScheme: 0,
  );
}

List<bool> _days(List<int> weekdays) {
  final list = List<bool>.filled(7, false);
  for (final day in weekdays) {
    list[day - 1] = true;
  }
  return list;
}

void main() {
  setUp(Utils.clearTimeUntilAlarmCache);

  group('tryParseAlarmDate', () {
    test('parses dates with trailing space and rejects invalid values', () {
      expect(
        Utils.tryParseAlarmDate('2026-12-25 '),
        DateTime(2026, 12, 25),
      );
      expect(Utils.tryParseAlarmDate(''), isNull);
      expect(Utils.tryParseAlarmDate('2026-02-30'), isNull);
      expect(Utils.tryParseAlarmDate('999999-01-01'), isNull);
      expect(Utils.tryParseAlarmDate('not-a-date'), isNull);
    });
  });

  group('repeating and one-time next occurrence', () {
    test('advances passed Sunday repeating alarm behind upcoming alarm', () {
      final now = DateTime(2026, 12, 20, 21, 21); // Sunday
      final passed = _alarm(
        id: 'sun-8am',
        time: '08:00',
        days: _days([DateTime.sunday]),
      );
      final upcoming = _alarm(
        id: 'sun-1131pm',
        time: '23:31',
        days: _days([DateTime.sunday]),
      );
      final fallback =
          _alarm(id: 'fallback', time: '', minutesSinceMidnight: -1);

      expect(
        Utils.getNextOccurrenceDateTime(
          passed,
          now: now,
          treatCurrentMinuteAsPassed: true,
        ),
        DateTime(2026, 12, 27, 8, 0),
      );
      expect(
        Utils.selectLatestAlarm(
          [passed, upcoming],
          fallback,
          wantNextAlarm: true,
          now: now,
        ).alarmID,
        'sun-1131pm',
      );
      final sorted = [passed, upcoming]..sort(
          (a, b) => Utils.compareAlarmsByNextOccurrence(a, b, now: now),
        );
      expect(sorted.map((a) => a.alarmID).toList(), ['sun-1131pm', 'sun-8am']);
    });

    test('wraps passed multi-day repeating alarm to next active weekday', () {
      final now = DateTime(2026, 12, 20, 21, 21); // Sunday
      final sunMon = _alarm(
        id: 'sun-mon',
        time: '08:00',
        days: _days([DateTime.sunday, DateTime.monday]),
      );

      expect(
        Utils.getNextOccurrenceDateTime(
          sunMon,
          now: now,
          treatCurrentMinuteAsPassed: true,
        ),
        DateTime(2026, 12, 21, 8, 0),
      );
    });

    test('rolls 23:59 past midnight and preserves 00:00 alarm', () {
      final now = DateTime(2026, 12, 20, 23, 59, 30);
      final midnight = _alarm(id: 'midnight', time: '00:00');
      final sameMinute = _alarm(id: 'same', time: '23:59');

      expect(
        Utils.getNextOccurrenceDateTime(
          midnight,
          now: now,
          treatCurrentMinuteAsPassed: true,
        ),
        DateTime(2026, 12, 21, 0, 0),
      );
      expect(
        Utils.getNextOccurrenceDateTime(
          sameMinute,
          now: now,
          treatCurrentMinuteAsPassed: true,
        ),
        DateTime(2026, 12, 21, 23, 59),
      );
    });

    test('handles ringOn, future alarmDate, and stale repeating date', () {
      final now = DateTime(2026, 12, 21, 10, 0); // Monday

      final ringOnToday = _alarm(
        id: 'ring-today',
        time: '12:00',
        alarmDate: '2026-12-21 ',
        ringOn: true,
      );
      final ringOnFuture = _alarm(
        id: 'ring-future',
        time: '07:00',
        alarmDate: '2026-12-25',
        ringOn: true,
      );
      final ringOnPast = _alarm(
        id: 'ring-past',
        time: '09:00',
        alarmDate: '2026-12-21',
        ringOn: true,
      );
      final ringOnBadYear = _alarm(
        id: 'ring-bad',
        time: '09:00',
        alarmDate: '999999-01-01',
        ringOn: true,
      );
      final repeatingStaleDate = _alarm(
        id: 'rep-stale',
        time: '11:00',
        days: _days([DateTime.monday]),
        alarmDate: '2026-12-30',
        ringOn: false,
      );
      final oneTimeFutureDate = _alarm(
        id: 'one-future',
        time: '08:00',
        alarmDate: '2026-12-24',
        ringOn: false,
      );

      expect(
        Utils.getNextOccurrenceDateTime(ringOnToday, now: now),
        DateTime(2026, 12, 21, 12, 0),
      );
      expect(
        Utils.getNextOccurrenceDateTime(ringOnFuture, now: now),
        DateTime(2026, 12, 25, 7, 0),
      );
      expect(Utils.getNextOccurrenceDateTime(ringOnPast, now: now), isNull);
      expect(Utils.getNextOccurrenceDateTime(ringOnBadYear, now: now), isNull);
      expect(
        Utils.getNextOccurrenceDateTime(repeatingStaleDate, now: now),
        DateTime(2026, 12, 21, 11, 0),
      );
      expect(
        Utils.getNextOccurrenceDateTime(oneTimeFutureDate, now: now),
        DateTime(2026, 12, 24, 8, 0),
      );
    });
  });

  group('selectLatestAlarm recent-trigger lookback', () {
    test('keeps fired repeating alarm on delayed startup', () {
      final now = DateTime(2026, 12, 21, 8, 1); // Monday 08:01
      final repeating = _alarm(
        id: 'mon-8am',
        time: '08:00',
        days: _days([DateTime.monday]),
      );
      final earlier = _alarm(
        id: 'mon-7am',
        time: '07:00',
        days: _days([DateTime.monday]),
      );
      final upcoming = _alarm(id: 'one-9am', time: '09:00');
      final fallback =
          _alarm(id: 'fallback', time: '', minutesSinceMidnight: -1);

      expect(
        Utils.selectLatestAlarm(
          [repeating, earlier, upcoming],
          fallback,
          wantNextAlarm: false,
          now: now,
        ).alarmID,
        'mon-8am',
      );
    });

    test('rejects future alarm 30s away and supports midnight lookback', () {
      final futureAlarm = _alarm(id: 'future', time: '08:01');
      final passedAlarm = _alarm(id: 'passed', time: '07:55');
      final fallback =
          _alarm(id: 'fallback', time: '', minutesSinceMidnight: -1);

      expect(
        Utils.selectLatestAlarm(
          [futureAlarm, passedAlarm],
          fallback,
          wantNextAlarm: false,
          now: DateTime(2026, 12, 21, 8, 0, 30),
        ).alarmID,
        'passed',
      );

      final midnightPrev = _alarm(
        id: 'prev-2359',
        time: '23:59',
        days: _days([DateTime.sunday]),
      );
      final laterToday = _alarm(id: 'today-0100', time: '01:00');
      expect(
        Utils.selectLatestAlarm(
          [midnightPrev, laterToday],
          fallback,
          wantNextAlarm: false,
          now: DateTime(2026, 12, 21, 0, 1), // Monday 00:01
        ).alarmID,
        'prev-2359',
      );
    });

    test('handles DST fall-back overlap and spring-forward lookback', () {
      final nowUtc = DateTime.utc(2026, 11, 1, 6, 30);
      final localNow = nowUtc.toLocal();
      final isEastern = localNow.timeZoneOffset == const Duration(hours: -5) &&
          DateTime.utc(2026, 11, 1, 5, 30).toLocal().timeZoneOffset ==
              const Duration(hours: -4);

      if (isEastern) {
        final oneThirty = _alarm(
          id: 'at-0130',
          time: '01:30',
          days: _days([DateTime.sunday]),
        );
        final oneTwenty = _alarm(
          id: 'at-0120',
          time: '01:20',
          days: _days([DateTime.sunday]),
        );
        final fallback =
            _alarm(id: 'fallback', time: '', minutesSinceMidnight: -1);

        expect(
          Utils.selectLatestAlarm(
            [oneTwenty, oneThirty],
            fallback,
            wantNextAlarm: false,
            now: localNow,
          ).alarmID,
          'at-0130',
        );

        final springNow = DateTime.utc(2026, 3, 8, 7, 30).toLocal();
        final springAlarm = _alarm(
          id: 'spring-0230',
          time: '02:30',
          days: _days([DateTime.sunday]),
        );
        final next = Utils.getNextOccurrenceDateTime(
          springAlarm,
          now: springNow,
          treatCurrentMinuteAsPassed: false,
        );
        expect(next, DateTime(2026, 3, 8, 2, 30));
      } else {
        final springNow = DateTime(2026, 3, 8, 3, 30);
        final alarm = _alarm(
          id: 'non-dst',
          time: '03:20',
          days: _days([DateTime.sunday]),
        );
        final fallback =
            _alarm(id: 'fallback', time: '', minutesSinceMidnight: -1);
        expect(
          Utils.selectLatestAlarm(
            [alarm],
            fallback,
            wantNextAlarm: false,
            now: springNow,
          ).alarmID,
          'non-dst',
        );
      }
    });
  });

  group('getFirstScheduledAlarm and timeUntilAlarm', () {
    test('compares repeating and one-time alarms without double-day shift', () {
      final now = DateTime(2026, 12, 20, 21, 0); // Sunday 21:00
      final repeating = _alarm(
        id: 'mon-8am',
        time: '08:00',
        days: _days([DateTime.monday]),
      );
      final oneTime = _alarm(id: 'tomorrow-9am', time: '09:00');
      final sentinel = _alarm(
        id: 'sentinel',
        time: '',
        minutesSinceMidnight: -1,
        isEnabled: false,
      );

      expect(
        Utils.getFirstScheduledAlarm(
          repeating,
          oneTime,
          now: now,
          treatCurrentMinuteAsPassed: true,
        ).alarmID,
        'mon-8am',
      );
      expect(
        Utils.getFirstScheduledAlarm(sentinel, oneTime, now: now).alarmID,
        'tomorrow-9am',
      );
    });

    test('invalidates cache after occurrence passes and ignores stale date',
        () {
      final first = Utils.timeUntilAlarm(
        const TimeOfDay(hour: 8, minute: 0),
        _days([DateTime.monday]),
        DateTime(2026, 12, 30),
        DateTime(2026, 12, 21, 7, 59, 30),
      );
      expect(first, 'less than 1 minute');

      final afterPass = Utils.timeUntilAlarm(
        const TimeOfDay(hour: 8, minute: 0),
        _days([DateTime.monday]),
        DateTime(2026, 12, 30),
        DateTime(2026, 12, 21, 8, 0, 10),
      );
      expect(afterPass, '6 days 23 hours');
    });
  });

  group('shared alarm personal offset day displacement', () {
    test('handles midnight crossing backward for repeating alarm', () {
      final alarm = _offsetAlarm(
        id: 'mon-before',
        baseTime: '00:10',
        days: _days([DateTime.monday]),
        offsetDuration: 20,
        isOffsetBefore: true,
      );
      final fallback =
          _alarm(id: 'fallback', time: '', minutesSinceMidnight: -1);

      expect(
        Utils.getNextOccurrenceDateTime(
          alarm,
          now: DateTime(2026, 12, 20, 22, 0), // Sunday 22:00
          treatCurrentMinuteAsPassed: true,
        ),
        DateTime(2026, 12, 20, 23, 50),
      );
      expect(
        Utils.getNextOccurrenceDateTime(
          alarm,
          now: DateTime(2026, 12, 20, 23, 55), // Sunday 23:55
          treatCurrentMinuteAsPassed: true,
        ),
        DateTime(2026, 12, 27, 23, 50),
      );
      expect(
        Utils.selectLatestAlarm(
          [alarm],
          fallback,
          wantNextAlarm: false,
          now: DateTime(2026, 12, 20, 23, 51), // Sunday 23:51
        ).alarmID,
        'mon-before',
      );
    });

    test('handles midnight crossing forward for repeating alarm', () {
      final alarm = _offsetAlarm(
        id: 'sun-after',
        baseTime: '23:50',
        days: _days([DateTime.sunday]),
        offsetDuration: 20,
        isOffsetBefore: false,
      );
      final fallback =
          _alarm(id: 'fallback', time: '', minutesSinceMidnight: -1);

      expect(
        Utils.getNextOccurrenceDateTime(
          alarm,
          now: DateTime(2026, 12, 20, 23, 40), // Sunday 23:40
          treatCurrentMinuteAsPassed: true,
        ),
        DateTime(2026, 12, 21, 0, 10),
      );
      expect(
        Utils.getNextOccurrenceDateTime(
          alarm,
          now: DateTime(2026, 12, 21, 0, 5), // Monday 00:05
          treatCurrentMinuteAsPassed: true,
        ),
        DateTime(2026, 12, 21, 0, 10),
      );
      expect(
        Utils.getNextOccurrenceDateTime(
          alarm,
          now: DateTime(2026, 12, 21, 0, 15), // Monday 00:15
          treatCurrentMinuteAsPassed: true,
        ),
        DateTime(2026, 12, 28, 0, 10),
      );
      expect(
        Utils.selectLatestAlarm(
          [alarm],
          fallback,
          wantNextAlarm: false,
          now: DateTime(2026, 12, 21, 0, 12), // Monday 00:12
        ).alarmID,
        'sun-after',
      );
    });

    test('handles midnight crossing for ringOn date-specific alarm', () {
      final alarm = _offsetAlarm(
        id: 'ringon-before',
        baseTime: '00:10',
        days: List<bool>.filled(7, false),
        offsetDuration: 20,
        isOffsetBefore: true,
        alarmDate: '2026-12-21', // Monday
        ringOn: true,
      );
      final fallback =
          _alarm(id: 'fallback', time: '', minutesSinceMidnight: -1);

      expect(
        Utils.getNextOccurrenceDateTime(
          alarm,
          now: DateTime(2026, 12, 20, 22, 0), // Sunday 22:00
          treatCurrentMinuteAsPassed: true,
        ),
        DateTime(2026, 12, 20, 23, 50),
      );
      expect(
        Utils.getNextOccurrenceDateTime(
          alarm,
          now: DateTime(2026, 12, 20, 23, 55), // Sunday 23:55
          treatCurrentMinuteAsPassed: true,
        ),
        isNull,
      );
      expect(
        Utils.getNextOccurrenceDateTime(
          alarm,
          now: DateTime(2026, 12, 21, 0, 5), // Monday 00:05
          treatCurrentMinuteAsPassed: true,
        ),
        isNull,
      );
      expect(
        Utils.selectLatestAlarm(
          [alarm],
          fallback,
          wantNextAlarm: false,
          now: DateTime(2026, 12, 20, 23, 51), // Sunday 23:51
        ).alarmID,
        'ringon-before',
      );
    });

    test('encodeNativeRepeatDays shifts weekday mask across midnight', () {
      final monNoOffset = _alarm(
        id: 'mon',
        time: '08:00',
        days: _days([DateTime.monday]),
      );
      final monBefore = _offsetAlarm(
        id: 'mon-before',
        baseTime: '00:10',
        days: _days([DateTime.monday]),
        offsetDuration: 20,
        isOffsetBefore: true,
      );
      final sunAfter = _offsetAlarm(
        id: 'sun-after',
        baseTime: '23:50',
        days: _days([DateTime.sunday]),
        offsetDuration: 20,
        isOffsetBefore: false,
      );
      final oneTime = _alarm(id: 'once', time: '08:00');
      final ringOnWithDays = _alarm(
        id: 'ringon-with-days',
        time: '08:00',
        days: _days([DateTime.monday]),
        alarmDate: '2026-12-25',
        ringOn: true,
      );

      expect(Utils.encodeNativeRepeatDays(monNoOffset), '0100000');
      expect(Utils.encodeNativeRepeatDays(monBefore), '1000000');
      expect(Utils.encodeNativeRepeatDays(sunAfter), '0100000');
      expect(Utils.encodeNativeRepeatDays(oneTime), '0000000');
      expect(Utils.encodeNativeRepeatDays(ringOnWithDays), '0000000');
    });

    test('applies personal offset as wall-clock adjustment across DST', () {
      final fallBackNow = DateTime.utc(2026, 11, 1, 6, 30).toLocal();
      final isEastern =
          fallBackNow.timeZoneOffset == const Duration(hours: -5) &&
              DateTime.utc(2026, 11, 1, 5, 30).toLocal().timeZoneOffset ==
                  const Duration(hours: -4);

      if (isEastern) {
        // 2026-03-08 spring-forward: 03:10 base with -90m -> 01:40 EST
        final springAlarm = _offsetAlarm(
          id: 'spring-90m',
          baseTime: '03:10',
          days: _days([DateTime.sunday]),
          offsetDuration: 90,
          isOffsetBefore: true,
        );
        final expected0140Est = DateTime.utc(2026, 3, 8, 6, 40).toLocal();
        expect(
          Utils.getNextOccurrenceDateTime(
            springAlarm,
            now: DateTime.utc(2026, 3, 8, 6, 0).toLocal(), // 01:00 EST
            treatCurrentMinuteAsPassed: true,
          ),
          expected0140Est,
        );

        final fallback =
            _alarm(id: 'fallback', time: '', minutesSinceMidnight: -1);
        expect(
          Utils.selectLatestAlarm(
            [springAlarm],
            fallback,
            wantNextAlarm: false,
            now: DateTime.utc(2026, 3, 8, 6, 45).toLocal(), // 01:45 EST
          ).alarmID,
          'spring-90m',
        );

        // 2027-03-14 spring-forward: 03:30 base with -60m -> 02:30 -> 03:30 EDT
        final springGapAlarm = _offsetAlarm(
          id: 'spring-gap',
          baseTime: '03:30',
          days: _days([DateTime.sunday]),
          offsetDuration: 60,
          isOffsetBefore: true,
        );
        expect(
          Utils.getNextOccurrenceDateTime(
            springGapAlarm,
            now: DateTime.utc(2027, 3, 14, 6, 0).toLocal(), // 01:00 EST
            treatCurrentMinuteAsPassed: true,
          ),
          DateTime.utc(2027, 3, 14, 7, 30).toLocal(), // 03:30 EDT
        );

        // 2026-11-01 fall-back: 02:00 base with -30m -> ambiguous 01:30
        final fallBackAlarm = _offsetAlarm(
          id: 'fallback-30m',
          baseTime: '02:00',
          days: _days([DateTime.sunday]),
          offsetDuration: 30,
          isOffsetBefore: true,
        );
        expect(
          Utils.getNextOccurrenceDateTime(
            fallBackAlarm,
            // 01:30 EDT (first occurrence)
            now: DateTime.utc(2026, 11, 1, 5, 30).toLocal(),
            treatCurrentMinuteAsPassed: true,
          ),
          fallBackNow, // 01:30 EST (second occurrence)
        );
        final olderAlarm = _alarm(
          id: 'older-0120',
          time: '01:20',
          days: _days([DateTime.sunday]),
        );
        expect(
          Utils.selectLatestAlarm(
            [olderAlarm, fallBackAlarm],
            fallback,
            wantNextAlarm: false,
            now: fallBackNow, // 01:30 EST
          ).alarmID,
          'fallback-30m',
        );
      } else {
        final normalAlarm = _offsetAlarm(
          id: 'normal-90m',
          baseTime: '03:10',
          days: _days([DateTime.sunday]),
          offsetDuration: 90,
          isOffsetBefore: true,
        );
        expect(
          Utils.getNextOccurrenceDateTime(
            normalAlarm,
            now: DateTime(2026, 3, 8, 1, 0),
            treatCurrentMinuteAsPassed: true,
          ),
          DateTime(2026, 3, 8, 1, 40),
        );
      }
    });
  });
}
