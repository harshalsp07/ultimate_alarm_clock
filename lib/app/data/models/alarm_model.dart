import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart' as firestore;

import 'package:isar/isar.dart';
import 'package:ultimate_alarm_clock/app/data/models/user_model.dart';

part 'alarm_model.g.dart';

@collection
class AlarmModel {
  Id isarId = Isar.autoIncrement;

  String? firestoreId;
  late String alarmTime;
  late String alarmID;
  late bool isEnabled;
  late bool isLocationEnabled;
  late int locationConditionType; 
  late bool isSharedAlarmEnabled;
  late bool isWeatherEnabled;
  late int weatherConditionType; 
  late int activityConditionType;
  late bool isMathsEnabled;
  late bool isShakeEnabled;
  late bool isQrEnabled;
  late bool isPedometerEnabled;
  late int intervalToAlarm;
  late bool isActivityEnabled;
  late String location;
  late int activityInterval;
  late int minutesSinceMidnight;
  late List<bool> days;
  late List<int> weatherTypes;
  late int shakeTimes;
  late int numberOfSteps;
  late int numMathsQuestions;
  late int mathsDifficulty;
  late String qrValue;
  List<String>? sharedUserIds;
  late String ownerId;
  late String ownerName;
  late String lastEditedUserId;
  late bool mutexLock;
  String? mainAlarmTime;
  late String label;
  late bool isOneTime;
  late int snoozeDuration;
  late int maxSnoozeCount;
  late int gradient;
  late String ringtoneName;
  late String note;
  late bool deleteAfterGoesOff;
  late bool showMotivationalQuote;
  late double volMax;
  late double volMin;
  late int activityMonitor;
  late String alarmDate;
  late bool ringOn;
  late String profile;
  late bool isGuardian;
  late int guardianTimer;
  late String guardian;
  late bool isCall;
  late bool isSunriseEnabled;
  late int sunriseDuration;
  late double sunriseIntensity;
  late int sunriseColorScheme;
  late String timezoneId;
  late bool isTimezoneEnabled;
  late int targetTimezoneOffset;
  late int smartControlCombinationType;
  @ignore
  List<Map>? offsetDetails;
  @ignore
  int _userOffsetMinutes = 0;
  @ignore
  String? _baseAlarmTime;
  @ignore
  int? _baseMinutesSinceMidnight;
  @ignore
  String? _personalizedAlarmTime;
  @ignore
  int? _personalizedMinutesSinceMidnight;

  @ignore
  int get effectiveUserOffsetMinutes {
    if (_personalizedAlarmTime != null &&
        alarmTime == _personalizedAlarmTime &&
        minutesSinceMidnight == _personalizedMinutesSinceMidnight) {
      return _userOffsetMinutes;
    }
    return 0;
  }

  @ignore
  String? get effectiveBaseAlarmTime {
    if (_baseAlarmTime != null &&
        alarmTime == _personalizedAlarmTime &&
        minutesSinceMidnight == _personalizedMinutesSinceMidnight) {
      return _baseAlarmTime;
    }
    return null;
  }

  AlarmModel(
      {required this.alarmTime,
      required this.alarmID,
      this.sharedUserIds = const [],
      required this.ownerId,
      required this.ownerName,
      required this.lastEditedUserId,
      required this.mutexLock,
      this.isEnabled = true,
      required this.days,
      required this.intervalToAlarm,
      required this.isActivityEnabled,
      required this.minutesSinceMidnight,
      required this.isLocationEnabled,
      required this.locationConditionType,
      required this.isSharedAlarmEnabled,
      required this.isWeatherEnabled,
      required this.weatherConditionType,
      required this.activityConditionType,
      required this.location,
      required this.weatherTypes,
      required this.isMathsEnabled,
      required this.mathsDifficulty,
      required this.numMathsQuestions,
      required this.isShakeEnabled,
      required this.shakeTimes,
      required this.isQrEnabled,
      required this.qrValue,
      required this.isPedometerEnabled,
      required this.numberOfSteps,
      required this.activityInterval,
      this.offsetDetails = const [{}],
      required this.mainAlarmTime,
      required this.label,
      required this.isOneTime,
      required this.snoozeDuration,
      this.maxSnoozeCount = 3,
      required this.gradient,
      required this.ringtoneName,
      required this.note,
      required this.deleteAfterGoesOff,
      required this.showMotivationalQuote,
      required this.volMax,
      required this.volMin,
      required this.activityMonitor,
      required this.ringOn,
      required this.alarmDate,
      required this.profile,
      required this.isGuardian,
      required this.guardianTimer,
      required this.guardian,
      required this.isCall,
      required this.isSunriseEnabled,
      required this.sunriseDuration,
      required this.sunriseIntensity,
      required this.sunriseColorScheme,
      this.timezoneId = '',
      this.isTimezoneEnabled = false,
      this.targetTimezoneOffset = 0,
      this.smartControlCombinationType = 0});

  AlarmModel.fromDocumentSnapshot({
    required firestore.DocumentSnapshot documentSnapshot,
    required UserModel? user,
  }) {
    final rawData = documentSnapshot.data();
    final data = rawData is Map
        ? Map<String, dynamic>.from(rawData)
        : <String, dynamic>{};

    // Making sure the alarms work with the offsets
    isSharedAlarmEnabled = _asBool(data['isSharedAlarmEnabled'], false);

    final offsetDetailsRaw = data['offsetDetails'];
    if (offsetDetailsRaw is Map) {
      final offsetDetailsMap = Map<String, dynamic>.from(offsetDetailsRaw);
      offsetDetails = offsetDetailsMap.entries
          .where((entry) => entry.value is Map)
          .map((entry) {
        final entryData = Map<String, dynamic>.from(entry.value as Map);
        entryData['userId'] = entry.key;
        return entryData;
      }).toList();
    } else if (offsetDetailsRaw is List) {
      offsetDetails = offsetDetailsRaw
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList();
    } else {
      offsetDetails = null;
    }

    final rawAlarmTime = _asString(data['alarmTime'], '').trim();
    final rawMainAlarmTime = _asString(data['mainAlarmTime'], '').trim();
    final baseAlarmTime = rawAlarmTime.isNotEmpty
        ? rawAlarmTime
        : (rawMainAlarmTime.isNotEmpty ? rawMainAlarmTime : '00:00');
    mainAlarmTime =
        rawMainAlarmTime.isNotEmpty ? rawMainAlarmTime : baseAlarmTime;
    final parsedBase = _parseHourMinute(baseAlarmTime);
    final baseMinutes = _asInt(
      data['minutesSinceMidnight'],
      parsedBase != null ? parsedBase.$1 * 60 + parsedBase.$2 : 0,
    );
    alarmTime = baseAlarmTime;
    minutesSinceMidnight = baseMinutes;

    if (isSharedAlarmEnabled && user != null && offsetDetails != null) {
      final matchingOffsets = offsetDetails!
          .where((entry) => entry['userId'] == user.id)
          .toList();

      if (matchingOffsets.isNotEmpty) {
        final offsetData = matchingOffsets.first;
        final offsetDuration = _asInt(offsetData['offsetDuration'], 0);
        if (offsetDuration > 0) {
          if (offsetData.containsKey('isOffsetBefore') &&
              offsetData['isOffsetBefore'] != null &&
              parsedBase != null) {
            final isOffsetBefore =
                _asBool(offsetData['isOffsetBefore'], true);
            final signedOffset =
                isOffsetBefore ? -offsetDuration : offsetDuration;
            final baseTotal = parsedBase.$1 * 60 + parsedBase.$2;
            final personalTotal =
                ((baseTotal + signedOffset) % 1440 + 1440) % 1440;
            final hh = (personalTotal ~/ 60).toString().padLeft(2, '0');
            final mm = (personalTotal % 60).toString().padLeft(2, '0');
            alarmTime = '$hh:$mm';
            minutesSinceMidnight = personalTotal;
            _userOffsetMinutes = signedOffset;
            _baseAlarmTime = baseAlarmTime;
            _baseMinutesSinceMidnight = baseMinutes;
            _personalizedAlarmTime = alarmTime;
            _personalizedMinutesSinceMidnight = minutesSinceMidnight;
          } else {
            final offsettedTime =
                _asString(offsetData['offsettedTime'], '').trim();
            final parsed = _parseHourMinute(offsettedTime);
            if (parsed != null) {
              final personalTotal = parsed.$1 * 60 + parsed.$2;
              alarmTime = offsettedTime;
              minutesSinceMidnight = personalTotal;
              if (parsedBase != null) {
                final baseTotal = parsedBase.$1 * 60 + parsedBase.$2;
                final beforeTotal =
                    ((baseTotal - offsetDuration) % 1440 + 1440) % 1440;
                final afterTotal =
                    ((baseTotal + offsetDuration) % 1440 + 1440) % 1440;
                if (personalTotal == beforeTotal) {
                  _userOffsetMinutes = -offsetDuration;
                } else if (personalTotal == afterTotal) {
                  _userOffsetMinutes = offsetDuration;
                }
              }
              _baseAlarmTime = baseAlarmTime;
              _baseMinutesSinceMidnight = baseMinutes;
              _personalizedAlarmTime = alarmTime;
              _personalizedMinutesSinceMidnight = minutesSinceMidnight;
            }
          }
        }
      }
    }
    snoozeDuration = _asInt(data['snoozeDuration'], 0);
    maxSnoozeCount = _asInt(data['maxSnoozeCount'], 3);
    gradient = _asInt(data['gradient'], 0);
    label = _asString(data['label'], '');
    isOneTime = _asBool(data['isOneTime'], false);
    firestoreId = documentSnapshot.id;
    alarmID = _asString(data['alarmID'], documentSnapshot.id);
    sharedUserIds = _asStringList(data['sharedUserIds']);
    lastEditedUserId = _asString(data['lastEditedUserId'], '');
    mutexLock = _asBool(data['mutexLock'], false);
    ownerId = _asString(data['ownerId'], '');
    ownerName = _asString(data['ownerName'], '');
    days = _asBoolList(data['days']);
    isEnabled = _asBool(data['isEnabled'], true);
    intervalToAlarm = _asInt(data['intervalToAlarm'], 0);
    isActivityEnabled = _asBool(data['isActivityEnabled'], false);
    activityInterval = _asInt(data['activityInterval'], 0);

    isLocationEnabled = documentSnapshot['isLocationEnabled'];
    locationConditionType = documentSnapshot['locationConditionType'] ?? 2; 
    isWeatherEnabled = documentSnapshot['isWeatherEnabled'];
    weatherConditionType = documentSnapshot['weatherConditionType'] ?? 2; 
    activityConditionType = documentSnapshot['activityConditionType'] ?? 2; 
    weatherTypes = List<int>.from(documentSnapshot['weatherTypes']);
    location = documentSnapshot['location'];
    isMathsEnabled = documentSnapshot['isMathsEnabled'];
    mathsDifficulty = documentSnapshot['mathsDifficulty'];
    numMathsQuestions = documentSnapshot['numMathsQuestions'];
    isQrEnabled = documentSnapshot['isQrEnabled'];
    qrValue = documentSnapshot['qrValue'];
    isShakeEnabled = documentSnapshot['isShakeEnabled'];
    shakeTimes = documentSnapshot['shakeTimes'];
    isPedometerEnabled = documentSnapshot['isPedometerEnabled'];
    numberOfSteps = documentSnapshot['numberOfSteps'];
    ringtoneName = documentSnapshot['ringtoneName'];
    note = documentSnapshot['note'];
    deleteAfterGoesOff = documentSnapshot['deleteAfterGoesOff'];
    showMotivationalQuote = documentSnapshot['showMotivationalQuote'];

    volMax = _asDouble(data['volMax'], 1.0);
    volMin = _asDouble(data['volMin'], 0.0);

    activityMonitor = _asInt(data['activityMonitor'], 0);
    alarmDate = _asString(data['alarmDate'], '');
    profile = _asString(data['profile'], 'Default');

    isGuardian = documentSnapshot['isGuardian'];
    guardianTimer = documentSnapshot['guardianTimer'];
    guardian = documentSnapshot['guardian'];
    isCall = documentSnapshot['isCall'];
    ringOn = documentSnapshot['ringOn'];
    isSunriseEnabled = documentSnapshot['isSunriseEnabled'] ?? false;
    sunriseDuration = documentSnapshot['sunriseDuration'] ?? 30;
    sunriseIntensity = documentSnapshot['sunriseIntensity'] ?? 1.0;
    sunriseColorScheme = documentSnapshot['sunriseColorScheme'] ?? 0;
    timezoneId = documentSnapshot['timezoneId'] ?? '';
    isTimezoneEnabled = documentSnapshot['isTimezoneEnabled'] ?? false;
    targetTimezoneOffset = documentSnapshot['targetTimezoneOffset'] ?? 0;
    smartControlCombinationType =
        _asInt(data['smartControlCombinationType'], 0);
  }

  AlarmModel fromMapSQFlite(Map<String, dynamic> map) {
    return AlarmModel(
      alarmTime: map['alarmTime'],
      alarmID: map['alarmID'],
      isEnabled: map['isEnabled'] == 1,
      isLocationEnabled: map['isLocationEnabled'] == 1,
      locationConditionType: map['locationConditionType'] ?? 2, 
      isSharedAlarmEnabled: map['isSharedAlarmEnabled'] == 1,
      isWeatherEnabled: map['isWeatherEnabled'] == 1,
      weatherConditionType: map['weatherConditionType'] ?? 2, 
      activityConditionType: map['activityConditionType'] ?? 2, 
      location: map['location'],
      activityInterval: map['activityInterval'],
      minutesSinceMidnight: map['minutesSinceMidnight'],
      days: stringToBoolList(map['days']),
      weatherTypes: List<int>.from(jsonDecode(map['weatherTypes'])),
      isMathsEnabled: map['isMathsEnabled'] == 1,
      mathsDifficulty: map['mathsDifficulty'],
      numMathsQuestions: map['numMathsQuestions'],
      isShakeEnabled: map['isShakeEnabled'] == 1,
      shakeTimes: map['shakeTimes'],
      isQrEnabled: map['isQrEnabled'] == 1,
      qrValue: map['qrValue'],
      isPedometerEnabled: map['isPedometerEnabled'] == 1,
      numberOfSteps: map['numberOfSteps'],
      intervalToAlarm: map['intervalToAlarm'],
      isActivityEnabled: map['isActivityEnabled'] == 1,
      sharedUserIds: map['sharedUserIds'] != null
          ? List<String>.from(jsonDecode(map['sharedUserIds']))
          : null,
      ownerId: map['ownerId'],
      ownerName: map['ownerName'],
      lastEditedUserId: map['lastEditedUserId'],
      mutexLock: map['mutexLock'] == 1,
      mainAlarmTime: map['mainAlarmTime'],
      label: map['label'],
      isOneTime: map['isOneTime'] == 1,
      snoozeDuration: map['snoozeDuration'],
      maxSnoozeCount: map['maxSnoozeCount'] ?? 3,
      gradient: map['gradient'],
      ringtoneName: map['ringtoneName'],
      note: map['note'],
      deleteAfterGoesOff: map['deleteAfterGoesOff'] == 1,
      showMotivationalQuote: map['showMotivationalQuote'] == 1,
      volMin: map['volMin'],
      volMax: map['volMax'],
      activityMonitor: map['activityMonitor'],
      alarmDate: map['alarmDate'],
      profile: map['profile'],
      isGuardian: map['isGuardian'] == 1,
      guardianTimer: map['guardianTimer'],
      guardian: map['guardian'],
      isCall: map['isCall'] == 1,
      ringOn: map['ringOn'] == 1,
      isSunriseEnabled: map['isSunriseEnabled'] == 1,
      sunriseDuration: map['sunriseDuration'] ?? 30,
      sunriseIntensity: map['sunriseIntensity'] ?? 1.0,
      sunriseColorScheme: map['sunriseColorScheme'] ?? 0,
      timezoneId: map['timezoneId'] ?? '',
      isTimezoneEnabled: map['isTimezoneEnabled'] == 1,
      targetTimezoneOffset: map['targetTimezoneOffset'] ?? 0,
      smartControlCombinationType: map['smartControlCombinationType'] ?? 0,
    );
  }

  Map<String, dynamic> toSQFliteMap() {
    return {
      'firestoreId': firestoreId,
      'alarmTime': alarmTime,
      'alarmID': alarmID,
      'isEnabled': isEnabled ? 1 : 0,
      'isLocationEnabled': isLocationEnabled ? 1 : 0,
      'locationConditionType': locationConditionType,
      'isSharedAlarmEnabled': isSharedAlarmEnabled ? 1 : 0,
      'isWeatherEnabled': isWeatherEnabled ? 1 : 0,
      'weatherConditionType': weatherConditionType,
      'activityConditionType': activityConditionType,
      'location': location,
      'activityInterval': activityInterval,
      'minutesSinceMidnight': minutesSinceMidnight,
      'days': boolListToString(days),
      'weatherTypes': jsonEncode(weatherTypes),
      'isMathsEnabled': isMathsEnabled ? 1 : 0,
      'mathsDifficulty': mathsDifficulty,
      'numMathsQuestions': numMathsQuestions,
      'isShakeEnabled': isShakeEnabled ? 1 : 0,
      'shakeTimes': shakeTimes,
      'isQrEnabled': isQrEnabled ? 1 : 0,
      'qrValue': qrValue,
      'isPedometerEnabled': isPedometerEnabled ? 1 : 0,
      'numberOfSteps': numberOfSteps,
      'intervalToAlarm': intervalToAlarm,
      'isActivityEnabled': isActivityEnabled ? 1 : 0,
      'sharedUserIds': sharedUserIds != null ? jsonEncode(sharedUserIds) : null,
      'ownerId': ownerId,
      'ownerName': ownerName,
      'lastEditedUserId': lastEditedUserId,
      'mutexLock': mutexLock ? 1 : 0,
      'mainAlarmTime': mainAlarmTime,
      'label': label,
      'isOneTime': isOneTime ? 1 : 0,
      'snoozeDuration': snoozeDuration,
      'maxSnoozeCount': maxSnoozeCount,
      'gradient': gradient,
      'ringtoneName': ringtoneName,
      'note': note,
      'deleteAfterGoesOff': deleteAfterGoesOff ? 1 : 0,
      'showMotivationalQuote': showMotivationalQuote ? 1 : 0,
      'volMin': volMin,
      'volMax': volMax,
      'activityMonitor': activityMonitor,
      'alarmDate': alarmDate,
      'ringOn': ringOn ? 1 : 0,
      'profile': profile,
      'isGuardian': isGuardian ? 1 : 0,
      'guardianTimer': guardianTimer,
      'guardian': guardian,
      'isCall': isCall ? 1 : 0,
      'isSunriseEnabled': isSunriseEnabled ? 1 : 0,
      'sunriseDuration': sunriseDuration,
      'sunriseIntensity': sunriseIntensity,
      'sunriseColorScheme': sunriseColorScheme,
      'timezoneId': timezoneId,
      'isTimezoneEnabled': isTimezoneEnabled ? 1 : 0,
      'targetTimezoneOffset': targetTimezoneOffset,
      'smartControlCombinationType': smartControlCombinationType,
    };
  }

  AlarmModel.fromMap(Map<String, dynamic> alarmData) {
    final data = alarmData;
    // Making sure the alarms work with the offsets
    mainAlarmTime = alarmData['alarmTime'];
    snoozeDuration = alarmData['snoozeDuration'];
    maxSnoozeCount = alarmData['maxSnoozeCount'] ?? 3;
    gradient = alarmData['gradient'];
    isSharedAlarmEnabled = alarmData['isSharedAlarmEnabled'];
    minutesSinceMidnight = alarmData['minutesSinceMidnight'];
    alarmTime = alarmData['alarmTime'];
    firestoreId = alarmData['firestoreId'];
    alarmID = _asString(data['alarmID'], '');
    sharedUserIds = _asStringList(data['sharedUserIds']);
    lastEditedUserId = _asString(data['lastEditedUserId'], '');
    mutexLock = _asBool(data['mutexLock'], false);
    ownerId = _asString(data['ownerId'], '');
    ownerName = _asString(data['ownerName'], '');
    days = _asBoolList(data['days']);
    isEnabled = _asBool(data['isEnabled'], true);
    intervalToAlarm = _asInt(data['intervalToAlarm'], 0);
    isActivityEnabled = _asBool(data['isActivityEnabled'], false);
    activityInterval = _asInt(data['activityInterval'], 0);

    isLocationEnabled = alarmData['isLocationEnabled'];
    locationConditionType = alarmData['locationConditionType'] ?? 2; 
    isWeatherEnabled = alarmData['isWeatherEnabled'];
    weatherConditionType = alarmData['weatherConditionType'] ?? 2; 
    activityConditionType = alarmData['activityConditionType'] ?? 2; 
    weatherTypes = List<int>.from(alarmData['weatherTypes']);
    location = alarmData['location'];

    isMathsEnabled = _asBool(data['isMathsEnabled'], false);
    mathsDifficulty = _asInt(data['mathsDifficulty'], 0);
    numMathsQuestions = _asInt(data['numMathsQuestions'], 0);
    isQrEnabled = _asBool(data['isQrEnabled'], false);
    qrValue = _asString(data['qrValue'], '');
    isShakeEnabled = _asBool(data['isShakeEnabled'], false);
    shakeTimes = _asInt(data['shakeTimes'], 0);
    isPedometerEnabled = _asBool(data['isPedometerEnabled'], false);
    numberOfSteps = _asInt(data['numberOfSteps'], 0);
    label = _asString(data['label'], '');
    isOneTime = _asBool(data['isOneTime'], false);
    ringtoneName = _asString(data['ringtoneName'], 'Digital Alarm 1');
    note = _asString(data['note'], '');
    deleteAfterGoesOff = _asBool(data['deleteAfterGoesOff'], false);
    showMotivationalQuote = _asBool(data['showMotivationalQuote'], false);

    volMin = _asDouble(data['volMin'], 0.0);
    volMax = _asDouble(data['volMax'], 1.0);

    activityMonitor = _asInt(data['activityMonitor'], 0);
    alarmDate = _asString(data['alarmDate'], '');
    profile = _asString(data['profile'], 'Default');

    isGuardian = alarmData['isGuardian'];
    guardianTimer = alarmData['guardianTimer'];
    guardian = alarmData['guardian'];
    isCall = alarmData['isCall'];
    ringOn = alarmData['ringOn'];
    isSunriseEnabled = alarmData['isSunriseEnabled'] ?? false;
    sunriseDuration = alarmData['sunriseDuration'] ?? 30;
    sunriseIntensity = alarmData['sunriseIntensity'] ?? 1.0;
    sunriseColorScheme = alarmData['sunriseColorScheme'] ?? 0;
    timezoneId = alarmData['timezoneId'] ?? '';
    isTimezoneEnabled = alarmData['isTimezoneEnabled'] ?? false;
    targetTimezoneOffset = alarmData['targetTimezoneOffset'] ?? 0;
    smartControlCombinationType = alarmData['smartControlCombinationType'] ?? 0;
  }

  AlarmModel.fromJson(String alarmData, UserModel? user)
      : this.fromMap(jsonDecode(alarmData) as Map<String, dynamic>);

  static String toJson(AlarmModel alarmRecord) {
    return jsonEncode(AlarmModel.toMap(alarmRecord));
  }

  static Map<String, dynamic> toMap(AlarmModel alarmRecord) {
    final restoreBaseTime = alarmRecord.isSharedAlarmEnabled &&
        alarmRecord._baseAlarmTime != null &&
        alarmRecord._baseMinutesSinceMidnight != null &&
        alarmRecord.alarmTime == alarmRecord._personalizedAlarmTime &&
        alarmRecord.minutesSinceMidnight ==
            alarmRecord._personalizedMinutesSinceMidnight;
    final alarmMap = <String, dynamic>{
      'firestoreId': alarmRecord.firestoreId,
      'alarmID': alarmRecord.alarmID,
      'ownerId': alarmRecord.ownerId,
      'lastEditedUserId': alarmRecord.lastEditedUserId,
      'mutexLock': alarmRecord.mutexLock,
      'isOneTime': alarmRecord.isOneTime,
      'label': alarmRecord.label,
      'ownerName': alarmRecord.ownerName,
      'sharedUserIds': alarmRecord.sharedUserIds,
      'days': alarmRecord.days,
      'alarmTime':
          restoreBaseTime ? alarmRecord._baseAlarmTime : alarmRecord.alarmTime,
      'intervalToAlarm': alarmRecord.intervalToAlarm,
      'isEnabled': alarmRecord.isEnabled,
      'isActivityEnabled': alarmRecord.isActivityEnabled,
      'weatherTypes': alarmRecord.weatherTypes,
      'isWeatherEnabled': alarmRecord.isWeatherEnabled,
      'weatherConditionType': alarmRecord.weatherConditionType,
      'activityConditionType': alarmRecord.activityConditionType,
      'activityInterval': alarmRecord.activityInterval,
      'minutesSinceMidnight': restoreBaseTime
          ? alarmRecord._baseMinutesSinceMidnight
          : alarmRecord.minutesSinceMidnight,
      'isLocationEnabled': alarmRecord.isLocationEnabled,
      'locationConditionType': alarmRecord.locationConditionType,
      'location': alarmRecord.location,
      'isSharedAlarmEnabled': alarmRecord.isSharedAlarmEnabled,
      'isMathsEnabled': alarmRecord.isMathsEnabled,
      'mathsDifficulty': alarmRecord.mathsDifficulty,
      'numMathsQuestions': alarmRecord.numMathsQuestions,
      'isQrEnabled': alarmRecord.isQrEnabled,
      'qrValue': alarmRecord.qrValue,
      'isShakeEnabled': alarmRecord.isShakeEnabled,
      'shakeTimes': alarmRecord.shakeTimes,
      'isPedometerEnabled': alarmRecord.isPedometerEnabled,
      'numberOfSteps': alarmRecord.numberOfSteps,
      'snoozeDuration': alarmRecord.snoozeDuration,
      'maxSnoozeCount': alarmRecord.maxSnoozeCount,
      'gradient': alarmRecord.gradient,
      'ringtoneName': alarmRecord.ringtoneName,
      'note': alarmRecord.note,
      'deleteAfterGoesOff': alarmRecord.deleteAfterGoesOff,
      'showMotivationalQuote': alarmRecord.showMotivationalQuote,
      'volMin': alarmRecord.volMin,
      'volMax': alarmRecord.volMax,
      'activityMonitor': alarmRecord.activityMonitor,
      'alarmDate': alarmRecord.alarmDate,
      'profile': alarmRecord.profile,
      'isGuardian': alarmRecord.isGuardian,
      'guardianTimer': alarmRecord.guardianTimer,
      'guardian': alarmRecord.guardian,
      'isCall': alarmRecord.isCall,
      'ringOn': alarmRecord.ringOn,
      'isSunriseEnabled': alarmRecord.isSunriseEnabled,
      'sunriseDuration': alarmRecord.sunriseDuration,
      'sunriseIntensity': alarmRecord.sunriseIntensity,
      'sunriseColorScheme': alarmRecord.sunriseColorScheme,
      'timezoneId': alarmRecord.timezoneId,
      'isTimezoneEnabled': alarmRecord.isTimezoneEnabled,
      'targetTimezoneOffset': alarmRecord.targetTimezoneOffset,
      'smartControlCombinationType': alarmRecord.smartControlCombinationType,
    };

    if (alarmRecord.isSharedAlarmEnabled) {
      alarmMap['mainAlarmTime'] = alarmRecord.mainAlarmTime;
      alarmMap['offsetDetails'] = alarmRecord.offsetDetails;
    }
    return alarmMap;
  }

  String boolListToString(List<bool> boolList) {
    // Rotate the list to start with Sunday
    var rotatedList =
        [boolList.last] + boolList.sublist(0, boolList.length - 1);
    // Convert the list of bools to a string of 1s and 0s
    return rotatedList.map((b) => b ? '1' : '0').join();
  }

  List<bool> stringToBoolList(String s) {
    // Rotate the string to start with Monday
    final rotatedString = s.substring(1) + s[0];
    // Convert the rotated string to a list of boolean values
    return rotatedString.split('').map((c) => c == '1').toList();
  }

  static bool _asBool(dynamic value, bool fallback) {
    if (value is bool) return value;
    if (value is int) return value == 1;
    return fallback;
  }

  static int _asInt(dynamic value, int fallback) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return fallback;
  }

  static double _asDouble(dynamic value, double fallback) {
    if (value is double) return value;
    if (value is num) return value.toDouble();
    return fallback;
  }

  static String _asString(dynamic value, String fallback) {
    if (value is String) return value;
    return fallback;
  }

  static List<String> _asStringList(dynamic value) {
    if (value is List) {
      return value.whereType<String>().toList();
    }
    return [];
  }

  static List<bool> _asBoolList(dynamic value) {
    if (value is List) {
      return value
          .map((item) => _asBool(item, false))
          .toList()
          .cast<bool>();
    }
    return List<bool>.filled(7, false);
  }

  static List<int> _asIntList(dynamic value) {
    if (value is List) {
      return value.map((item) => _asInt(item, 0)).toList().cast<int>();
    }
    return [];
  }

  static (int, int)? _parseHourMinute(String time) {
    final parts = time.trim().split(':');
    if (parts.length != 2 && parts.length != 3) return null;
    final hour = int.tryParse(parts[0]);
    final minute = int.tryParse(parts[1]);
    if (hour == null || minute == null) return null;
    if (hour < 0 || hour > 23 || minute < 0 || minute > 59) return null;
    if (parts.length == 3) {
      final second = int.tryParse(parts[2]);
      if (second == null || second < 0 || second > 59) return null;
    }
    return (hour, minute);
  }
}
