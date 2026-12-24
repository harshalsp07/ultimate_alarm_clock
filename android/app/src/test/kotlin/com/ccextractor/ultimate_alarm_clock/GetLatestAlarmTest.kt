package com.ccextractor.ultimate_alarm_clock

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Test
import java.util.Calendar
import java.util.TimeZone

class GetLatestAlarmTest {

    private fun calendarAt(
        year: Int,
        month: Int,
        day: Int,
        hour: Int,
        minute: Int,
        second: Int = 0,
        timeZone: TimeZone = TimeZone.getTimeZone("UTC")
    ): Calendar {
        return Calendar.getInstance(timeZone).apply {
            clear()
            set(year, month - 1, day, hour, minute, second)
            set(Calendar.MILLISECOND, 0)
        }
    }

    @Test
    fun passedSundayOnlyRepeatingAlarmAdvancesSevenDays() {
        val now = calendarAt(2026, 12, 20, 21, 21) // Sunday
        val interval = computeLocalAlarmIntervalMillis(
            alarmTime = "08:00",
            days = "1000000", // Sunday only
            alarmDate = "",
            ringOn = 0,
            now = now
        )
        val expected = calendarAt(2026, 12, 27, 8, 0).timeInMillis - now.timeInMillis
        assertEquals(expected, interval)
    }

    @Test
    fun passedSundayAndMondayRepeatingAlarmAdvancesToMonday() {
        val now = calendarAt(2026, 12, 20, 21, 21) // Sunday
        val interval = computeLocalAlarmIntervalMillis(
            alarmTime = "08:00",
            days = "1100000", // Sunday + Monday
            alarmDate = "",
            ringOn = 0,
            now = now
        )
        val expected = calendarAt(2026, 12, 21, 8, 0).timeInMillis - now.timeInMillis
        assertEquals(expected, interval)
    }

    @Test
    fun oneTimeAlarmHandlesTodayTomorrowAndMidnight() {
        val now = calendarAt(2026, 12, 20, 21, 0)
        val laterToday = computeLocalAlarmIntervalMillis("23:30", "0000000", "", 0, now)
        val midnight = computeLocalAlarmIntervalMillis("00:00", "0000000", "", 0, now)

        assertEquals(
            calendarAt(2026, 12, 20, 23, 30).timeInMillis - now.timeInMillis,
            laterToday
        )
        assertEquals(
            calendarAt(2026, 12, 21, 0, 0).timeInMillis - now.timeInMillis,
            midnight
        )
    }

    @Test
    fun ringOnHandlesTodayFutureExpiredTrailingSpaceAndInvalidDates() {
        val now = calendarAt(2026, 12, 21, 10, 0)

        assertEquals(
            calendarAt(2026, 12, 21, 12, 0).timeInMillis - now.timeInMillis,
            computeLocalAlarmIntervalMillis("12:00", "0000000", "2026-12-21", 1, now)
        )
        assertEquals(
            calendarAt(2026, 12, 25, 7, 0).timeInMillis - now.timeInMillis,
            computeLocalAlarmIntervalMillis("07:00", "0000000", "2026-12-25 ", 1, now)
        )
        assertNull(computeLocalAlarmIntervalMillis("09:00", "0000000", "2026-12-21", 1, now))
        assertNull(computeLocalAlarmIntervalMillis("09:00", "0000000", "2026-02-30", 1, now))
        assertNull(computeLocalAlarmIntervalMillis("09:00", "0000000", "999999-01-01", 1, now))
    }

    @Test
    fun nonRepeatingHonorsFutureDateWhileRepeatingIgnoresStaleDate() {
        val now = calendarAt(2026, 12, 21, 10, 0) // Monday

        val nonRepeatingFuture = computeLocalAlarmIntervalMillis(
            alarmTime = "08:00",
            days = "0000000",
            alarmDate = "2026-12-24",
            ringOn = 0,
            now = now
        )
        val repeatingStale = computeLocalAlarmIntervalMillis(
            alarmTime = "11:00",
            days = "0100000", // Monday
            alarmDate = "2026-12-30",
            ringOn = 0,
            now = now
        )

        assertEquals(
            calendarAt(2026, 12, 24, 8, 0).timeInMillis - now.timeInMillis,
            nonRepeatingFuture
        )
        assertEquals(
            calendarAt(2026, 12, 21, 11, 0).timeInMillis - now.timeInMillis,
            repeatingStale
        )
    }

    @Test
    fun dstSpringForwardComputesRealElapsedMilliseconds() {
        val ny = TimeZone.getTimeZone("America/New_York")
        val now = calendarAt(2026, 3, 7, 10, 0, timeZone = ny)
        val interval = computeLocalAlarmIntervalMillis(
            alarmTime = "10:00",
            days = "1000000", // Sunday 2026-03-08
            alarmDate = "",
            ringOn = 0,
            now = now
        )
        assertNotNull(interval)
        assertEquals(23L * 60L * 60L * 1000L, interval)
    }

    @Test
    fun sharedAlarmIntervalUsesAbsoluteTimestampAndLegacyFallback() {
        val ny = TimeZone.getTimeZone("America/New_York")
        val now = calendarAt(2026, 12, 21, 7, 0) // Monday 07:00 UTC
        val friday = calendarAt(2026, 12, 25, 8, 0).timeInMillis
        val past = calendarAt(2026, 12, 20, 8, 0).timeInMillis

        assertEquals(
            friday - now.timeInMillis,
            computeSharedAlarmIntervalMillis("08:00", friday, now.timeInMillis, timeZone = now.timeZone)
        )
        assertNull(
            computeSharedAlarmIntervalMillis(
                sharedAlarmTime = "08:00",
                triggerAtMillis = past,
                nowMillis = now.timeInMillis,
                sharedAlarmDays = "0000000",
                timeZone = now.timeZone
            )
        )
        assertNull(
            computeSharedAlarmIntervalMillis(
                sharedAlarmTime = "06:00",
                triggerAtMillis = -1L,
                nowMillis = now.timeInMillis,
                allowTomorrowFallback = false,
                timeZone = now.timeZone
            )
        )
        val tomorrowFallback = computeSharedAlarmIntervalMillis(
            sharedAlarmTime = "06:00",
            triggerAtMillis = -1L,
            nowMillis = now.timeInMillis,
            allowTomorrowFallback = true,
            timeZone = now.timeZone
        )
        assertNotNull(tomorrowFallback)

        val nyNow = calendarAt(2026, 12, 21, 7, 0, timeZone = ny)
        assertNull(
            computeSharedAlarmIntervalMillis(
                sharedAlarmTime = "06:00",
                triggerAtMillis = -1L,
                nowMillis = nyNow.timeInMillis,
                allowTomorrowFallback = false,
                timeZone = ny
            )
        )
        assertEquals(
            23L * 60L * 60L * 1000L,
            computeSharedAlarmIntervalMillis(
                sharedAlarmTime = "06:00",
                triggerAtMillis = -1L,
                nowMillis = nyNow.timeInMillis,
                allowTomorrowFallback = true,
                timeZone = ny
            )
        )
    }

    @Test
    fun repeatingSharedAlarmRecomputesAfterElapsedTriggerWhileOneTimeExpires() {
        val utc = TimeZone.getTimeZone("UTC")
        val elapsedMonday = calendarAt(2026, 12, 21, 8, 0, timeZone = utc).timeInMillis
        val rebootTuesday = calendarAt(2026, 12, 22, 7, 0, timeZone = utc).timeInMillis
        val futureFriday = calendarAt(2026, 12, 25, 8, 0, timeZone = utc).timeInMillis

        assertEquals(
            1L * 60L * 60L * 1000L,
            computeSharedAlarmIntervalMillis(
                sharedAlarmTime = "08:00",
                triggerAtMillis = elapsedMonday,
                nowMillis = rebootTuesday,
                sharedAlarmDays = "1111111",
                timeZone = utc
            )
        )
        assertEquals(
            25L * 60L * 60L * 1000L,
            computeSharedAlarmIntervalMillis(
                sharedAlarmTime = "08:00",
                triggerAtMillis = elapsedMonday,
                nowMillis = rebootTuesday,
                sharedAlarmDays = "0101000", // Mon + Wed
                timeZone = utc
            )
        )
        assertNull(
            computeSharedAlarmIntervalMillis(
                sharedAlarmTime = "08:00",
                triggerAtMillis = elapsedMonday,
                nowMillis = rebootTuesday,
                sharedAlarmDays = "0000000",
                timeZone = utc
            )
        )
        assertEquals(
            futureFriday - rebootTuesday,
            computeSharedAlarmIntervalMillis(
                sharedAlarmTime = "08:00",
                triggerAtMillis = futureFriday,
                nowMillis = rebootTuesday,
                sharedAlarmDays = "0101000",
                timeZone = utc
            )
        )
        // Unknown/legacy recurrence (null days) preserves daily boot fallback while
        // checkActiveSharedAlarm (allowTomorrowFallback = false) rejects elapsed trigger.
        assertEquals(
            1L * 60L * 60L * 1000L,
            computeSharedAlarmIntervalMillis(
                sharedAlarmTime = "08:00",
                triggerAtMillis = elapsedMonday,
                nowMillis = rebootTuesday,
                allowTomorrowFallback = true,
                sharedAlarmDays = null,
                timeZone = utc
            )
        )
        assertNull(
            computeSharedAlarmIntervalMillis(
                sharedAlarmTime = "08:00",
                triggerAtMillis = elapsedMonday,
                nowMillis = rebootTuesday,
                allowTomorrowFallback = false,
                sharedAlarmDays = null,
                timeZone = utc
            )
        )
    }

    @Test
    fun fcmTimeOnlyRescheduleHonorsStoredRepeatDaysAndDstGapMatchesDart() {
        val utc = TimeZone.getTimeZone("UTC")
        // Friday 2026-12-25 18:00 UTC; Mon-Fri alarm edited to 08:00 must arm Monday 2026-12-28 08:00
        val fridayEvening = calendarAt(2026, 12, 25, 18, 0, timeZone = utc).timeInMillis
        val mondayMorning = calendarAt(2026, 12, 28, 8, 0, timeZone = utc).timeInMillis
        assertEquals(
            mondayMorning - fridayEvening,
            computeSharedAlarmIntervalMillis(
                sharedAlarmTime = "08:00",
                triggerAtMillis = -1L,
                nowMillis = fridayEvening,
                allowTomorrowFallback = true,
                sharedAlarmDays = "0111110", // Mon-Fri
                timeZone = utc
            )
        )

        // 2027-03-14 America/New_York spring-forward: cached "02:30" resolves to 03:30 EDT (same as Dart)
        val ny = TimeZone.getTimeZone("America/New_York")
        val sundayOneAmEst = calendarAt(2027, 3, 14, 1, 0, timeZone = ny).timeInMillis
        val expectedThreeThirtyEdt = calendarAt(2027, 3, 14, 3, 30, timeZone = ny).timeInMillis
        assertEquals(
            expectedThreeThirtyEdt - sundayOneAmEst,
            computeSharedAlarmIntervalMillis(
                sharedAlarmTime = "02:30",
                triggerAtMillis = calendarAt(2027, 3, 7, 2, 30, timeZone = ny).timeInMillis,
                nowMillis = sundayOneAmEst,
                sharedAlarmDays = "1000000", // Sunday
                timeZone = ny
            )
        )
    }
}
