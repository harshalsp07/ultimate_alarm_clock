import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:ultimate_alarm_clock/app/data/models/alarm_model.dart';
import 'package:ultimate_alarm_clock/app/data/models/user_model.dart';
import 'package:ultimate_alarm_clock/app/data/providers/firestore_provider.dart';
import 'package:ultimate_alarm_clock/app/data/providers/isar_provider.dart';
import 'package:ultimate_alarm_clock/app/data/providers/secure_storage_provider.dart';
import 'package:ultimate_alarm_clock/app/utils/utils.dart';

import '../../home/controllers/home_controller.dart';

class SplashScreenController extends GetxController {
  MethodChannel alarmChannel = const MethodChannel('ulticlock');
  MethodChannel timerChannel = const MethodChannel('timer');

  bool shouldAlarmRing = true;
  bool shouldNavigate = true;
  HomeController homeController = Get.find<HomeController>();
  late Rx<AlarmModel> currentlyRingingAlarm =
      homeController.genFakeAlarmModel().obs;

  getCurrentlyRingingAlarm() async {
    AlarmModel _alarmRecord = homeController.genFakeAlarmModel();
    AlarmModel latestAlarm =
        await IsarDb.getLatestAlarm(_alarmRecord, false);
    debugPrint('CURRENT RINGING : ${latestAlarm.alarmTime}');
    return latestAlarm;
  }

  Future<(AlarmModel, DateTime?)> _selectNextAlarmWithOccurrence() async {
    final userModel = await SecureStorageProvider().retrieveUserModel();
    final sharedNow = DateTime.now();
    final firestoreLatestAlarm = await FirestoreDb.getLatestAlarm(
      userModel,
      homeController.genFakeAlarmModel(),
      true,
      now: sharedNow,
    );
    final localNow = DateTime.now();
    final isarLatestAlarm = await IsarDb.getLatestAlarm(
      homeController.genFakeAlarmModel(),
      true,
      now: localNow,
    );

    final sharedValid = firestoreLatestAlarm.isEnabled &&
        firestoreLatestAlarm.minutesSinceMidnight >= 0 &&
        firestoreLatestAlarm.isSharedAlarmEnabled;
    final localValid = isarLatestAlarm.isEnabled &&
        isarLatestAlarm.minutesSinceMidnight >= 0;

    final sharedOccurrence = sharedValid
        ? Utils.getNextOccurrenceDateTime(
            firestoreLatestAlarm,
            now: sharedNow,
            treatCurrentMinuteAsPassed: true,
          )
        : null;
    final localOccurrence = localValid
        ? Utils.getNextOccurrenceDateTime(
            isarLatestAlarm,
            now: localNow,
            treatCurrentMinuteAsPassed: true,
          )
        : null;

    if (localOccurrence != null && sharedOccurrence != null) {
      return !sharedOccurrence.isBefore(localOccurrence)
          ? (isarLatestAlarm, localOccurrence)
          : (firestoreLatestAlarm, sharedOccurrence);
    }
    if (localOccurrence != null) {
      return (isarLatestAlarm, localOccurrence);
    }
    if (sharedOccurrence != null) {
      return (firestoreLatestAlarm, sharedOccurrence);
    }

    final fallback = homeController.genFakeAlarmModel()
      ..minutesSinceMidnight = -1
      ..isEnabled = false;
    return (fallback, null);
  }

  getNextAlarm() async {
    final (latestAlarm, _) = await _selectNextAlarmWithOccurrence();
    debugPrint('LATEST : ${latestAlarm.alarmTime}');
    return latestAlarm;
  }

  // Future<bool> checkWeatherCondition(
  //   LatLng location,
  //   List<int> weatherTypeInt,
  // ) async {
  //   List<WeatherTypes> weatherTypes =
  //       Utils.getWeatherTypesFromInt(weatherTypeInt);
  //   String? apiKey =
  //       await SecureStorageProvider().retrieveApiKey(ApiKeys.openWeatherMap);
  //   WeatherFactory weatherFactory = WeatherFactory(apiKey!);
  //   try {
  //     Weather weatherData = await weatherFactory.currentWeatherByLocation(
  //       location.latitude,
  //       location.longitude,
  //     );
  //     for (var weatherType in weatherTypes) {
  //       bool isConditionMet = false;
  //       switch (weatherType) {
  //         case WeatherTypes.sunny:
  //           isConditionMet =
  //               weatherData.weatherMain?.toLowerCase().contains('clear') ??
  //                   false;
  //           break;
  //         case WeatherTypes.cloudy:
  //           isConditionMet =
  //               weatherData.weatherMain?.toLowerCase().contains('cloud') ??
  //                   false;
  //           break;
  //         case WeatherTypes.rainy:
  //           isConditionMet =
  //               weatherData.weatherMain?.toLowerCase().contains('rain') ??
  //                   false;
  //           break;
  //         case WeatherTypes.windy:
  //           isConditionMet =
  //               weatherData.windSpeed != null && weatherData.windSpeed! >= 15;
  //           break;
  //         case WeatherTypes.stormy:
  //           isConditionMet =
  //               weatherData.weatherMain?.toLowerCase().contains('storm') ??
  //                   false;
  //           break;
  //       }
  //
  //       if (isConditionMet) {
  //         return true;
  //       }
  //     }
  //   } catch (e) {
  //     debugPrint('An error occurred while fetching the weather: $e');
  //   }
  //
  //   return false;
  // }

  @override
  void onInit() async {
    super.onInit();
    
    await IsarDb.fixMaxSnoozeCountInAlarms();
    
    currentlyRingingAlarm.value = homeController.genFakeAlarmModel();
    alarmChannel.setMethodCallHandler((call) async {
      if (call.method == 'appStartup') {
        bool shouldAlarmRing = call.arguments['shouldAlarmRing'];
        bool isSharedAlarm = call.arguments['isSharedAlarm'] ?? false;
        print("shouldring: $shouldAlarmRing, isSharedAlarm: $isSharedAlarm");
        
        // This indicates the app was started through native code
        if (shouldAlarmRing == true) {
          shouldNavigate = false;
          bool isAlarmIgnored = call.arguments['alarmIgnore'];

          // This exists to implement auto-cancellation using screen for the alarm
          if (isAlarmIgnored == true) {
            shouldAlarmRing = false;
          }
          
            if (shouldAlarmRing) {
            // IMPORTANT: For shared alarms, don't refresh Firestore immediately
            // This prevents the "gone off" issue when the owner dismisses the alarm
            if (isSharedAlarm) {
              debugPrint('🔔 Shared alarm is firing - preventing immediate Firestore refresh');
              // Delay the Firestore refresh to allow alarm to ring properly
              homeController.handleSharedAlarmFiring();
            }
            
              // Get the currently ringing alarm based on its type
              if (isSharedAlarm) {
                // Get shared alarm from Firestore
                UserModel? userModel = await SecureStorageProvider().retrieveUserModel();
                AlarmModel sharedAlarmModel = homeController.genFakeAlarmModel();
                currentlyRingingAlarm.value = await FirestoreDb.getLatestAlarm(
                  userModel, 
                  sharedAlarmModel, 
                  false
                );
                debugPrint('Using SHARED alarm for ring screen: ${currentlyRingingAlarm.value.alarmTime}');
              } else {
                // Get local alarm from Isar
              currentlyRingingAlarm.value = await getCurrentlyRingingAlarm();
                debugPrint('Using LOCAL alarm for ring screen: ${currentlyRingingAlarm.value.alarmTime}');
              }
              
              // Set the flag in the alarm model to ensure correct handling downstream
              currentlyRingingAlarm.value.isSharedAlarmEnabled = isSharedAlarm;
              
              // Store the alarm type in HomeController for proper cleanup later
              homeController.lastScheduledAlarmIsShared = isSharedAlarm;
              
              // Update max snooze count from database if needed
              if (currentlyRingingAlarm.value.alarmID != null) {
                final dbAlarm = await IsarDb.getAlarm(currentlyRingingAlarm.value.isarId);
                if (dbAlarm != null && dbAlarm.maxSnoozeCount != currentlyRingingAlarm.value.maxSnoozeCount) {
                  currentlyRingingAlarm.value.maxSnoozeCount = dbAlarm.maxSnoozeCount;
                }
              }
              
              // Navigate to the alarm ring screen
              Get.offNamed('/alarm-ring', arguments: currentlyRingingAlarm.value);
            } else {
              currentlyRingingAlarm.value = await getCurrentlyRingingAlarm();
              // If the alarm is set to NEVER repeat, then it will be chosen as
              // the next alarm to ring by default as it would ring the next day
              if (currentlyRingingAlarm.value.days
                  .every((element) => element == false)) {
                currentlyRingingAlarm.value.isEnabled = false;

                if (currentlyRingingAlarm.value.isSharedAlarmEnabled == false) {
                  IsarDb.updateAlarm(currentlyRingingAlarm.value);
                } else {
                  FirestoreDb.updateAlarm(
                    currentlyRingingAlarm.value.ownerId,
                    currentlyRingingAlarm.value,
                  );
                }
              }

              var (latestAlarm, nextOccurrence) =
                  await _selectNextAlarmWithOccurrence();
              if (nextOccurrence != null &&
                  !nextOccurrence.isAfter(DateTime.now())) {
                (latestAlarm, nextOccurrence) =
                    await _selectNextAlarmWithOccurrence();
              }

              final intervaltoAlarm = nextOccurrence
                  ?.difference(DateTime.now())
                  .inMilliseconds;

              if (!latestAlarm.isEnabled ||
                  latestAlarm.minutesSinceMidnight < 0 ||
                  nextOccurrence == null ||
                  intervaltoAlarm == null ||
                  intervaltoAlarm <= 0) {
                debugPrint('No valid upcoming alarm to schedule');
                try {
                  await alarmChannel.invokeMethod('cancelAllAlarms');
                } on PlatformException catch (e) {
                  debugPrint('Failed to cancel alarms: ${e.message}');
                }
              } else {
                try {
                  await alarmChannel.invokeMethod('scheduleAlarm', {
                    'isSharedAlarm': latestAlarm.isSharedAlarmEnabled,
                    'isActivityEnabled': latestAlarm.isActivityEnabled,
                    'isLocationEnabled': latestAlarm.isLocationEnabled,
                    'locationConditionType':
                        latestAlarm.locationConditionType,
                    'isWeatherEnabled': latestAlarm.isWeatherEnabled,
                    'weatherConditionType': latestAlarm.weatherConditionType,
                    'intervalToAlarm': intervaltoAlarm,
                    'triggerAtMillis': nextOccurrence.millisecondsSinceEpoch,
                    'alarmTime': latestAlarm.alarmTime,
                    if (latestAlarm.isSharedAlarmEnabled)
                      'days': Utils.encodeNativeRepeatDays(latestAlarm),
                    'location': latestAlarm.location,
                    'weatherTypes': jsonEncode(latestAlarm.weatherTypes),
                    'alarmID': latestAlarm.isSharedAlarmEnabled
                        ? (latestAlarm.firestoreId ?? '')
                        : latestAlarm.alarmID,
                    'smartControlCombinationType':
                        latestAlarm.smartControlCombinationType,
                  });

                  print("Scheduled...");
                } on PlatformException catch (e) {
                  print("Failed to schedule alarm: ${e.message}");
                }
              }
              SystemNavigator.pop();
              Get.offNamed('/bottom-navigation-bar');

              alarmChannel.invokeMethod('minimizeApp');
          }
        }
      }
    });
    // Necessary when hot restarting
    Future.delayed(const Duration(seconds: 0), () {
      if (shouldNavigate == true) {
        Get.offNamed('/bottom-navigation-bar');
      }
    });
  }
}