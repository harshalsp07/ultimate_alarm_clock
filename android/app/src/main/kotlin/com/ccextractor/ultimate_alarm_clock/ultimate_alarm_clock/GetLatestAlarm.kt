package com.ccextractor.ultimate_alarm_clock

import android.annotation.SuppressLint
import android.content.Context
import android.database.Cursor
import android.database.sqlite.SQLiteDatabase
import android.util.Log
import java.util.*

internal fun parseAlarmTimeParts(timeString: String?): Pair<Int, Int>? {
    if (timeString.isNullOrBlank()) return null
    val parts = timeString.trim().split(":")
    if (parts.size != 2 && parts.size != 3) return null
    val hour = parts[0].toIntOrNull() ?: return null
    val minute = parts[1].toIntOrNull() ?: return null
    if (hour !in 0..23 || minute !in 0..59) return null
    if (parts.size == 3) {
        val second = parts[2].toIntOrNull() ?: return null
        if (second !in 0..59) return null
    }
    return Pair(hour, minute)
}

internal fun parseAlarmDateParts(dateString: String?): Triple<Int, Int, Int>? {
    if (dateString.isNullOrBlank()) return null
    val dateToken = dateString.trim().split(Regex("\\s+")).firstOrNull() ?: return null
    val parts = dateToken.split("-")
    if (parts.size != 3) return null
    val year = parts[0].toIntOrNull() ?: return null
    val month = parts[1].toIntOrNull() ?: return null
    val day = parts[2].toIntOrNull() ?: return null
    if (year !in 1..9999 || month !in 1..12 || day !in 1..31) return null
    return try {
        val check = Calendar.getInstance().apply {
            clear()
            isLenient = false
            set(year, month - 1, day)
        }
        if (check.get(Calendar.YEAR) == year &&
            check.get(Calendar.MONTH) == month - 1 &&
            check.get(Calendar.DAY_OF_MONTH) == day
        ) {
            Triple(year, month, day)
        } else {
            null
        }
    } catch (_: IllegalArgumentException) {
        null
    }
}

fun computeLocalAlarmIntervalMillis(
    alarmTime: String,
    days: String,
    alarmDate: String,
    ringOn: Int,
    now: Calendar = Calendar.getInstance()
): Long? {
    val (hour, minute) = parseAlarmTimeParts(alarmTime) ?: return null
    val hasRepeatDays = days.length == 7 && days.all { it == '0' || it == '1' } && days.contains('1')

    fun intervalForDate(year: Int, month: Int, day: Int): Long? {
        val candidate = (now.clone() as Calendar).apply {
            set(year, month - 1, day, hour, minute, 0)
            set(Calendar.MILLISECOND, 0)
        }
        val diff = candidate.timeInMillis - now.timeInMillis
        return if (diff > 0L) diff else null
    }

    if (ringOn == 1) {
        val (year, month, day) = parseAlarmDateParts(alarmDate) ?: return null
        return intervalForDate(year, month, day)
    }

    if (!hasRepeatDays) {
        val dateParts = parseAlarmDateParts(alarmDate)
        if (dateParts != null) {
            val (year, month, day) = dateParts
            val nowYear = now.get(Calendar.YEAR)
            val nowMonth = now.get(Calendar.MONTH) + 1
            val nowDay = now.get(Calendar.DAY_OF_MONTH)
            val isFutureDate = year > nowYear ||
                (year == nowYear && month > nowMonth) ||
                (year == nowYear && month == nowMonth && day > nowDay)
            if (isFutureDate) {
                return intervalForDate(year, month, day)
            }
        }

        for (dayOffset in 0..1) {
            val candidate = (now.clone() as Calendar).apply {
                add(Calendar.DAY_OF_MONTH, dayOffset)
                set(Calendar.HOUR_OF_DAY, hour)
                set(Calendar.MINUTE, minute)
                set(Calendar.SECOND, 0)
                set(Calendar.MILLISECOND, 0)
            }
            val diff = candidate.timeInMillis - now.timeInMillis
            if (diff > 0L) return diff
        }
        return null
    }

    for (dayOffset in 0..7) {
        val candidate = (now.clone() as Calendar).apply {
            add(Calendar.DAY_OF_MONTH, dayOffset)
            set(Calendar.HOUR_OF_DAY, hour)
            set(Calendar.MINUTE, minute)
            set(Calendar.SECOND, 0)
            set(Calendar.MILLISECOND, 0)
        }
        val dayIndex = candidate.get(Calendar.DAY_OF_WEEK) - 1
        val diff = candidate.timeInMillis - now.timeInMillis
        if (days[dayIndex] == '1' && diff > 0L) {
            return diff
        }
    }
    return null
}

fun computeSharedAlarmIntervalMillis(
    sharedAlarmTime: String?,
    triggerAtMillis: Long,
    nowMillis: Long = System.currentTimeMillis(),
    allowTomorrowFallback: Boolean = true,
    sharedAlarmDays: String? = null,
    timeZone: TimeZone = TimeZone.getDefault()
): Long? {
    val isValidDaysMask = sharedAlarmDays != null &&
        sharedAlarmDays.length == 7 &&
        sharedAlarmDays.all { it == '0' || it == '1' }
    val hasRepeatDays = isValidDaysMask && sharedAlarmDays!!.contains('1')
    val isKnownNonRepeating = isValidDaysMask && !hasRepeatDays

    if (triggerAtMillis > 0L) {
        val diff = triggerAtMillis - nowMillis
        if (diff > 0L) return diff
        if (isKnownNonRepeating) return null
        if (hasRepeatDays) {
            val now = Calendar.getInstance(timeZone).apply {
                timeInMillis = nowMillis
            }
            return computeLocalAlarmIntervalMillis(
                sharedAlarmTime ?: return null,
                sharedAlarmDays!!,
                "",
                0,
                now
            )
        }
        // Unknown/legacy recurrence (no shared_alarm_days persisted yet): preserve
        // daily clock fallback when requested, otherwise reject elapsed trigger.
        if (!allowTomorrowFallback) return null
    }
    val now = Calendar.getInstance(timeZone).apply {
        timeInMillis = nowMillis
    }
    if (hasRepeatDays) {
        return computeLocalAlarmIntervalMillis(
            sharedAlarmTime ?: return null,
            sharedAlarmDays!!,
            "",
            0,
            now
        )
    }
    val (hour, minute) = parseAlarmTimeParts(sharedAlarmTime) ?: return null
    val candidate = (now.clone() as Calendar).apply {
        set(Calendar.HOUR_OF_DAY, hour)
        set(Calendar.MINUTE, minute)
        set(Calendar.SECOND, 0)
        set(Calendar.MILLISECOND, 0)
    }
    var diff = candidate.timeInMillis - nowMillis
    if (diff <= 0L) {
        if (!allowTomorrowFallback) return null
        candidate.add(Calendar.DAY_OF_MONTH, 1)
        diff = candidate.timeInMillis - nowMillis
    }
    return if (diff > 0L) diff else null
}

fun getLatestAlarm(
    db: SQLiteDatabase,
    wantNextAlarm: Boolean,
    profile: String,
    context: Context
): Map<String, Any>? {
    val now = Calendar.getInstance()
    val logdbHelper = LogDatabaseHelper(context)

    val cursor = db.rawQuery(
        """
        SELECT * FROM alarms
        WHERE isEnabled = 1 
        AND (profile = ? OR ringOn = 1)
        """, arrayOf(profile)
    )

    Log.d("LocalAlarm", "Found ${cursor.count} enabled alarms in database")

    var intervalToAlarm = Long.MAX_VALUE
    var setAlarm: AlarmModel? = null

    cursor.use {
        while (it.moveToNext()) {
            val alarm = AlarmModel.fromCursor(it)
            val candidateInterval = computeLocalAlarmIntervalMillis(
                alarm.alarmTime,
                alarm.days,
                alarm.alarmDate,
                alarm.ringOn,
                now
            )
            if (candidateInterval != null && candidateInterval < intervalToAlarm) {
                intervalToAlarm = candidateInterval
                setAlarm = alarm
                Log.d("LocalAlarm", "Found better alarm: ID=${alarm.alarmId}, time=${alarm.alarmTime}, interval=$candidateInterval")
            }
        }
    }

    val selected = setAlarm
    if (selected != null) {
        Log.d("LocalAlarm", "Selected local alarm: ID=${selected.alarmId}, time=${selected.alarmTime}, interval=$intervalToAlarm")
        logdbHelper.insertLog(
            "Alarm Scheduled for ${selected.alarmTime}",
            LogDatabaseHelper.Status.SUCCESS,
            LogDatabaseHelper.LogType.DEV
        )

        val result = mapOf<String, Any>(
            "interval" to intervalToAlarm,
            "isActivity" to selected.activityMonitor,
            "activityConditionType" to selected.activityConditionType,
            "activityInterval" to selected.activityInterval,
            "isLocation" to if (selected.isLocationEnabled == 1) selected.locationConditionType else 0,
            "locationConditionType" to selected.locationConditionType,
            "location" to selected.location,
            "isWeather" to selected.isWeatherEnabled,
            "weatherTypes" to selected.weatherTypes,
            "weatherConditionType" to selected.weatherConditionType,
            "alarmID" to selected.alarmId,
            "isSharedAlarm" to false
        )
        Log.d("LocalAlarm", "Returning local alarm data: $result")
        return result
    }

    Log.d("LocalAlarm", "No suitable local alarm found")
    return null
}

fun checkActiveSharedAlarm(context: Context): Map<String, Any>? {

    val sharedPreferences = context.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
    

    val hasSharedAlarm = sharedPreferences.getBoolean("flutter.has_active_shared_alarm", false)
    
    if (!hasSharedAlarm) {
        Log.d("SharedAlarm", "No active shared alarm found in preferences")
        return null
    }
    

    val sharedAlarmTime = sharedPreferences.getString("flutter.shared_alarm_time", null)
    val sharedAlarmId = sharedPreferences.getString("flutter.shared_alarm_id", null)
    
    if (sharedAlarmTime == null || sharedAlarmId == null) {
        Log.d("SharedAlarm", "Missing required shared alarm data: time=$sharedAlarmTime, id=$sharedAlarmId")
        return null
    }
    
    Log.d("SharedAlarm", "Found shared alarm with ID=$sharedAlarmId, time=$sharedAlarmTime")
    
    val isActivityEnabled = sharedPreferences.getInt("flutter.shared_alarm_activity", 0)
    val isLocationEnabled = sharedPreferences.getInt("flutter.shared_alarm_location", 0)
    val location = sharedPreferences.getString("flutter.shared_alarm_location_data", "0.0,0.0") ?: "0.0,0.0"
    val locationConditionType = sharedPreferences.getInt("flutter.shared_alarm_location_condition", 2)
    val isWeatherEnabled = sharedPreferences.getInt("flutter.shared_alarm_weather", 0)
    val weatherTypes = sharedPreferences.getString("flutter.shared_alarm_weather_types", "[]") ?: "[]"
    val weatherConditionType = sharedPreferences.getInt("flutter.shared_alarm_weather_condition", 2)
    val triggerAtMillis = sharedPreferences.getLong("flutter.shared_alarm_trigger_at_ms", -1L)
    val sharedAlarmDays = sharedPreferences.getString("flutter.shared_alarm_days", null)

    val timeToAlarm = computeSharedAlarmIntervalMillis(
        sharedAlarmTime,
        triggerAtMillis,
        allowTomorrowFallback = false,
        sharedAlarmDays = sharedAlarmDays
    )

    Log.d("SharedAlarm", "Time until shared alarm: $timeToAlarm ms")

    if (timeToAlarm != null && timeToAlarm > 0L) {
        val alarmData = mapOf<String, Any>(
            "interval" to timeToAlarm,
            "isActivity" to isActivityEnabled,
            "isLocation" to isLocationEnabled,
            "locationConditionType" to locationConditionType,
            "location" to location,
            "isWeather" to isWeatherEnabled,
            "weatherTypes" to weatherTypes,
            "weatherConditionType" to weatherConditionType,
            "alarmID" to sharedAlarmId,
            "isSharedAlarm" to true
        )
        Log.d("SharedAlarm", "Returning valid shared alarm data: $alarmData")
        return alarmData
    }
    
    Log.d("SharedAlarm", "Shared alarm time is in the past, ignoring")
    return null
}


fun determineNextAlarm(context: Context, profile: String): Map<String, Any>? {
    // Get the next local alarm
    val dbHelper = DatabaseHelper(context)
    val db = dbHelper.readableDatabase
    val localAlarm = getLatestAlarm(db, true, profile, context)
    db.close()
    

    val sharedAlarm = checkActiveSharedAlarm(context)
    

    Log.d("NextAlarm", "Local alarm: $localAlarm")
    Log.d("NextAlarm", "Shared alarm: $sharedAlarm")
    

    if (localAlarm == null && sharedAlarm == null) {
        Log.d("NextAlarm", "No alarms found")
        return null
    }
    

    if (localAlarm == null) {
        Log.d("NextAlarm", "Only shared alarm available, returning shared")
        return sharedAlarm?.let {
            val mutableSharedAlarm = it.toMutableMap()
            mutableSharedAlarm.put("isSharedAlarm", true)
            mutableSharedAlarm
        }
    }
    
    if (sharedAlarm == null) {
        Log.d("NextAlarm", "Only local alarm available, returning local")

        val mutableLocalAlarm = localAlarm.toMutableMap()
        if (!mutableLocalAlarm.containsKey("isSharedAlarm")) {
            mutableLocalAlarm.put("isSharedAlarm", false)
        }
        return mutableLocalAlarm
    }
    

    val localInterval = localAlarm["interval"] as Long
    val sharedInterval = sharedAlarm["interval"] as Long
    
    Log.d("NextAlarm", "Local interval: $localInterval, Shared interval: $sharedInterval")
    
    return if (sharedInterval < localInterval) {
        Log.d("NextAlarm", "Shared alarm is sooner, returning shared")
        val mutableSharedAlarm = sharedAlarm.toMutableMap()
        mutableSharedAlarm.put("isSharedAlarm", true)
        mutableSharedAlarm
    } else {
        Log.d("NextAlarm", "Local alarm is sooner, returning local")
        val mutableLocalAlarm = localAlarm.toMutableMap()
        if (!mutableLocalAlarm.containsKey("isSharedAlarm")) {
            mutableLocalAlarm.put("isSharedAlarm", false)
        }
        mutableLocalAlarm
    }
}

data class AlarmModel(
    val id: Int,
    val minutesSinceMidnight: Int,
    val alarmTime: String,
    val days: String,
    val isOneTime: Int,
    val activityMonitor: Int,
    val activityInterval: Int,
    val isWeatherEnabled: Int,
    val weatherTypes: String,
    val weatherConditionType: Int,
    val activityConditionType: Int,
    val isLocationEnabled: Int,
    val locationConditionType: Int,
    val location: String,
    val alarmDate: String,
    val alarmId: String,
    val ringOn: Int
) {
    companion object {
        @SuppressLint("Range")
        fun fromCursor(cursor: Cursor): AlarmModel {
            val id = cursor.getInt(cursor.getColumnIndex("id"))
            val minutesSinceMidnight = cursor.getInt(cursor.getColumnIndex("minutesSinceMidnight"))
            val alarmTime = cursor.getString(cursor.getColumnIndex("alarmTime"))
            val days = cursor.getString(cursor.getColumnIndex("days"))
            val isOneTime = cursor.getInt(cursor.getColumnIndex("isOneTime"))
            val activityMonitor = cursor.getInt(cursor.getColumnIndex("activityMonitor"))
            val isWeatherEnabled = cursor.getInt(cursor.getColumnIndex("isWeatherEnabled"))
            val weatherTypes = cursor.getString(cursor.getColumnIndex("weatherTypes"))
            
            
            val weatherConditionTypeIndex = cursor.getColumnIndex("weatherConditionType")
            val weatherConditionType = if (weatherConditionTypeIndex >= 0) {
                cursor.getInt(weatherConditionTypeIndex)
            } else {
                2 
            }
            
            val activityConditionTypeIndex = cursor.getColumnIndex("activityConditionType")
            val activityConditionType = if (activityConditionTypeIndex >= 0) {
                cursor.getInt(activityConditionTypeIndex)
            } else {
                2 
            }
            
            val activityIntervalIndex = cursor.getColumnIndex("activityInterval")
            val activityInterval = if (activityIntervalIndex >= 0) {
                cursor.getInt(activityIntervalIndex)
            } else {
                30
            }
            
            val isLocationEnabled = cursor.getInt(cursor.getColumnIndex("isLocationEnabled"))
            
            val locationConditionTypeIndex = cursor.getColumnIndex("locationConditionType")
            val locationConditionType = if (locationConditionTypeIndex >= 0) {
                cursor.getInt(locationConditionTypeIndex)
            } else {
                2 
            }
            
            val location = cursor.getString(cursor.getColumnIndex("location"))
            val alarmDate = cursor.getString(cursor.getColumnIndex("alarmDate"))
            val alarmId = cursor.getString(cursor.getColumnIndex("alarmID"))
            val ringOn = cursor.getInt(cursor.getColumnIndex("ringOn"))
            return AlarmModel(
                id,
                minutesSinceMidnight,
                alarmTime,
                days,
                isOneTime,
                activityMonitor,
                activityInterval,
                isWeatherEnabled,
                weatherTypes,
                weatherConditionType,
                activityConditionType,
                isLocationEnabled,
                locationConditionType,
                location,
                alarmDate,
                alarmId,
                ringOn
            )
        }
    }
}