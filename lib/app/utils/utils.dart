import 'package:android_intent_plus/android_intent.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:latlong2/latlong.dart';
import 'dart:math';

import 'package:telephony/telephony.dart';

import 'package:ultimate_alarm_clock/app/data/models/alarm_model.dart';
import 'package:ultimate_alarm_clock/app/data/models/quote_model.dart';
import 'package:ultimate_alarm_clock/app/data/models/timer_model.dart';
import 'package:ultimate_alarm_clock/app/data/providers/secure_storage_provider.dart';
import 'package:ultimate_alarm_clock/app/utils/quote_list.dart';

import '../data/models/profile_model.dart';
import '../data/providers/get_storage_provider.dart';
import 'constants.dart';

// Cache class for time until alarm calculations
class _TimeUntilAlarmCache {
  final DateTime nextAlarmTime;
  final DateTime timestamp;

  _TimeUntilAlarmCache({
    required this.nextAlarmTime,
    required this.timestamp,
  });
}

class Utils {
  static String timeOfDayToString(TimeOfDay time) {
    final hours = time.hour.toString().padLeft(2, '0');
    final minutes = time.minute.toString().padLeft(2, '0');
    return '$hours:$minutes';
  }

  static final storage = Get.find<GetStorageProvider>();

  static AlarmModel alarmModelInit = AlarmModel(
    volMax: 1.0,
    volMin: 0.0,
    snoozeDuration: 0,
    maxSnoozeCount: 3,
    gradient: 0,
    label: '',
    isOneTime: true,
    deleteAfterGoesOff: false,
    offsetDetails: [{}],
    lastEditedUserId: '',
    mutexLock: false,
    ownerName: '',
    ownerId: '',
    activityInterval: 0,
    isMathsEnabled: false,
    numMathsQuestions: 0,
    mathsDifficulty: 0,
    qrValue: '',
    isQrEnabled: false,
    isShakeEnabled: false,
    shakeTimes: 0,
    isPedometerEnabled: false,
    numberOfSteps: 0,
    days: [false, false, false, false, false, false, false],
    weatherTypes: [],
    isWeatherEnabled: false,
    weatherConditionType: 0,
    activityConditionType: 0, 
    isEnabled: false,
    isActivityEnabled: false,
    isLocationEnabled: false,
    locationConditionType: 0, 
    isSharedAlarmEnabled: false,
    intervalToAlarm: 0,
    location: '0.0,0.0',
    minutesSinceMidnight: Utils.timeOfDayToInt(TimeOfDay.now()),
    ringtoneName: 'Digital Alarm 1',
    note: '',
    showMotivationalQuote: false,
    activityMonitor: 0,
    profile: 'Default',
    alarmDate: DateTime.now().toString().substring(0, 11),
    alarmTime: '',
    alarmID: '',
    mainAlarmTime: '',
    isGuardian: false,
    guardianTimer: 0,
    guardian: '',
    isCall: false,
    ringOn: false,
    isSunriseEnabled: false,
    sunriseDuration: 30,
    sunriseIntensity: 1.0,
    sunriseColorScheme: 0,
  );

  static String formatDateTimeToHHMMSS(DateTime dateTime) {
    // Extract hours, minutes, and seconds from the DateTime
    int hours = dateTime.hour;
    int minutes = dateTime.minute;
    int seconds = dateTime.second;

    // Format each component to have two digits
    String formattedHours = hours.toString().padLeft(2, '0');
    String formattedMinutes = minutes.toString().padLeft(2, '0');
    String formattedSeconds = seconds.toString().padLeft(2, '0');

    // Concatenate the components with ':' separator
    return '$formattedHours:$formattedMinutes:$formattedSeconds';
  }

  static TimeOfDay stringToTimeOfDay(String time) {
    final parts = time.split(':');
    final hour = int.parse(parts[0]);
    final minute = int.parse(parts[1]);
    return TimeOfDay(hour: hour, minute: minute);
  }

  static DateTime stringToDate(String date){
    final parts = date.split('-');
    final day = int.parse(parts[2]);
    final month = int.parse(parts[1]);
    final year = int.parse(parts[0]);
    return DateTime(year,month,day);
  }

  static DateTime? stringToDateTime(String timeString) {
    try {
      final parts = timeString.split(':');
      if (parts.length == 3) {
        final hours = int.parse(parts[0]);
        final minutes = int.parse(parts[1]);
        final seconds = int.parse(parts[2]);

        // Create a DateTime object with today's date and the provided time
        final now = DateTime.now();
        return DateTime(now.year, now.month, now.day, hours, minutes, seconds);
      }
    } catch (e) {
      // Handle parsing errors if any
      debugPrint(e.toString());
    }

    // Return null or some default value in case of an error
    return null;
  }

  static DateTime timeOfDayToDateTime(TimeOfDay time) {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day, time.hour, time.minute);
  }

  static int timeOfDayToInt(TimeOfDay time) {
    return time.hour * 60 + time.minute;
  }

  static DateTime calculateOffsetAlarmTime(
    DateTime eventTime,
    bool isOffsetBefore,
    int offsetDuration,
  ) {
    if (isOffsetBefore) {
      return eventTime.subtract(Duration(minutes: offsetDuration));
    } else {
      return eventTime.add(Duration(minutes: offsetDuration));
    }
  }

// Adding an extra day since this function is used for scheduling service
  static int getMillisecondsToTimer(DateTime now, DateTime timerTime) {
    int milliseconds = timerTime.difference(now).inMilliseconds;
    return milliseconds;
  }

  static int getMillisecondsToAlarm(DateTime now, DateTime alarmTime) {
    if (alarmTime.isBefore(now)) {
      alarmTime = alarmTime.add(const Duration(days: 1));
    }

    int milliseconds = alarmTime.difference(now).inMilliseconds;
    return milliseconds;
  }

  static int getMinutesToAlarm(DateTime now, DateTime alarmTime) {
    if (alarmTime.isBefore(now)) {
      alarmTime = alarmTime.add(const Duration(days: 1));
    }

    int minutes = alarmTime.difference(now).inMinutes;
    return minutes;
  }

  static String formatMilliseconds(int milliseconds) {
    final Duration duration = Duration(milliseconds: milliseconds);
    final int seconds = duration.inSeconds;
    final int minutes = duration.inMinutes;
    final int hours = duration.inHours;

    if (seconds < 10) {
      return '$seconds';
    } else if (seconds < 60) {
      return '$seconds';
    } else if (minutes < 10) {
      return "$minutes:${seconds % 60 < 10 ? '0' : ''}${seconds % 60}";
    } else if (minutes < 60) {
      return "$minutes:${seconds % 60 < 10 ? '0' : ''}${seconds % 60}";
    } else if (hours < 10) {
      return "$hours:${minutes % 60 < 10 ? '0' : ''}${minutes % 60}:${seconds % 60 < 10 ? '0' : ''}${seconds % 60}";
    } else {
      return "$hours:${minutes % 60 < 10 ? '0' : ''}${minutes % 60}:${seconds % 60 < 10 ? '0' : ''}${seconds % 60}";
    }
  }

  static List<String> convertTo12HourFormat(String time) {
    int hour = int.parse(time.substring(0, 2));
    String minute = time.substring(3);
    String period = hour >= 12 ? 'PM' : 'AM';
    hour = hour % 12;
    if (hour == 0) {
      hour = 12;
    }

    return ['$hour:$minute', period];
  }

  static List<String> split24HourFormat(String time) {
    String hour = time.substring(0, 2);
    String minute = time.substring(3);
    return ['$hour:$minute', ''];
  }

  static String getFormattedDate(DateTime now) {
    final formattedDate = DateFormat('EEE, MMMM d').format(now);
    int day = now.day;
    String daySuffix = '';
    if (day >= 11 && day <= 13) {
      daySuffix = 'th';
    }
    else{
      switch (day % 10) {
        case 1:
          daySuffix = 'st';
          break;
        case 2:
          daySuffix = 'nd';
          break;
        case 3:
          daySuffix = 'rd';
          break;
        default:
          daySuffix = 'th';
      }
    }

    return '$formattedDate$daySuffix';
  }

  static GeoPoint latLngToGeoPoint(LatLng latLng) {
    return GeoPoint(latLng.latitude, latLng.longitude);
  }

  static LatLng geoPointToLatLng(GeoPoint geoPoint) {
    return LatLng(geoPoint.latitude, geoPoint.longitude);
  }

  static String geoPointToString(GeoPoint geoPoint) {
    return '${geoPoint.latitude},${geoPoint.longitude}';
  }

  static LatLng stringToLatLng(String loc) {
    List<String> latLng = loc.split(',');
    return LatLng(double.parse(latLng[0]), double.parse(latLng[1]));
  }

  static GeoPoint stringToGeoPoint(String string) {
    List<String> latLng = string.split(',');
    return GeoPoint(double.parse(latLng[0]), double.parse(latLng[1]));
  }

  static bool isWithinRadius(LatLng source, LatLng destination, double radius) {
    var R = 6371e3;
    var dLat = deg2rad(destination.latitude - source.latitude);
    var dLon = deg2rad(destination.longitude - source.longitude);
    var lat1 = deg2rad(source.latitude);
    var lat2 = deg2rad(destination.latitude);

    var a = sin(dLat / 2) * sin(dLat / 2) +
        sin(dLon / 2) * sin(dLon / 2) * cos(lat1) * cos(lat2);
    var c = 2 * atan2(sqrt(a), sqrt(1 - a));

    var d = R * c;

    return d <= radius;
  }

  static double deg2rad(deg) {
    return deg * (pi / 180);
  }

  // Cache for timeUntilAlarm calculations
  static Map<String, _TimeUntilAlarmCache> _timeUntilAlarmCache = {};

  // Method to clear the time calculation cache
  static void clearTimeUntilAlarmCache() {
    _timeUntilAlarmCache.clear();
  }

  static DateTime? tryParseAlarmDate(String? alarmDate) {
    if (alarmDate == null) return null;
    final trimmed = alarmDate.trim();
    if (trimmed.isEmpty) return null;
    final datePart = trimmed.split(RegExp(r'\s+')).first;
    final parts = datePart.split('-');
    if (parts.length != 3) return null;
    final year = int.tryParse(parts[0]);
    final month = int.tryParse(parts[1]);
    final day = int.tryParse(parts[2]);
    if (year == null || month == null || day == null) return null;
    if (year < 1 ||
        year > 9999 ||
        month < 1 ||
        month > 12 ||
        day < 1 ||
        day > 31) {
      return null;
    }
    final candidate = DateTime(year, month, day);
    if (candidate.year != year ||
        candidate.month != month ||
        candidate.day != day) {
      return null;
    }
    return candidate;
  }

  static TimeOfDay? tryParseTimeOfDay(String? time) {
    if (time == null) return null;
    final trimmed = time.trim();
    if (trimmed.isEmpty) return null;
    final parts = trimmed.split(':');
    if (parts.length != 2 && parts.length != 3) return null;
    final hour = int.tryParse(parts[0]);
    final minute = int.tryParse(parts[1]);
    if (hour == null || minute == null) return null;
    if (hour < 0 || hour > 23 || minute < 0 || minute > 59) return null;
    if (parts.length == 3) {
      final second = int.tryParse(parts[2]);
      if (second == null || second < 0 || second > 59) return null;
    }
    return TimeOfDay(hour: hour, minute: minute);
  }

  static TimeOfDay? _tryParseAlarmTime(AlarmModel alarm) {
    if (alarm.minutesSinceMidnight < 0) return null;
    final parsed = tryParseTimeOfDay(alarm.alarmTime);
    if (parsed != null) return parsed;
    if (alarm.minutesSinceMidnight < Duration.minutesPerDay) {
      return TimeOfDay(
        hour: alarm.minutesSinceMidnight ~/ 60,
        minute: alarm.minutesSinceMidnight % 60,
      );
    }
    return null;
  }

  static bool _hasRepeatDays(List<bool> days) {
    return days.length == 7 && days.any((day) => day);
  }

  static bool _hasSameLocalMinute(DateTime a, DateTime b) {
    return a.year == b.year &&
        a.month == b.month &&
        a.day == b.day &&
        a.hour == b.hour &&
        a.minute == b.minute;
  }

  static ({int hour, int minute, int dayDelta})? _resolvePersonalWallClock(
    AlarmModel alarm,
  ) {
    if (alarm.minutesSinceMidnight < 0) return null;
    final offsetMinutes = alarm.effectiveUserOffsetMinutes;
    final parsedTime = offsetMinutes != 0
        ? (tryParseTimeOfDay(alarm.effectiveBaseAlarmTime) ??
            _tryParseAlarmTime(alarm))
        : _tryParseAlarmTime(alarm);
    if (parsedTime == null) return null;

    if (offsetMinutes == 0) {
      return (hour: parsedTime.hour, minute: parsedTime.minute, dayDelta: 0);
    }

    final totalMinutes =
        parsedTime.hour * 60 + parsedTime.minute + offsetMinutes;
    final dayDelta = (totalMinutes / Duration.minutesPerDay).floor();
    final personalMinutes = totalMinutes - dayDelta * Duration.minutesPerDay;
    return (
      hour: personalMinutes ~/ 60,
      minute: personalMinutes % 60,
      dayDelta: dayDelta,
    );
  }

  static DateTime? _resolveCandidateAtOrAfter(
    DateTime base,
    DateTime threshold,
  ) {
    if (!base.isBefore(threshold)) return base;
    final shifted = base.add(const Duration(hours: 1));
    if (_hasSameLocalMinute(shifted, base) && !shifted.isBefore(threshold)) {
      return shifted;
    }
    return null;
  }

  static DateTime? getNextOccurrenceDateTime(
    AlarmModel alarm, {
    DateTime? now,
    bool treatCurrentMinuteAsPassed = false,
  }) {
    final currentTime = now ?? DateTime.now();
    final wallClock = _resolvePersonalWallClock(alarm);
    if (wallClock == null) return null;

    final truncatedNow = currentTime.subtract(
      Duration(
        seconds: currentTime.second,
        milliseconds: currentTime.millisecond,
        microseconds: currentTime.microsecond,
      ),
    );
    final threshold = treatCurrentMinuteAsPassed
        ? truncatedNow.add(const Duration(minutes: 1))
        : truncatedNow;

    if (alarm.ringOn) {
      final targetDate = tryParseAlarmDate(alarm.alarmDate);
      if (targetDate == null) return null;
      final candidate = DateTime(
        targetDate.year,
        targetDate.month,
        targetDate.day + wallClock.dayDelta,
        wallClock.hour,
        wallClock.minute,
      );
      return _resolveCandidateAtOrAfter(candidate, threshold);
    }

    if (!_hasRepeatDays(alarm.days)) {
      final targetDate = tryParseAlarmDate(alarm.alarmDate);
      final todayOnly = DateTime(
        currentTime.year,
        currentTime.month,
        currentTime.day,
      );
      if (targetDate != null && targetDate.isAfter(todayOnly)) {
        final candidate = DateTime(
          targetDate.year,
          targetDate.month,
          targetDate.day + wallClock.dayDelta,
          wallClock.hour,
          wallClock.minute,
        );
        return _resolveCandidateAtOrAfter(candidate, threshold);
      }

      for (int personalDayOffset = 0;
          personalDayOffset <= 1;
          personalDayOffset++) {
        final candidate = DateTime(
          currentTime.year,
          currentTime.month,
          currentTime.day + personalDayOffset,
          wallClock.hour,
          wallClock.minute,
        );
        final resolved = _resolveCandidateAtOrAfter(candidate, threshold);
        if (resolved != null) return resolved;
      }
      return null;
    }

    for (int personalDayOffset = 0;
        personalDayOffset <= 7;
        personalDayOffset++) {
      final baseDate = DateTime(
        currentTime.year,
        currentTime.month,
        currentTime.day + personalDayOffset - wallClock.dayDelta,
      );
      if (!alarm.days[baseDate.weekday - 1]) continue;
      final candidate = DateTime(
        currentTime.year,
        currentTime.month,
        currentTime.day + personalDayOffset,
        wallClock.hour,
        wallClock.minute,
      );
      final resolved = _resolveCandidateAtOrAfter(candidate, threshold);
      if (resolved != null) return resolved;
    }
    return null;
  }

  static String encodeNativeRepeatDays(AlarmModel alarm) {
    if (alarm.ringOn ||
        alarm.days.length != 7 ||
        !alarm.days.any((day) => day)) {
      return '0000000';
    }
    final dayShift = _resolvePersonalWallClock(alarm)?.dayDelta ?? 0;
    final shiftedDartDays = List<bool>.filled(7, false);
    for (int i = 0; i < 7; i++) {
      if (alarm.days[i]) {
        final shiftedIndex = ((i + dayShift) % 7 + 7) % 7;
        shiftedDartDays[shiftedIndex] = true;
      }
    }
    final rotated = [shiftedDartDays[6], ...shiftedDartDays.sublist(0, 6)];
    return rotated.map((b) => b ? '1' : '0').join();
  }

  static int? getMillisecondsUntilNextOccurrence(
    AlarmModel alarm, {
    DateTime? now,
    bool treatCurrentMinuteAsPassed = true,
  }) {
    final currentTime = now ?? DateTime.now();
    final next = getNextOccurrenceDateTime(
      alarm,
      now: currentTime,
      treatCurrentMinuteAsPassed: treatCurrentMinuteAsPassed,
    );
    return next?.difference(currentTime).inMilliseconds;
  }

  static Duration? _recentTriggerElapsed(
    AlarmModel alarm,
    DateTime currentTime,
    Duration maxLookback,
  ) {
    final wallClock = _resolvePersonalWallClock(alarm);
    if (wallClock == null) return null;

    final todayOnly = DateTime(
      currentTime.year,
      currentTime.month,
      currentTime.day,
    );
    final yesterdayOnly = DateTime(
      currentTime.year,
      currentTime.month,
      currentTime.day - 1,
    );

    final List<DateTime> candidateDates;
    if (alarm.ringOn) {
      final targetDate = tryParseAlarmDate(alarm.alarmDate);
      if (targetDate == null) return null;
      candidateDates = [
        DateTime(
          targetDate.year,
          targetDate.month,
          targetDate.day + wallClock.dayDelta,
        ),
      ];
    } else if (!_hasRepeatDays(alarm.days)) {
      final targetDate = tryParseAlarmDate(alarm.alarmDate);
      if (targetDate != null && targetDate.isAfter(todayOnly)) {
        if (wallClock.dayDelta >= 0) return null;
        candidateDates = [
          DateTime(
            targetDate.year,
            targetDate.month,
            targetDate.day + wallClock.dayDelta,
          ),
        ];
      } else {
        candidateDates = [todayOnly, yesterdayOnly];
      }
    } else {
      candidateDates = [
        for (final personalDate in [todayOnly, yesterdayOnly])
          if (alarm.days[DateTime(
                personalDate.year,
                personalDate.month,
                personalDate.day - wallClock.dayDelta,
              ).weekday -
              1])
            personalDate,
      ];
    }

    Duration? bestElapsed;
    for (final date in candidateDates) {
      final base = DateTime(
        date.year,
        date.month,
        date.day,
        wallClock.hour,
        wallClock.minute,
      );
      final candidates = [
        base,
        base.subtract(const Duration(hours: 1)),
        base.add(const Duration(hours: 1)),
      ];
      for (int i = 0; i < candidates.length; i++) {
        final instant = candidates[i];
        if (i != 0 && !_hasSameLocalMinute(instant, base)) continue;
        final elapsed = currentTime.difference(instant);
        if (!elapsed.isNegative && elapsed <= maxLookback) {
          if (bestElapsed == null || elapsed < bestElapsed) {
            bestElapsed = elapsed;
          }
        }
      }
    }
    return bestElapsed;
  }

  static AlarmModel selectLatestAlarm(
    List<AlarmModel> alarms,
    AlarmModel fallbackRecord, {
    required bool wantNextAlarm,
    DateTime? now,
    Duration recentTriggerWindow = const Duration(minutes: 60),
  }) {
    final currentTime = now ?? DateTime.now();
    if (alarms.isEmpty) {
      fallbackRecord.minutesSinceMidnight = -1;
      fallbackRecord.isEnabled = false;
      return fallbackRecord;
    }

    if (!wantNextAlarm) {
      AlarmModel? mostRecentAlarm;
      Duration? smallestElapsed;
      for (final alarm in alarms) {
        final elapsed = _recentTriggerElapsed(
          alarm,
          currentTime,
          recentTriggerWindow,
        );
        if (elapsed != null &&
            (smallestElapsed == null || elapsed < smallestElapsed)) {
          mostRecentAlarm = alarm;
          smallestElapsed = elapsed;
        }
      }
      if (mostRecentAlarm != null) return mostRecentAlarm;
    }

    AlarmModel? earliestAlarm;
    DateTime? earliestOccurrence;
    for (final alarm in alarms) {
      final occurrence = getNextOccurrenceDateTime(
        alarm,
        now: currentTime,
        treatCurrentMinuteAsPassed: wantNextAlarm,
      );
      if (occurrence != null &&
          (earliestOccurrence == null ||
              occurrence.isBefore(earliestOccurrence))) {
        earliestAlarm = alarm;
        earliestOccurrence = occurrence;
      }
    }

    if (earliestAlarm != null) return earliestAlarm;
    fallbackRecord.minutesSinceMidnight = -1;
    fallbackRecord.isEnabled = false;
    return fallbackRecord;
  }

  static int compareAlarmsByNextOccurrence(
    AlarmModel a,
    AlarmModel b, {
    DateTime? now,
  }) {
    if (a.isEnabled != b.isEnabled) {
      return a.isEnabled ? -1 : 1;
    }
    final currentTime = now ?? DateTime.now();
    final aNext = getNextOccurrenceDateTime(
      a,
      now: currentTime,
      treatCurrentMinuteAsPassed: true,
    );
    final bNext = getNextOccurrenceDateTime(
      b,
      now: currentTime,
      treatCurrentMinuteAsPassed: true,
    );
    if (aNext == null && bNext == null) return 0;
    if (aNext == null) return 1;
    if (bNext == null) return -1;
    return aNext.compareTo(bNext);
  }

  static String timeUntilNextOccurrence(
    AlarmModel alarm, {
    DateTime? now,
    bool treatCurrentMinuteAsPassed = true,
  }) {
    final currentTime = now ?? DateTime.now();
    final next = getNextOccurrenceDateTime(
      alarm,
      now: currentTime,
      treatCurrentMinuteAsPassed: treatCurrentMinuteAsPassed,
    );
    if (next == null) return 'No upcoming alarms';
    return _formatDuration(next.difference(currentTime));
  }

  static String timeUntilAlarm(
    TimeOfDay alarmTime,
    List<bool> days, [
    DateTime? alarmDate,
    DateTime? now,
  ]) {
    final currentTime = now ?? DateTime.now();

    // Create cache key based on alarm parameters
    final alarmDateKey = alarmDate != null
        ? '${alarmDate.year}-${alarmDate.month}-${alarmDate.day}'
        : 'none';
    final cacheKey =
        '${alarmTime.hour}:${alarmTime.minute}_${days.join('')}_$alarmDateKey';

    // Check if we have cached data and if it's still valid
    if (_timeUntilAlarmCache.containsKey(cacheKey)) {
      final cachedData = _timeUntilAlarmCache[cacheKey]!;
      final age = currentTime.difference(cachedData.timestamp);
      if (!age.isNegative &&
          age.inSeconds < 60 &&
          cachedData.nextAlarmTime.isAfter(currentTime)) {
        // Recalculate only the duration from the cached next alarm time
        final duration = cachedData.nextAlarmTime.difference(currentTime);
        return _formatDuration(duration);
      }
    }

    final todayAlarm = DateTime(
      currentTime.year,
      currentTime.month,
      currentTime.day,
      alarmTime.hour,
      alarmTime.minute,
    );

    final hasRepeatDays = _hasRepeatDays(days);
    DateTime nextAlarmTime;

    // Date-specific alarm takes precedence only when no repeat days are set.
    if (!hasRepeatDays && alarmDate != null) {
      final dateOnly = DateTime(alarmDate.year, alarmDate.month, alarmDate.day);
      final todayOnly = DateTime(
        currentTime.year,
        currentTime.month,
        currentTime.day,
      );
      if (dateOnly.isAfter(todayOnly)) {
        nextAlarmTime = DateTime(
          alarmDate.year,
          alarmDate.month,
          alarmDate.day,
          alarmTime.hour,
          alarmTime.minute,
        );

        _timeUntilAlarmCache[cacheKey] = _TimeUntilAlarmCache(
          nextAlarmTime: nextAlarmTime,
          timestamp: currentTime,
        );

        return _formatDuration(nextAlarmTime.difference(currentTime));
      }
    }

    // Optimized alarm calculation
    if (!hasRepeatDays || days.every((day) => day)) {
      // One-time or daily alarm
      nextAlarmTime = currentTime.isBefore(todayAlarm)
          ? todayAlarm
          : DateTime(
              currentTime.year,
              currentTime.month,
              currentTime.day + 1,
              alarmTime.hour,
              alarmTime.minute,
            );
    } else {
      // Weekly alarm
      final currentDayIndex = currentTime.weekday - 1;

      if (days[currentDayIndex] && currentTime.isBefore(todayAlarm)) {
        // Today is a repeat day and alarm hasn't passed
        nextAlarmTime = todayAlarm;
      } else {
        int daysToAdd = 1;
        bool found = false;

        for (int i = 1; i <= 7; i++) {
          int nextDayIndex = (currentDayIndex + i) % 7;
          if (days[nextDayIndex]) {
            daysToAdd = i;
            found = true;
            break;
          }
        }

        if (!found) {
          return 'No upcoming alarms';
        }

        nextAlarmTime = DateTime(
          currentTime.year,
          currentTime.month,
          currentTime.day + daysToAdd,
          alarmTime.hour,
          alarmTime.minute,
        );
      }
    }

    // Cache the result
    _timeUntilAlarmCache[cacheKey] = _TimeUntilAlarmCache(
      nextAlarmTime: nextAlarmTime,
      timestamp: currentTime,
    );

    final duration = nextAlarmTime.difference(currentTime);
    return _formatDuration(duration);
  }

  // Optimized duration formatting with caching
  static String _formatDuration(Duration duration) {
    if (duration.inMinutes < 1) {
      return 'less than 1 minute';
    } else if (duration.inHours < 1) {
      final minutes = duration.inMinutes;
      return minutes == 1 ? '$minutes minute' : '$minutes minutes';
    } else if (duration.inHours < 24) {
      final hours = duration.inHours;
      final minutes = duration.inMinutes % 60;
      
      if (minutes == 0) {
        return hours == 1 ? '$hours hour' : '$hours hours';
      } else {
        if (hours == 1) {
        return minutes == 1
            ? '$hours hour $minutes minute'
            : '$hours hour $minutes minutes';
      } else {
          return minutes == 1
              ? '$hours hours $minutes minute'
              : '$hours hours $minutes minutes';
      }
      }
    } else {
      final days = duration.inDays;
      final hours = duration.inHours % 24;
      
      if (hours == 0) {
        return days == 1 ? '$days day' : '$days days';
      } else {
        if (days == 1) {
          return hours == 1
              ? '$days day $hours hour'
              : '$days day $hours hours';
        } else {
          return hours == 1
              ? '$days days $hours hour'
              : '$days days $hours hours';
        }
      }
    }
  }

  static String getRepeatDays(List<bool> days) {
    List dayAbbreviations = [
      'Mon'.tr,
      'Tue'.tr,
      'Wed'.tr,
      'Thur'.tr,
      'Fri'.tr,
      'Sat'.tr,
      'Sun'.tr,
    ];
    int weekdayCount = 0;
    int weekendCount = 0;
    List<String> selectedDays = [];

    for (int i = 0; i < days.length; i++) {
      if (days[i]) {
        if (i < 5) {
          weekdayCount++;
        } else {
          weekendCount++;
        }
        selectedDays.add(dayAbbreviations[i]);
      }
    }

    if (weekdayCount + weekendCount == 7) {
      return 'Everyday'.tr;
    } else if (weekdayCount == 5 && weekendCount == 0) {
      return 'Weekdays'.tr;
    } else if (weekendCount == 2 && weekdayCount == 0) {
      return 'Weekends'.tr;
    } else if (selectedDays.isEmpty) {
      return 'Never'.tr;
    } else {
      return selectedDays.join(', ');
    }
  }

  static AlarmModel getFirstScheduledAlarm(
    AlarmModel alarm1,
    AlarmModel alarm2, {
    DateTime? now,
    bool treatCurrentMinuteAsPassed = false,
  }) {
    final alarm1Valid = alarm1.isEnabled && alarm1.minutesSinceMidnight >= 0;
    final alarm2Valid = alarm2.isEnabled && alarm2.minutesSinceMidnight >= 0;
    if (alarm1Valid != alarm2Valid) {
      return alarm1Valid ? alarm1 : alarm2;
    }
    if (!alarm1Valid && !alarm2Valid) {
      return alarm1;
    }

    final currentTime = now ?? DateTime.now();
    final alarm1Next = getNextOccurrenceDateTime(
      alarm1,
      now: currentTime,
      treatCurrentMinuteAsPassed: treatCurrentMinuteAsPassed,
    );
    final alarm2Next = getNextOccurrenceDateTime(
      alarm2,
      now: currentTime,
      treatCurrentMinuteAsPassed: treatCurrentMinuteAsPassed,
    );
    if (alarm1Next == null) return alarm2;
    if (alarm2Next == null) return alarm1;
    return alarm1Next.isBefore(alarm2Next) ? alarm1 : alarm2;
  }

  // Utility function to create a dummy model to pass to functions
  static Future<TimerModel> genFakeTimerModel() async {
    return TimerModel(
      timerValue: 0,
      timeElapsed: 0,
      startedOn: '',
      ringtoneName: '',
      timerName: '',
    );
  }

  static ProfileModel genDefaultProfileModel() {
    return ProfileModel(
      volMax: 1.0,
      volMin: 0.0,
      snoozeDuration: 0,
      gradient: 0,
      label: '',
      isOneTime: true,
      deleteAfterGoesOff: false,
      offsetDetails: [{}],
      lastEditedUserId: '',
      mutexLock: false,
      ownerName: '',
      ownerId: '',
      activityInterval: 0,
      isMathsEnabled: false,
      numMathsQuestions: 0,
      mathsDifficulty: 0,
      qrValue: '',
      isQrEnabled: false,
      isShakeEnabled: false,
      shakeTimes: 0,
      isPedometerEnabled: false,
      numberOfSteps: 0,
      days: [false, false, false, false, false, false, false],
      weatherTypes: [],
      isWeatherEnabled: false,
      isEnabled: false,
      isActivityEnabled: false,
      isLocationEnabled: false,
      isSharedAlarmEnabled: false,
      intervalToAlarm: 0,
      location: '0.0,0.0',
      minutesSinceMidnight: Utils.timeOfDayToInt(TimeOfDay.now()),
      ringtoneName: 'Digital Alarm 1',
      note: '',
      showMotivationalQuote: false,
      activityMonitor: 0,
      profileName: 'Default',
      alarmDate: DateTime.now().toString().substring(0, 11),
      isGuardian: false,
      guardianTimer: 0,
      guardian: '',
      isCall: false,
      ringOn: false,
      isSunriseEnabled: false,
      sunriseDuration: 30,
      sunriseIntensity: 1.0,
      sunriseColorScheme: 0,
    );
  }

  static String getFormattedWeatherTypes(List weatherTypes) {
    if (weatherTypes.isEmpty) {
      return 'Off';
    }

    const allWeatherTypes = WeatherTypes.values;
    final hasAllTypes =
        allWeatherTypes.every((type) => weatherTypes.contains(type));

    if (hasAllTypes) {
      return 'All';
    }

    final formattedTypes = weatherTypes
        .map((type) => type.toString().split('.').last)
        .map((type) => type[0].toUpperCase() + type.substring(1))
        .toList();

    return formattedTypes.join(', ');
  }

  static List<int> getIntFromWeatherTypes(List<WeatherTypes> weatherTypes) {
    return weatherTypes.map((type) => type.index).toList();
  }

  static List<WeatherTypes> getWeatherTypesFromInt(List<int> positions) {
    return positions.map((position) => WeatherTypes.values[position]).toList();
  }

  static Difficulty getDifficulty(double value) {
    if (value <= 0.33) {
      return Difficulty.Easy;
    } else if (value <= 1.33) {
      return Difficulty.Medium;
    } else {
      return Difficulty.Hard;
    }
  }

  static String getDifficultyLabel(Difficulty difficulty) {
    switch (difficulty) {
      case Difficulty.Easy:
        return 'Easy';
      case Difficulty.Medium:
        return 'Medium';
      case Difficulty.Hard:
        return 'Hard';
      default:
        return '';
    }
  }

  static List generateMathProblem(Difficulty difficulty) {
    Random random = Random();
    int operand1, operand2, operand3 = 0;
    String operator;

    switch (difficulty) {
      case Difficulty.Easy:
        operand1 = random.nextInt(90) + 10;
        operand2 = random.nextInt(90) + 10;
        operator = '+';
        break;

      case Difficulty.Medium:
        operand1 = random.nextInt(90) + 10;
        operand2 = random.nextInt(90) + 10;
        operand3 = random.nextInt(90) + 10;
        operator = '+';
        break;

      case Difficulty.Hard:
        operand1 = random.nextInt(90) + 10;
        operand2 = random.nextInt(9) + 1;
        operand3 = random.nextInt(90) + 10;
        operator = '*';
        break;
    }

    String expression;
    int result;

    if (difficulty == Difficulty.Hard) {
      expression = '($operand1$operator$operand2)+$operand3 = ?';
      result = (operand1 * operand2) + operand3;
    } else if (difficulty == Difficulty.Easy) {
      expression = '$operand1 $operator $operand2 = ?';
      result = (operator == '+') ? operand1 + operand2 : operand1 * operand2;
    } else {
      expression = '$operand1 $operator $operand2 $operator $operand3 = ?';
      result = (operator == '+')
          ? operand1 + operand2 + operand3
          : operand1 * operand2 * operand3;
    }

    return [expression, result];
  }

  static bool isCurrentDayinList(List<bool> daysOfWeek) {
    // Get the current day of the week (0 for Monday, 1 for Tuesday, etc.)
    int currentDay = DateTime.now().weekday - 1;
    if (daysOfWeek[currentDay]) {
      return true;
    }
    // Check if all values in the list are false (one time alarm)
    bool allFalse = daysOfWeek.every((day) => day == false);
    if (allFalse) {
      return true;
    }
    return false;
  }

  static bool isChallengeEnabled(AlarmModel alarmRecord) {
    if (alarmRecord.isMathsEnabled ||
        alarmRecord.isQrEnabled ||
        alarmRecord.isShakeEnabled ||
        alarmRecord.isPedometerEnabled) {
      return true;
    }
    return false;
  }

  static bool isAutoDismissalEnabled(AlarmModel alarmRecord) {
    if (alarmRecord.isWeatherEnabled ||
        alarmRecord.isActivityEnabled ||
        alarmRecord.isLocationEnabled) {
      return true;
    }
    return false;
  }

  static void hapticFeedback() async {
    bool hapticFeedbackValue = await SecureStorageProvider()
        .readHapticFeedbackValue(key: 'haptic_feedback');

    if (hapticFeedbackValue) {
      // Trigger haptic feedback if it's enabled in settings
      SystemChannels.platform.invokeMethod<void>(
        'HapticFeedback.vibrate',
        'HapticFeedbackType.selectionClick',
      );
    }
  }

  static BoxDecoration getCustomTileBoxDecoration({required bool isLightMode}) {
    return BoxDecoration(
      borderRadius: const BorderRadius.all(
        Radius.circular(18),
      ),
      color: isLightMode
          ? kLightSecondaryBackgroundColor
          : ksecondaryBackgroundColor,
    );
  }

  static void showModal({
    required BuildContext context,
    required String title,
    required String description,
    required IconData iconData,
    required bool isLightMode,
  }) {
    Utils.hapticFeedback();
    showModalBottomSheet(
      context: context,
      backgroundColor: isLightMode
          ? kLightSecondaryBackgroundColor
          : ksecondaryBackgroundColor,
      isScrollControlled: true,
      builder: (context) {
        return Container(
          padding: const EdgeInsets.all(25.0),
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.8,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  iconData,
                  color:
                      isLightMode ? kLightPrimaryTextColor : kprimaryTextColor,
                  size: MediaQuery.of(context).size.height * 0.08,
                ),
                const SizedBox(height: 20),
                Text(
                  title.tr,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.displayMedium,
                ),
                const SizedBox(height: 20),
                Text(
                  description.tr,
                  style: Theme.of(context).textTheme.bodyMedium,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 30),
                SizedBox(
                  width: MediaQuery.of(context).size.width,
                  child: TextButton(
                    style: ButtonStyle(
                      backgroundColor: MaterialStateProperty.all(
                        kprimaryColor,
                      ),
                    ),
                    onPressed: () {
                      Utils.hapticFeedback();
                      Get.back();
                    },
                    child: Text(
                      'Understood'.tr,
                      style: Theme.of(context).textTheme.displaySmall!.copyWith(
                            color: isLightMode
                                ? kLightPrimaryTextColor
                                : ksecondaryTextColor,
                          ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  static Quote getRandomQuote() {
    try {
      int randomIndex = Random.secure().nextInt(quoteList.length);
      return Quote.fromMap(quoteList[randomIndex]);
    } catch (e) {
      debugPrint(e.toString());
      return Quote(
        quote: 'The only way to do great work is to love what you do.',
        author: 'Steve Jobs',
      );
    }
  }

  static int calculateTimeDifference(DateTime targetDateTime) {
    targetDateTime = targetDateTime.toLocal();
    var currentTime = DateTime.now();
    currentTime = currentTime.subtract(
      Duration(
        milliseconds: currentTime.millisecond,
        microseconds: currentTime.microsecond,
      ),
    );
    final difference = targetDateTime.difference(currentTime);
    final milliseconds = difference.inHours * 60 * 60 * 1000 +
        difference.inMinutes * 60 * 1000 +
        difference.inSeconds * 1000;
    return milliseconds;
  }

  static int getDifferenceMillisFromNow(
    String datetimeString,
    int milliseconds,
  ) {
    try {
      final providedDatetime = DateTime.parse(datetimeString);
      final updatedDatetime =
          providedDatetime.add(Duration(milliseconds: milliseconds));
      final currentDatetime = DateTime.now();
      final difference = updatedDatetime.difference(currentDatetime);
      return difference.inMilliseconds;
    } catch (e) {
      return 0;
    }
  }

  static String formatDateTimeToStandard(DateTime dateTime) {
    dateTime = dateTime.toLocal();
    final formattedDate =
        '${dateTime.year}-${_twoDigits(dateTime.month)}-${_twoDigits(dateTime.day)}';
    final formattedTime =
        '${_twoDigits(dateTime.hour)}:${_twoDigits(dateTime.minute)}';
    return '$formattedDate ($formattedTime)';
  }

  static dialNumber(String phoneNo) async {
    await Permission.phone.isDenied.then((value) async {
      if (value) {
        Permission.phone.request();
      } else {
        AndroidIntent intent = AndroidIntent(
          action: 'android.intent.action.CALL',
          data: 'tel:$phoneNo',
        );
        await intent.launch();
      }
    });
  }

  static spotifyPlay(String url) async {
    AndroidIntent intent = const AndroidIntent(
      action: 'android.intent.action.VIEW',
      data: 'spotify:track:3Pzh926pXggbMe2ZpXyMV7',
    );
    await intent.launch();
  }

  static sendSMS(String phoneNo, String text) async {
    final Telephony telephony = Telephony.instance;
    await telephony.requestPhoneAndSmsPermissions.then((value) {
      if (value == true) {
        telephony.sendSms(to: phoneNo, message: text);
      }
    });
  }

  static String _twoDigits(int n) => n.toString().padLeft(2, '0');

  static String getInitials(String username) {
    // Split the username into parts
    List<String> parts = username.split(' ');

    // Get the first two letters of the first name
    String firstNameInitials = parts[0].substring(0, 1);

    // Check if there is a last name
    if (parts.length > 1) {
      // Get the first two letters of the last name
      String lastNameInitials = parts[1].substring(0, 1);
      return firstNameInitials + lastNameInitials;
    } else {
      // Return only the first two letters of the first name
      return parts[0].substring(0, 2);
    }
  }
  static double getFontSize(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    return width < 360 ? 14 : 30;
  }

  /// Get responsive font size for NumberPicker text styles
  /// Considers both app scaling factor and system text scale factor
  static double getResponsiveNumberPickerFontSize(
    BuildContext context, {
    required double baseSize,
    double? appScalingFactor,
  }) {
    final systemScaleFactor = MediaQuery.textScaleFactorOf(context);
    final effectiveAppScalingFactor = appScalingFactor ?? 1.0;
    
    // Combine app scaling with system accessibility scaling
    // Apply a reasonable limit to prevent excessive scaling
    final combinedScaleFactor = (effectiveAppScalingFactor * systemScaleFactor)
        .clamp(0.5, 2.5);
    
    return baseSize * combinedScaleFactor;
  }

  /// Get responsive TextStyle for NumberPicker selected text
  static TextStyle getResponsiveNumberPickerSelectedTextStyle(
    BuildContext context, {
    required double baseFontSize,
    required Color color,
    double? appScalingFactor,
    FontWeight fontWeight = FontWeight.bold,
  }) {
    return TextStyle(
      fontSize: getResponsiveNumberPickerFontSize(
        context,
        baseSize: baseFontSize,
        appScalingFactor: appScalingFactor,
      ),
      fontWeight: fontWeight,
      color: color,
    );
  }

  /// Get responsive TextStyle for NumberPicker unselected text
  static TextStyle getResponsiveNumberPickerTextStyle(
    BuildContext context, {
    required double baseFontSize,
    required Color color,
    double? appScalingFactor,
    FontWeight fontWeight = FontWeight.normal,
  }) {
    return TextStyle(
      fontSize: getResponsiveNumberPickerFontSize(
        context,
        baseSize: baseFontSize,
        appScalingFactor: appScalingFactor,
      ),
      fontWeight: fontWeight,
      color: color,
    );
  }

  /// Get responsive item width for NumberPicker
  /// Scales with both screen width and font scaling
  static double getResponsiveNumberPickerItemWidth(
    BuildContext context, {
    required double screenWidth,
    required double baseWidthFactor,
    double? appScalingFactor,
  }) {
    final systemScaleFactor = MediaQuery.textScaleFactorOf(context);
    final effectiveAppScalingFactor = appScalingFactor ?? 1.0;
    
    // Scale item width proportionally with font scaling
    final combinedScaleFactor = (effectiveAppScalingFactor * systemScaleFactor)
        .clamp(0.8, 2.0);
    
    return screenWidth * baseWidthFactor * combinedScaleFactor;
  }

  /// Get responsive item height for NumberPicker
  /// Scales with font scaling to prevent text cutoff
  static double getResponsiveNumberPickerItemHeight(
    BuildContext context, {
    required double baseFontSize,
    double? appScalingFactor,
  }) {
    final systemScaleFactor = MediaQuery.textScaleFactorOf(context);
    final effectiveAppScalingFactor = appScalingFactor ?? 1.0;
    
    // Scale item height proportionally with font scaling
    final combinedScaleFactor = (effectiveAppScalingFactor * systemScaleFactor)
        .clamp(0.5, 2.5);
    
    // Calculate height based on font size with padding
    final scaledFontSize = baseFontSize * combinedScaleFactor;
    
    // Add padding around the text (1.8x font size gives good spacing)
    return scaledFontSize * 1.8;
  }
}
