import 'package:cloud_firestore/cloud_firestore.dart' as firestore;
import 'package:flutter_test/flutter_test.dart';
import 'package:ultimate_alarm_clock/app/data/models/alarm_model.dart';
import 'package:ultimate_alarm_clock/app/data/models/user_model.dart';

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

Map<String, dynamic> _baseFirestoreData({
  bool isSharedAlarmEnabled = true,
  dynamic offsetDetails,
  int? smartControlCombinationType,
}) {
  return <String, dynamic>{
    'alarmTime': '08:00',
    'alarmID': 'alarm-1',
    'isEnabled': true,
    'isLocationEnabled': false,
    'locationConditionType': 2,
    'isSharedAlarmEnabled': isSharedAlarmEnabled,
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
    'minutesSinceMidnight': 480,
    'days': <bool>[true, false, false, false, false, false, false],
    'sharedUserIds': <String>['u1'],
    'ownerId': 'owner-1',
    'ownerName': 'Owner',
    'lastEditedUserId': 'owner-1',
    'mutexLock': false,
    'label': 'Morning',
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
    'alarmDate': '2026-12-23 ',
    'profile': 'Default',
    'isGuardian': false,
    'guardianTimer': 0,
    'guardian': '',
    'isCall': false,
    'ringOn': false,
    'isSunriseEnabled': false,
    'sunriseDuration': 30,
    'sunriseIntensity': 1.0,
    'sunriseColorScheme': 0,
    'timezoneId': '',
    'isTimezoneEnabled': false,
    'targetTimezoneOffset': 0,
    if (offsetDetails != null) 'offsetDetails': offsetDetails,
    if (smartControlCombinationType != null)
      'smartControlCombinationType': smartControlCombinationType,
  };
}

void main() {
  final user = UserModel(
    id: 'u1',
    fullName: 'Test User',
    firstName: 'Test',
    lastName: 'User',
    email: 'test@example.com',
  );

  group('AlarmModel.fromDocumentSnapshot', () {
    test('parses Map offsetDetails with zero and non-zero offsetDuration', () {
      final zeroOffset = AlarmModel.fromDocumentSnapshot(
        documentSnapshot: _FakeDocumentSnapshot(
          'doc-1',
          _baseFirestoreData(
            offsetDetails: {
              'u1': {'offsetDuration': 0, 'offsettedTime': '07:45'},
            },
            smartControlCombinationType: 1,
          ),
        ),
        user: user,
      );
      expect(zeroOffset.alarmTime, '08:00');
      expect(zeroOffset.minutesSinceMidnight, 480);
      expect(zeroOffset.mainAlarmTime, '08:00');
      expect(zeroOffset.smartControlCombinationType, 1);

      final nonZeroOffset = AlarmModel.fromDocumentSnapshot(
        documentSnapshot: _FakeDocumentSnapshot(
          'doc-2',
          _baseFirestoreData(
            offsetDetails: {
              'u1': {'offsetDuration': 15, 'offsettedTime': '07:45'},
            },
          ),
        ),
        user: user,
      );
      expect(nonZeroOffset.alarmTime, '07:45');
      expect(nonZeroOffset.minutesSinceMidnight, 465);
      expect(nonZeroOffset.mainAlarmTime, '08:00');
    });

    test('parses List offsetDetails for matching and non-matching users', () {
      final matched = AlarmModel.fromDocumentSnapshot(
        documentSnapshot: _FakeDocumentSnapshot(
          'doc-3',
          _baseFirestoreData(
            offsetDetails: [
              {'userId': 'u1', 'offsetDuration': 10, 'offsettedTime': '08:10'},
            ],
          ),
        ),
        user: user,
      );
      expect(matched.alarmTime, '08:10');
      expect(matched.minutesSinceMidnight, 490);

      final unmatched = AlarmModel.fromDocumentSnapshot(
        documentSnapshot: _FakeDocumentSnapshot(
          'doc-4',
          _baseFirestoreData(
            offsetDetails: [
              {
                'userId': 'other',
                'offsetDuration': 10,
                'offsettedTime': '08:10',
              },
            ],
          ),
        ),
        user: user,
      );
      expect(unmatched.alarmTime, '08:00');
      expect(unmatched.minutesSinceMidnight, 480);
    });

    test('handles missing offsetDetails and smartControlCombinationType', () {
      final model = AlarmModel.fromDocumentSnapshot(
        documentSnapshot: _FakeDocumentSnapshot('doc-5', _baseFirestoreData()),
        user: user,
      );
      expect(model.offsetDetails, isNull);
      expect(model.alarmTime, '08:00');
      expect(model.minutesSinceMidnight, 480);
      expect(model.smartControlCombinationType, 0);
    });

    test('derives personal time from base time instead of stale offsettedTime',
        () {
      final data = _baseFirestoreData(
        offsetDetails: {
          'u1': {
            'offsetDuration': 20,
            'isOffsetBefore': true,
            'offsettedTime': '23:50', // stale from previous base 00:10
          },
        },
      )
        ..['alarmTime'] = '01:00'
        ..['minutesSinceMidnight'] = 60;

      final model = AlarmModel.fromDocumentSnapshot(
        documentSnapshot: _FakeDocumentSnapshot('doc-stale', data),
        user: user,
      );
      expect(model.alarmTime, '00:40');
      expect(model.minutesSinceMidnight, 40);
      expect(model.effectiveBaseAlarmTime, '01:00');
      expect(model.effectiveUserOffsetMinutes, -20);
    });
  });

  group('AlarmModel.fromMap', () {
    test('toMap keeps shared base time on toggle and preserves explicit edits',
        () {
      final data = _baseFirestoreData(
        offsetDetails: {
          'u1': {
            'offsetDuration': 20,
            'isOffsetBefore': true,
            'offsettedTime': '07:40',
          },
        },
      );
      final personalized = AlarmModel.fromDocumentSnapshot(
        documentSnapshot: _FakeDocumentSnapshot('doc-toggle', data),
        user: user,
      );
      expect(personalized.alarmTime, '07:40');
      expect(personalized.minutesSinceMidnight, 460);

      personalized.isEnabled = false;
      final toggledMap = AlarmModel.toMap(personalized);
      expect(toggledMap['alarmTime'], '08:00');
      expect(toggledMap['minutesSinceMidnight'], 480);
      expect(toggledMap['isEnabled'], isFalse);

      // Direct mutation to base time is preserved in serialization.
      personalized.alarmTime = '09:15';
      personalized.minutesSinceMidnight = 555;
      final editedMap = AlarmModel.toMap(personalized);
      expect(editedMap['alarmTime'], '09:15');
      expect(editedMap['minutesSinceMidnight'], 555);
      expect(personalized.effectiveUserOffsetMinutes, 0);

      // Freshly constructed AlarmModel writes its explicit time directly.
      final fresh = AlarmModel.fromMap(editedMap);
      expect(AlarmModel.toMap(fresh)['alarmTime'], '09:15');
      expect(AlarmModel.toMap(fresh)['minutesSinceMidnight'], 555);
    });

    test('round-trips from toMap', () {
      final source = AlarmModel.fromDocumentSnapshot(
        documentSnapshot: _FakeDocumentSnapshot(
          'doc-6',
          _baseFirestoreData(
            isSharedAlarmEnabled: false,
            smartControlCombinationType: 1,
          ),
        ),
        user: user,
      );
      final restored = AlarmModel.fromMap(AlarmModel.toMap(source));
      expect(restored.alarmID, source.alarmID);
      expect(restored.alarmTime, source.alarmTime);
      expect(restored.minutesSinceMidnight, source.minutesSinceMidnight);
      expect(restored.days, source.days);
      expect(restored.smartControlCombinationType, 1);
    });
  });
}
