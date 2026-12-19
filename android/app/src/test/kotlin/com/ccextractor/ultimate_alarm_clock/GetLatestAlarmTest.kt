package com.ccextractor.ultimate_alarm_clock

import com.ccextractor.ultimate_alarm_clock.ultimate_alarm_clock.AlarmUtils
import com.ccextractor.ultimate_alarm_clock.ultimate_alarm_clock.ExpiredAlarmOccurrenceException
import com.ccextractor.ultimate_alarm_clock.ultimate_alarm_clock.SharedSlotSnapshot
import com.ccextractor.ultimate_alarm_clock.ultimate_alarm_clock.canCommitSharedSlotEdit
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import java.util.Calendar
import java.util.TimeZone

/**
 * JVM unit tests for native local alarm selection math in [GetLatestAlarm.kt].
 *
 * SQLite stores `alarm.days` in Sunday-first order (`0 = Sunday .. 6 = Saturday`),
 * matching `Calendar.DAY_OF_WEEK - 1` and `AlarmModel.boolListToString`.
 */
class GetLatestAlarmTest {
    @Test
    fun sharedEditRecomputesMidnightCrossingFromOwnerDays() {
        val monday = cal(2026, 12, 7, 12, 0)
        assertEquals("0010000" to 735L * 60000, editedSharedSchedule(
            "00:15", "0100000", "", false, 30, monday
        ))
        assertEquals("0100000" to 675L * 60000, editedSharedSchedule(
            "23:15", "0100000", "", false, 30, monday
        ))
        assertEquals("1000000" to 705L * 60000, editedSharedSchedule(
            "23:45", "0100000", "2026-12-07", true, -30, cal(2026, 12, 6, 12, 0)
        ))
    }

    @Test
    fun sharedEditKeepsRingOnBeforeRepeatMask() {
        val thursday = cal(2026, 12, 10, 12, 0)
        assertEquals(hoursMs(21), editedSharedSchedule(
            "09:00", "0010000", "2026-12-11", true, 0, thursday
        )?.second)
        assertEquals(hoursMs(117), editedSharedSchedule(
            "09:00", "0010000", "2026-12-11", false, 0, thursday
        )?.second)
    }

    @Test
    fun sharedEditFallsBackToBaseDaysWhenBaseDateIsMalformed() {
        val monday = cal(2026, 12, 7, 12, 0)
        assertEquals("0010000" to 735L * 60000, editedSharedSchedule(
            "00:15", "0100000", "not-a-date", true, 30, monday
        ))
    }

    private val utc: TimeZone = TimeZone.getTimeZone("UTC")
    private val newYork: TimeZone = TimeZone.getTimeZone("America/New_York")

    private fun cal(
        year: Int,
        month: Int,
        day: Int,
        hour: Int,
        minute: Int,
        second: Int = 0,
        tz: TimeZone = utc
    ): Calendar = Calendar.getInstance(tz).apply {
        set(year, month - 1, day, hour, minute, second)
        set(Calendar.MILLISECOND, 0)
    }

    private fun hoursMs(hours: Long): Long = hours * 3_600_000L
    private fun minsMs(minutes: Long): Long = minutes * 60_000L

    @Test
    fun passedSundayMorningLosesToUpcomingSundayNight() {
        // Sunday 2026-12-06 21:21
        val sunday2121 = cal(2026, 12, 6, 21, 21)

        val sun0800Interval = computeLocalAlarmIntervalMillis(
            alarmTime = "08:00",
            days = "1000000", // Sunday only
            alarmDate = "",
            ringOn = 0,
            nowCalendar = sunday2121
        )
        val sun2331Interval = computeLocalAlarmIntervalMillis(
            alarmTime = "23:31",
            days = "1000000", // Sunday only
            alarmDate = "",
            ringOn = 0,
            nowCalendar = sunday2121
        )

        val expected0800 = hoursMs(6L * 24 + 10) + minsMs(39)
        val expected2331 = hoursMs(2) + minsMs(10)

        assertEquals(expected0800, sun0800Interval)
        assertEquals(expected2331, sun2331Interval)
        assertTrue(sun2331Interval!! < sun0800Interval!!)
    }

    @Test
    fun passedRepeatingDayAdvancesToNextEnabledWeekdayAndWrapsWeek() {
        // Monday 2026-12-07 10:00 (DAY_OF_WEEK - 1 == 1)
        val monday1000 = cal(2026, 12, 7, 10, 0)
        // Mon + Wed -> Sun=0, Mon=1, Tue=0, Wed=1 -> "0101000"
        val monWedInterval = computeLocalAlarmIntervalMillis(
            alarmTime = "08:00",
            days = "0101000",
            alarmDate = "",
            ringOn = 0,
            nowCalendar = monday1000
        )
        assertEquals(hoursMs(46), monWedInterval)

        // Single-day Monday wraps 7 days ahead once Monday's slot passes.
        val monOnlyInterval = computeLocalAlarmIntervalMillis(
            alarmTime = "08:00",
            days = "0100000",
            alarmDate = "",
            ringOn = 0,
            nowCalendar = monday1000
        )
        assertEquals(hoursMs(7L * 24 - 2), monOnlyInterval)

        // Friday 2026-12-11 10:00 with Mon + Fri ("0100010") wraps to Monday (+70h).
        val friday1000 = cal(2026, 12, 11, 10, 0)
        val monFriWrapInterval = computeLocalAlarmIntervalMillis(
            alarmTime = "08:00",
            days = "0100010",
            alarmDate = "",
            ringOn = 0,
            nowCalendar = friday1000
        )
        assertEquals(hoursMs(70), monFriWrapInterval)
    }

    @Test
    fun upcomingAndExactMinuteBoundariesAreHandledConsistently() {
        val monday1000 = cal(2026, 12, 7, 10, 0)

        // Upcoming later today
        assertEquals(
            hoursMs(1),
            computeLocalAlarmIntervalMillis(
                alarmTime = "11:00",
                days = "0100000",
                alarmDate = "",
                ringOn = 0,
                nowCalendar = monday1000
            )
        )

        // Exact trigger minute (diff == 0 ms) defers to next week's occurrence
        assertEquals(
            hoursMs(7L * 24),
            computeLocalAlarmIntervalMillis(
                alarmTime = "10:00",
                days = "0100000",
                alarmDate = "",
                ringOn = 0,
                nowCalendar = monday1000
            )
        )

        // One second before trigger minute still targets today
        val monday095959 = cal(2026, 12, 7, 9, 59, second = 59)
        assertEquals(
            1_000L,
            computeLocalAlarmIntervalMillis(
                alarmTime = "10:00",
                days = "0100000",
                alarmDate = "",
                ringOn = 0,
                nowCalendar = monday095959
            )
        )
    }

    @Test
    fun dateSpecificAndRingOnPrecedenceMatchesDartScheduling() {
        val monday1000 = cal(2026, 12, 7, 10, 0)

        // Repeat-free alarm honors future alarmDate even when ringOn == 0
        assertEquals(
            hoursMs(4L * 24),
            computeLocalAlarmIntervalMillis(
                alarmTime = "10:00",
                days = "0000000",
                alarmDate = "2026-12-11 ",
                ringOn = 0,
                nowCalendar = monday1000
            )
        )

        // Stale alarmDate with ringOn == 0 does not override repeating days
        assertEquals(
            hoursMs(1),
            computeLocalAlarmIntervalMillis(
                alarmTime = "11:00",
                days = "0100000",
                alarmDate = "2026-12-11",
                ringOn = 0,
                nowCalendar = monday1000
            )
        )

        // ringOn == 1 future date overrides weekday repeat (Tue repeat overridden by Fri date)
        assertEquals(
            hoursMs(4L * 24),
            computeLocalAlarmIntervalMillis(
                alarmTime = "10:00",
                days = "0010000",
                alarmDate = "2026-12-11",
                ringOn = 1,
                nowCalendar = monday1000
            )
        )

        // ringOn == 1 for today upcoming fires today even if today isn't a repeat day
        assertEquals(
            hoursMs(1),
            computeLocalAlarmIntervalMillis(
                alarmTime = "11:00",
                days = "0001000", // Wed
                alarmDate = "2026-12-07",
                ringOn = 1,
                nowCalendar = monday1000
            )
        )

        // ringOn == 1 for today when time has already passed falls back to repeat schedule
        assertEquals(
            hoursMs(46),
            computeLocalAlarmIntervalMillis(
                alarmTime = "08:00",
                days = "0001000", // Wed
                alarmDate = "2026-12-07",
                ringOn = 1,
                nowCalendar = monday1000
            )
        )

        // ringOn == 1 non-repeating passed today falls back to tomorrow
        assertEquals(
            hoursMs(22),
            computeLocalAlarmIntervalMillis(
                alarmTime = "08:00",
                days = "0000000",
                alarmDate = "2026-12-07",
                ringOn = 1,
                nowCalendar = monday1000
            )
        )

        // Past alarmDate with ringOn == 1 falls back cleanly to normal schedule
        assertEquals(
            hoursMs(46),
            computeLocalAlarmIntervalMillis(
                alarmTime = "08:00",
                days = "0001000",
                alarmDate = "2026-12-06",
                ringOn = 1,
                nowCalendar = monday1000
            )
        )
    }

    @Test
    fun dstSpringForwardAndFallBackUseActualWallClockElapsedMillis() {
        // Spring forward in America/New_York: 2026-03-08 02:00 EST -> 03:00 EDT (23-hour day)
        val march8Noon = cal(2026, 3, 8, 12, 0, tz = newYork)
        assertEquals(1L, getDaysFromCurrentDate("2026-03-09", march8Noon))

        // Sat 2026-03-07 12:00 EST -> Sun 2026-03-08 07:00 EDT = 18 elapsed hours
        val march7Noon = cal(2026, 3, 7, 12, 0, tz = newYork)
        assertEquals(
            hoursMs(18),
            computeLocalAlarmIntervalMillis(
                alarmTime = "07:00",
                days = "0000000",
                alarmDate = "2026-03-08",
                ringOn = 1,
                nowCalendar = march7Noon
            )
        )

        // Fall back in America/New_York: 2026-11-01 02:00 EDT -> 01:00 EST (25-hour day)
        // Sat 2026-10-31 12:00 EDT -> Sun 2026-11-01 07:00 EST = 20 elapsed hours
        val oct31Noon = cal(2026, 10, 31, 12, 0, tz = newYork)
        assertEquals(
            hoursMs(20),
            computeLocalAlarmIntervalMillis(
                alarmTime = "07:00",
                days = "0000000",
                alarmDate = "",
                ringOn = 0,
                nowCalendar = oct31Noon
            )
        )
        assertEquals(
            hoursMs(20),
            computeLocalAlarmIntervalMillis(
                alarmTime = "07:00",
                days = "1000000", // Sunday
                alarmDate = "",
                ringOn = 0,
                nowCalendar = oct31Noon
            )
        )

        // Nonexistent 02:30 during 2026-03-08 spring-forward resolves to 03:30 EDT,
        // so at 03:05 EDT it is still 25 minutes upcoming (matching Dart).
        val march8At0305 = cal(2026, 3, 8, 3, 5, tz = newYork)
        assertEquals(
            minsMs(25),
            computeLocalAlarmIntervalMillis(
                alarmTime = "02:30",
                days = "0000000",
                alarmDate = "",
                ringOn = 0,
                nowCalendar = march8At0305
            )
        )
    }

    @Test
    fun sharedAlarmCacheUsesPersistedTriggerTimestampWithLegacyFallback() {
        val monday0700 = cal(2026, 12, 7, 7, 0)
        val monday0800TriggerMs = cal(2026, 12, 7, 8, 0).timeInMillis
        val friday0800TriggerMs = cal(2026, 12, 11, 8, 0).timeInMillis

        assertEquals(hoursMs(98), computeEditedSharedIntervalMillis(
            "09:00", friday0800TriggerMs, "0000000", monday0700
        ))
        assertEquals(hoursMs(2), computeEditedSharedIntervalMillis(
            "09:00", monday0800TriggerMs, "0100010", monday0700
        ))
        assertEquals(hoursMs(98), computeEditedSharedIntervalMillis(
            "09:00", friday0800TriggerMs, "0100010", monday0700
        ))
        assertEquals(-1L, computeEditedSharedIntervalMillis(
            "25:00", friday0800TriggerMs, "0100010", monday0700
        ))
        // Future-day shared alarm honors persisted triggerAtMillis instead of today
        assertEquals(
            hoursMs(4L * 24 + 1),
            computeSharedAlarmIntervalMillis(
                sharedAlarmTime = "08:00",
                triggerAtMillis = friday0800TriggerMs,
                nowCalendar = monday0700
            )
        )

        // Expired persisted trigger returns -1 even if clock time appears later today
        val pastTriggerMs = cal(2026, 12, 6, 8, 0).timeInMillis
        assertEquals(
            -1L,
            computeSharedAlarmIntervalMillis(
                sharedAlarmTime = "08:00",
                triggerAtMillis = pastTriggerMs,
                nowCalendar = monday0700
            )
        )

        assertEquals(hoursMs(1), computeSharedAlarmIntervalMillis(
            "08:00", pastTriggerMs, monday0700, true, "1111111"
        ))
        assertEquals(hoursMs(6 * 24L + 1), computeSharedAlarmIntervalMillis(
            "08:00", pastTriggerMs, monday0700, true, "1000000"
        ))
        assertEquals(-1L, computeSharedAlarmIntervalMillis(
            "08:00", pastTriggerMs, monday0700, true, "0000000"
        ))
        // Legacy entries without triggerAtMillis respect allowNextDayFallback
        val monday0900 = cal(2026, 12, 7, 9, 0)
        assertEquals(
            -1L,
            computeSharedAlarmIntervalMillis(
                sharedAlarmTime = "08:00",
                triggerAtMillis = 0L,
                nowCalendar = monday0900,
                allowNextDayFallback = false
            )
        )
        assertEquals(
            hoursMs(23),
            computeSharedAlarmIntervalMillis(
                sharedAlarmTime = "08:00",
                triggerAtMillis = 0L,
                nowCalendar = monday0900,
                allowNextDayFallback = true
            )
        )
    }

    @Test
    fun malformedDatesTimesAndDayMasksAreRejectedSafely() {
        val monday1000 = cal(2026, 12, 7, 10, 0)

        assertEquals(-1L, getDaysFromCurrentDate("", monday1000))
        assertEquals(-1L, getDaysFromCurrentDate("   ", monday1000))
        assertEquals(-1L, getDaysFromCurrentDate("2026-02-30", monday1000))
        assertEquals(-1L, getDaysFromCurrentDate("2026-12-11foo", monday1000))
        assertEquals(-1L, getDaysFromCurrentDate("2026-12-06", monday1000))
        assertEquals(0L, getDaysFromCurrentDate("2026-12-07", monday1000))
        assertEquals(4L, getDaysFromCurrentDate("2026-12-11 ", monday1000))

        assertNull(computeLocalAlarmIntervalMillis("08:00", "101", "", 0, monday1000))
        assertNull(computeLocalAlarmIntervalMillis("08:00", "000000x", "", 0, monday1000))
        assertNull(computeLocalAlarmIntervalMillis("25:00", "0100000", "", 0, monday1000))
        assertNull(computeLocalAlarmIntervalMillis("08:00abc", "0100000", "", 0, monday1000))
    }

    @Test(expected = IllegalArgumentException::class)
    fun getDaysUntilNextAlarmRejectsInvalidLength() {
        getDaysUntilNextAlarm("101", 0)
    }

    @Test(expected = IllegalArgumentException::class)
    fun getDaysUntilNextAlarmRejectsNonBinaryCharacters() {
        getDaysUntilNextAlarm("000000a", 0)
    }

    @Test
    fun bootRetryAdvancesRepeatingSharedAlarmWhenOccurrenceExpiresDuringScheduling() {
        val today0800 = cal(2026, 12, 7, 8, 0).timeInMillis
        val tomorrow0800 = cal(2026, 12, 8, 8, 0).timeInMillis
        val beforeExpiry = cal(2026, 12, 7, 7, 59, 59).apply {
            set(Calendar.MILLISECOND, 999)
        }
        val afterExpiry = cal(2026, 12, 7, 8, 0, 0).apply {
            set(Calendar.MILLISECOND, 1)
        }
        var clockCall = 0
        var scheduleCall = 0

        val restored = scheduleSharedAlarmWithExpiryRetry(
            sharedAlarmTime = "08:00",
            triggerAtMillis = today0800,
            repeatDays = "1111111",
            nowProvider = {
                if (clockCall++ == 0) beforeExpiry else afterExpiry
            }
        ) { _, scheduledTriggerAtMillis ->
            scheduleCall++
            if (scheduledTriggerAtMillis == today0800) {
                throw ExpiredAlarmOccurrenceException()
            }
            scheduledTriggerAtMillis
        }

        assertEquals(2, scheduleCall)
        assertEquals(tomorrow0800, restored)
    }

    @Test
    fun bootRetryRejectsDateSpecificSharedAlarmWhenOccurrenceExpiresDuringScheduling() {
        val today0800 = cal(2026, 12, 7, 8, 0).timeInMillis
        val beforeExpiry = cal(2026, 12, 7, 7, 59, 59).apply {
            set(Calendar.MILLISECOND, 999)
        }
        val afterExpiry = cal(2026, 12, 7, 8, 0, 0).apply {
            set(Calendar.MILLISECOND, 1)
        }
        var clockCall = 0
        var scheduleCall = 0

        val restored = scheduleSharedAlarmWithExpiryRetry(
            sharedAlarmTime = "08:00",
            triggerAtMillis = today0800,
            repeatDays = "0000000",
            nowProvider = {
                if (clockCall++ == 0) beforeExpiry else afterExpiry
            }
        ) { _, scheduledTriggerAtMillis ->
            scheduleCall++
            if (scheduledTriggerAtMillis <= afterExpiry.timeInMillis) {
                throw ExpiredAlarmOccurrenceException()
            }
            scheduledTriggerAtMillis
        }

        assertEquals(1, scheduleCall)
        assertNull(restored)
    }

    @Test
    fun ringHandoffTokenIsSingleUseAndRejectsForgedOrExpiredTokens() {
        val now = 1_000_000L
        val token = AlarmUtils.issueRingHandoffToken(
            alarmID = "alarm-42",
            isSharedAlarm = true,
            nowMillis = now
        )

        assertNull(AlarmUtils.consumeRingHandoff(null, now))
        assertNull(AlarmUtils.consumeRingHandoff("", now))
        assertNull(AlarmUtils.consumeRingHandoff("forged-token", now))

        val consumed = AlarmUtils.consumeRingHandoff(token, now + 1_000L)
        assertNotNull(consumed)
        assertEquals("alarm-42", consumed!!.alarmID)
        assertTrue(consumed.isSharedAlarm)
        assertNull(AlarmUtils.consumeRingHandoff(token, now + 1_000L))

        val expiredToken = AlarmUtils.issueRingHandoffToken(
            alarmID = "alarm-99",
            isSharedAlarm = false,
            nowMillis = now
        )
        assertNull(AlarmUtils.consumeRingHandoff(expiredToken, now + 120_001L))
    }

    @Test
    fun sharedSlotEditRequiresMatchingActiveAlarmAndVersion() {
        val snapshot = SharedSlotSnapshot(active = true, alarmId = "shared-A", version = 3L)

        assertTrue(canCommitSharedSlotEdit(snapshot, "shared-A", 3L))
        assertFalse(canCommitSharedSlotEdit(snapshot.copy(version = 4L), "shared-A", 3L))
        assertFalse(canCommitSharedSlotEdit(snapshot.copy(alarmId = "shared-B", version = 4L), "shared-A", 3L))
        assertFalse(canCommitSharedSlotEdit(snapshot.copy(active = false), "shared-A", 3L))
    }

    @Test
    fun legacyCacheMigratesBaseScheduleFromReschedulePush() {
        val mondayNoon = cal(2026, 12, 7, 12, 0)
        val tue0015TriggerMs = cal(2026, 12, 8, 0, 15).timeInMillis
        val schedule = resolveEditedSharedSchedule(
            newAlarmTime = "23:15",
            pushData = mapOf(
                "baseDays" to "0100000",
                "alarmDate" to "",
                "ringOn" to "false",
                "personalOffsetMinutes" to "30"
            ),
            cachedBaseDays = null,
            cachedDays = "0010000",
            cachedAlarmDate = "",
            cachedRingOn = false,
            cachedOffsetMinutes = 0,
            cachedTriggerAtMillis = tue0015TriggerMs,
            now = mondayNoon
        )

        assertNotNull(schedule)
        assertEquals("0100000", schedule!!.days)
        assertEquals(hoursMs(11) + minsMs(15), schedule.intervalMillis)
        assertEquals("0100000", schedule.migratedBaseDays)
        assertEquals("", schedule.migratedAlarmDate)
        assertEquals(false, schedule.migratedRingOn)
        assertEquals(30, schedule.migratedOffsetMinutes)
    }

    @Test
    fun legacyCacheRecoversRingOnDateOverRepeatScheduleWithoutBaseDays() {
        val thursdayNoon = cal(2026, 12, 10, 12, 0)
        val friday0800TriggerMs = cal(2026, 12, 11, 8, 0).timeInMillis

        assertEquals(
            hoursMs(21),
            computeEditedSharedIntervalMillis(
                "09:00", friday0800TriggerMs, "0010000", thursdayNoon
            )
        )

        val recovered = resolveEditedSharedSchedule(
            newAlarmTime = "09:00",
            pushData = emptyMap(),
            cachedBaseDays = null,
            cachedDays = "0010000",
            cachedAlarmDate = "",
            cachedRingOn = false,
            cachedOffsetMinutes = 0,
            cachedTriggerAtMillis = friday0800TriggerMs,
            now = thursdayNoon
        )
        assertNotNull(recovered)
        assertEquals("0010000", recovered!!.days)
        assertEquals(hoursMs(21), recovered.intervalMillis)
        assertEquals("2026-12-11", recovered.migratedAlarmDate)
        assertEquals(true, recovered.migratedRingOn)

        val subsequent = resolveEditedSharedSchedule(
            newAlarmTime = "10:00",
            pushData = emptyMap(),
            cachedBaseDays = null,
            cachedDays = recovered.days,
            cachedAlarmDate = recovered.migratedAlarmDate!!,
            cachedRingOn = recovered.migratedRingOn!!,
            cachedOffsetMinutes = 0,
            cachedTriggerAtMillis = thursdayNoon.timeInMillis + recovered.intervalMillis,
            now = cal(2026, 12, 10, 13, 0)
        )
        assertNotNull(subsequent)
        assertEquals(hoursMs(21), subsequent!!.intervalMillis)

        val afterRingOnDatePassed = resolveEditedSharedSchedule(
            newAlarmTime = "09:00",
            pushData = emptyMap(),
            cachedBaseDays = null,
            cachedDays = recovered.days,
            cachedAlarmDate = recovered.migratedAlarmDate,
            cachedRingOn = recovered.migratedRingOn,
            cachedOffsetMinutes = 0,
            cachedTriggerAtMillis = friday0800TriggerMs,
            now = cal(2026, 12, 13, 12, 0)
        )
        assertNotNull(afterRingOnDatePassed)
        assertEquals(hoursMs(45), afterRingOnDatePassed!!.intervalMillis)

        val tuesday0700 = cal(2026, 12, 8, 7, 0)
        val tuesday0800TriggerMs = cal(2026, 12, 8, 8, 0).timeInMillis
        val repeatOnlyAdvance = resolveEditedSharedSchedule(
            newAlarmTime = "06:00",
            pushData = emptyMap(),
            cachedBaseDays = null,
            cachedDays = "0010000",
            cachedAlarmDate = "",
            cachedRingOn = false,
            cachedOffsetMinutes = 0,
            cachedTriggerAtMillis = tuesday0800TriggerMs,
            now = tuesday0700
        )
        assertNotNull(repeatOnlyAdvance)
        assertEquals(hoursMs(167), repeatOnlyAdvance!!.intervalMillis)
        assertNull(repeatOnlyAdvance.migratedAlarmDate)
        assertNull(repeatOnlyAdvance.migratedRingOn)
    }

    @Test
    fun legacyUnknownMaskFallsBackAcrossRebootsWhileKnownOneTimeExpires() {
        val monday0801 = cal(2026, 12, 7, 8, 1)
        val expiredToday0800 = cal(2026, 12, 7, 8, 0).timeInMillis

        assertFalse(hasValidRepeatMask(""))
        assertTrue(hasValidRepeatMask("0000000"))

        assertEquals(
            hoursMs(24) - minsMs(1),
            computeSharedAlarmIntervalMillis(
                sharedAlarmTime = "08:00",
                triggerAtMillis = expiredToday0800,
                nowCalendar = monday0801,
                allowNextDayFallback = true,
                repeatDays = ""
            )
        )
        assertEquals(
            -1L,
            computeSharedAlarmIntervalMillis(
                sharedAlarmTime = "08:00",
                triggerAtMillis = expiredToday0800,
                nowCalendar = monday0801,
                allowNextDayFallback = false,
                repeatDays = ""
            )
        )
        assertEquals(
            -1L,
            computeSharedAlarmIntervalMillis(
                sharedAlarmTime = "08:00",
                triggerAtMillis = expiredToday0800,
                nowCalendar = monday0801,
                allowNextDayFallback = true,
                repeatDays = "0000000"
            )
        )
    }

    @Test
    fun sharedEditRevisionRejectsOlderDuplicateAndUnrevisionedDowngrades() {
        assertTrue(shouldApplySharedEditRevision(null, 0L))
        assertTrue(shouldApplySharedEditRevision(100L, 0L))
        assertTrue(shouldApplySharedEditRevision(200L, 100L))
        assertFalse(shouldApplySharedEditRevision(100L, 200L))
        assertFalse(shouldApplySharedEditRevision(200L, 200L))
        assertFalse(shouldApplySharedEditRevision(null, 200L))
    }

    @Test
    fun editedSharedRetryAdvancesRepeatingAlarmAndRejectsExpiredOneTime() {
        val beforeExpiry = cal(2026, 12, 7, 7, 59, 59).apply {
            set(Calendar.MILLISECOND, 999)
        }
        val afterExpiry = cal(2026, 12, 7, 8, 0, 0).apply {
            set(Calendar.MILLISECOND, 1)
        }
        val today0800 = cal(2026, 12, 7, 8, 0).timeInMillis
        val tomorrow0800 = cal(2026, 12, 8, 8, 0).timeInMillis

        var repeatClock = 0
        var repeatCalls = 0
        val dailyResult = scheduleEditedSharedWithExpiryRetry(
            nowProvider = { if (repeatClock++ == 0) beforeExpiry else afterExpiry },
            resolve = { now ->
                resolveEditedSharedSchedule(
                    newAlarmTime = "08:00",
                    pushData = mapOf("baseDays" to "1111111", "ringOn" to "false", "alarmDate" to ""),
                    cachedBaseDays = null,
                    cachedDays = "1111111",
                    cachedAlarmDate = "",
                    cachedRingOn = false,
                    cachedOffsetMinutes = 0,
                    cachedTriggerAtMillis = today0800,
                    now = now
                )
            },
            schedule = { _, triggerAtMillis ->
                repeatCalls++
                if (triggerAtMillis == today0800) throw ExpiredAlarmOccurrenceException()
                triggerAtMillis
            }
        )
        assertNotNull(dailyResult)
        assertEquals(2, repeatCalls)
        assertEquals(tomorrow0800, dailyResult!!.second)

        var oneTimeClock = 0
        var oneTimeCalls = 0
        val oneTimeResult = scheduleEditedSharedWithExpiryRetry(
            nowProvider = { if (oneTimeClock++ == 0) beforeExpiry else afterExpiry },
            resolve = { now ->
                resolveEditedSharedSchedule(
                    newAlarmTime = "08:00",
                    pushData = mapOf("baseDays" to "0000000", "ringOn" to "true", "alarmDate" to "2026-12-07"),
                    cachedBaseDays = null,
                    cachedDays = "0000000",
                    cachedAlarmDate = "2026-12-07",
                    cachedRingOn = true,
                    cachedOffsetMinutes = 0,
                    cachedTriggerAtMillis = today0800,
                    now = now
                )
            },
            schedule = { _, triggerAtMillis ->
                oneTimeCalls++
                if (triggerAtMillis <= afterExpiry.timeInMillis) throw ExpiredAlarmOccurrenceException()
                triggerAtMillis
            }
        )
        assertNull(oneTimeResult)
        assertEquals(1, oneTimeCalls)

        var legacyBootClock = 0
        var legacyBootCalls = 0
        val legacyBootResult = scheduleSharedAlarmWithExpiryRetry(
            sharedAlarmTime = "08:00",
            triggerAtMillis = 0L,
            repeatDays = "",
            nowProvider = { if (legacyBootClock++ == 0) beforeExpiry else afterExpiry }
        ) { _, triggerAtMillis ->
            legacyBootCalls++
            if (triggerAtMillis == today0800) throw ExpiredAlarmOccurrenceException()
            triggerAtMillis
        }
        assertEquals(2, legacyBootCalls)
        assertEquals(tomorrow0800, legacyBootResult)
    }
}
