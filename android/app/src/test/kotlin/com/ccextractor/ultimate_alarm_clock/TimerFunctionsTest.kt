package com.ccextractor.ultimate_alarm_clock

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Test
import java.util.TimeZone

class TimerFunctionsTest {

    @Test
    fun parsesSixDigitMicrosecondTimestampWithoutMillisecondInflation() {
        val utc = TimeZone.getTimeZone("UTC")
        val startedOn = "2026-12-12 12:00:00.854321"
        val startMillis = parseStartedOnMillis(startedOn, utc)
        assertNotNull(startMillis)

        val nowMillis = parseStartedOnMillis("2026-12-12 12:00:01.000", utc)!!
        val remaining = isFutureDatetimeWithMillis(
            datetimeString = startedOn,
            milliseconds = 60_000L,
            nowMillis = nowMillis,
            timeZone = utc,
        )
        assertEquals(59_854L, remaining)
    }

    @Test
    fun parsesFractionalSecondsOfVaryingLengthsAndNoFraction() {
        val utc = TimeZone.getTimeZone("UTC")
        val base = parseStartedOnMillis("2026-12-12 12:00:00", utc)!!
        assertEquals(base + 800L, parseStartedOnMillis("2026-12-12 12:00:00.8", utc))
        assertEquals(base + 850L, parseStartedOnMillis("2026-12-12 12:00:00.85", utc))
        assertEquals(base + 854L, parseStartedOnMillis("2026-12-12 12:00:00.854", utc))
        assertEquals(base + 999L, parseStartedOnMillis("2026-12-12 12:00:00.999999999", utc))
        assertEquals(base + 1L, parseStartedOnMillis("2026-12-12 12:00:00.001999", utc))
    }

    @Test
    fun parsesIsoSeparatorsAndExplicitTimezoneOffsets() {
        val ist = TimeZone.getTimeZone("Asia/Kolkata")
        val utc = TimeZone.getTimeZone("UTC")

        val expectedUtcMillis = parseStartedOnMillis("2026-12-12 12:00:00.250000", utc)!!
        assertEquals(expectedUtcMillis, parseStartedOnMillis("2026-12-12T12:00:00.250Z", ist))
        assertEquals(expectedUtcMillis, parseStartedOnMillis("2026-12-12T12:00:00.250z", ist))
        assertEquals(expectedUtcMillis, parseStartedOnMillis("2026-12-12T17:30:00.250+05:30", utc))
        assertEquals(expectedUtcMillis, parseStartedOnMillis("2026-12-12 07:00:00.250-0500", utc))
    }

    @Test
    fun returnsZeroOrNullForInvalidTimestampsAndExpiredOrNonPositiveDurations() {
        val utc = TimeZone.getTimeZone("UTC")
        assertNull(parseStartedOnMillis("", utc))
        assertNull(parseStartedOnMillis("not-a-timestamp", utc))
        assertNull(parseStartedOnMillis("2026-02-30 12:00:00.000000", utc))
        assertNull(parseStartedOnMillis("2026-12-12 12:00:00+99:99", utc))
        assertNull(parseStartedOnMillis("2026-12-12 12:00:00.123 trailing", utc))

        val startMillis = parseStartedOnMillis("2026-12-12 12:00:00.000000", utc)!!
        assertEquals(0L, isFutureDatetimeWithMillis("2026-12-12 12:00:00.000000", 0L, startMillis, utc))
        assertEquals(0L, isFutureDatetimeWithMillis("2026-12-12 12:00:00.000000", -1000L, startMillis, utc))
        assertEquals(0L, isFutureDatetimeWithMillis("2026-12-12 12:00:00.000000", 60_000L, startMillis + 60_000L, utc))
        assertEquals(0L, isFutureDatetimeWithMillis("invalid", 60_000L, startMillis, utc))
    }

    @Test
    fun selectLatestTimerWorksWestOfUtcForShortTimers() {
        val newYork = TimeZone.getTimeZone("America/New_York")
        val nowUtc = parseStartedOnMillis("2026-12-12 12:01:00.000000", TimeZone.getTimeZone("UTC"))!!
        val selected = selectLatestTimer(
            candidates = listOf(
                TimerRow(
                    id = 1,
                    timerValue = 300_000L,
                    timerName = "5:00 Timer",
                    startedOn = "2026-12-12 07:00:00.500000",
                    isPaused = 0,
                ),
            ),
            nowMillis = nowUtc,
            timeZone = newYork,
        )
        assertNotNull(selected)
        assertEquals(1, selected!!.first)
        assertEquals(240_500L, selected.second)
        assertEquals("5:00 Timer", selected.third)
    }

    @Test
    fun selectLatestTimerEastOfUtcIgnoresExpiredTimerShadowingActiveTimer() {
        val ist = TimeZone.getTimeZone("Asia/Kolkata")
        val nowUtc = parseStartedOnMillis("2026-12-12 12:01:00.000000", TimeZone.getTimeZone("UTC"))!!
        val selected = selectLatestTimer(
            candidates = listOf(
                TimerRow(
                    id = 1,
                    timerValue = 60_000L,
                    timerName = "Expired 1m Timer",
                    startedOn = "2026-12-12 16:30:00.000000",
                    isPaused = 0,
                ),
                TimerRow(
                    id = 2,
                    timerValue = 600_000L,
                    timerName = "Active 10m Timer",
                    startedOn = "2026-12-12 17:30:00.000000",
                    isPaused = 0,
                ),
            ),
            nowMillis = nowUtc,
            timeZone = ist,
        )
        assertNotNull(selected)
        assertEquals(2, selected!!.first)
        assertEquals(540_000L, selected.second)
        assertEquals("Active 10m Timer", selected.third)
    }

    @Test
    fun selectLatestTimerPicksSoonestActiveTimerAndSkipsPausedOrMalformedRows() {
        val utc = TimeZone.getTimeZone("UTC")
        val now = parseStartedOnMillis("2026-12-12 12:02:00.000000", utc)!!
        val selected = selectLatestTimer(
            candidates = listOf(
                TimerRow(id = 1, timerValue = 60_000L, timerName = "Paused", startedOn = "2026-12-12 12:01:50.000000", isPaused = 1),
                TimerRow(id = 2, timerValue = 60_000L, timerName = "Bad Date", startedOn = "bad-date", isPaused = 0),
                TimerRow(id = 3, timerValue = 300_000L, timerName = "5m Timer", startedOn = "2026-12-12 12:00:00.000000", isPaused = 0),
                TimerRow(id = 4, timerValue = 180_000L, timerName = "3m Timer", startedOn = "2026-12-12 12:00:30.000000", isPaused = 0),
            ),
            nowMillis = now,
            timeZone = utc,
        )
        assertNotNull(selected)
        assertEquals(4, selected!!.first)
        assertEquals(90_000L, selected.second)
        assertEquals("3m Timer", selected.third)

        assertNull(
            selectLatestTimer(
                candidates = listOf(
                    TimerRow(id = 5, timerValue = 60_000L, timerName = "Done", startedOn = "2026-12-12 12:00:00.000000", isPaused = 0),
                ),
                nowMillis = now,
                timeZone = utc,
            ),
        )
    }

    @Test
    fun formatTimerDurationHandlesZeroMinutesHoursAndOver24Hours() {
        assertEquals("00:00", formatTimerDuration(-5_000L))
        assertEquals("00:00", formatTimerDuration(0L))
        assertEquals("00:59", formatTimerDuration(59_999L))
        assertEquals("01:00", formatTimerDuration(60_000L))
        assertEquals("01:01:01", formatTimerDuration(3_661_000L))
        assertEquals("25:01:01", formatTimerDuration(90_061_000L))
    }
}
