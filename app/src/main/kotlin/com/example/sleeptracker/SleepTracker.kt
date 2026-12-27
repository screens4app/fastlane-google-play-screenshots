package com.example.sleeptracker

import android.icu.text.MeasureFormat
import android.icu.util.Measure
import android.icu.util.MeasureUnit
import android.text.format.DateFormat
import androidx.annotation.StringRes
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.safeDrawingPadding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Button
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Surface
import androidx.compose.material3.Switch
import androidx.compose.material3.Text
import androidx.compose.material3.darkColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.platform.LocalConfiguration
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.Density
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import java.time.DayOfWeek
import java.time.LocalDateTime
import java.time.format.DateTimeFormatter
import java.time.format.TextStyle
import java.time.temporal.WeekFields
import java.util.Locale

enum class Screen(@param:StringRes val title: Int) {
    Night(R.string.screen_night),
    Week(R.string.screen_week),
    Score(R.string.screen_score),
    Bedtime(R.string.screen_bedtime),
}

/** The data never changes, so that every run of capture.sh gives the same pictures. */
private val demoDate = LocalDateTime.of(2026, 12, 20, 21, 53)
private val night = listOf(30, 60, 90, 70, 100, 80, 95, 60, 40, 75, 50, 20)
private val week = listOf(70, 80, 65, 90, 75, 100, 95)

private val accent = Color(0xFF6B73FA)
private val background = Color(0xFF0D0F24)
private val muted = Color(0xFFA0A3B8)

@Composable
private fun locale(): Locale = LocalConfiguration.current.locales[0]

/** 452 is "7 hr, 32 min" in the words of the language. */
@Composable
private fun duration(minutes: Int): String {
    val parts = listOf(Measure(minutes / 60, MeasureUnit.HOUR), Measure(minutes % 60, MeasureUnit.MINUTE)).filter { it.number != 0 }
    return MeasureFormat.getInstance(locale(), MeasureFormat.FormatWidth.NARROW).formatMeasures(*parts.toTypedArray())
}

@Composable
private fun demoDate(skeleton: String): String =
    demoDate.format(DateTimeFormatter.ofPattern(DateFormat.getBestDateTimePattern(locale(), skeleton), locale()))

@Composable
fun SleepTracker(screen: Screen) {
    MaterialTheme(darkColorScheme(primary = accent, onPrimary = Color.White, background = background)) {
        Surface(Modifier.fillMaxSize(), color = background, contentColor = Color.White) {
            // The same screens drawn larger on a tablet, where the phone sizes would fill only the top half.
            val display = LocalConfiguration.current
            val zoom = minOf(display.screenWidthDp / 420f, display.screenHeightDp / 780f).coerceIn(1f, 2f)
            val density = LocalDensity.current
            CompositionLocalProvider(LocalDensity provides Density(density.density * zoom, density.fontScale)) {
                Column(
                    Modifier.safeDrawingPadding().verticalScroll(rememberScrollState()).padding(horizontal = 20.dp, vertical = 24.dp),
                    verticalArrangement = Arrangement.spacedBy(16.dp),
                ) {
                    Column {
                        Text(stringResource(screen.title), fontSize = 34.sp, lineHeight = 42.sp, fontWeight = FontWeight.Bold)
                        Text(demoDate("EEEEdMMMM"), color = muted)
                    }
                    when (screen) {
                        Screen.Night -> NightScreen()
                        Screen.Week -> WeekScreen()
                        Screen.Score -> ScoreScreen()
                        Screen.Bedtime -> BedtimeScreen()
                    }
                }
            }
        }
    }
}

@Composable
private fun NightScreen() {
    Card {
        Text(duration(452), fontSize = 44.sp, lineHeight = 52.sp, fontWeight = FontWeight.Bold)
        Bars(night)
    }
    ValueCard(R.string.deep_sleep, duration(98))
    ValueCard(R.string.light_sleep, duration(320))
    ValueCard(R.string.awake, duration(34))
}

@Composable
private fun WeekScreen() {
    Card {
        Text(stringResource(R.string.average), color = muted)
        Text(duration(441), fontSize = 40.sp, lineHeight = 48.sp, fontWeight = FontWeight.Bold)
        val first = WeekFields.of(locale()).firstDayOfWeek
        Bars(week, List(7) { first.plus(it.toLong()) })
    }
    ValueCard(R.string.deep_sleep, duration(102))
    ValueCard(R.string.light_sleep, duration(308))
}

@Composable
private fun ScoreScreen() {
    Card {
        Box(Modifier.fillMaxWidth().padding(vertical = 16.dp), contentAlignment = Alignment.Center) {
            Canvas(Modifier.size(220.dp)) {
                val stroke = Stroke(24.dp.toPx(), cap = StrokeCap.Round)
                drawArc(Color.White.copy(alpha = 0.1f), 0f, 360f, false, style = stroke)
                drawArc(accent, -90f, 360 * 0.86f, false, style = stroke)
            }
            Text("86", fontSize = 64.sp, fontWeight = FontWeight.Bold)
        }
    }
    Card { Text(stringResource(R.string.up_this_week), fontWeight = FontWeight.Bold) }
    ValueCard(R.string.average, duration(441))
}

@Composable
private fun BedtimeScreen() {
    Card {
        val time = if (DateFormat.getBestDateTimePattern(locale(), "jmm").contains('a')) "hmm" else "Hmm"
        Text(demoDate(time), fontSize = 52.sp, lineHeight = 60.sp, fontWeight = FontWeight.Bold)
        Row(verticalAlignment = Alignment.CenterVertically) {
            Text(stringResource(R.string.remind_me), Modifier.weight(1f))
            Switch(checked = true, onCheckedChange = {})
        }
    }
    Card {
        Text(stringResource(R.string.wind_down), fontSize = 22.sp, fontWeight = FontWeight.Bold)
        Button(onClick = {}) { Text(stringResource(R.string.start_now)) }
    }
}

@Composable
private fun Card(content: @Composable ColumnScope.() -> Unit) {
    Column(
        Modifier.fillMaxWidth().clip(RoundedCornerShape(24.dp)).background(Color.White.copy(alpha = 0.08f)).padding(20.dp),
        verticalArrangement = Arrangement.spacedBy(12.dp),
        content = content,
    )
}

@Composable
private fun ValueCard(@StringRes label: Int, value: String) = Card {
    Row {
        Text(stringResource(label), Modifier.weight(1f))
        Text(value, fontWeight = FontWeight.Bold)
    }
}

@Composable
private fun Bars(values: List<Int>, days: List<DayOfWeek> = emptyList()) {
    Row(horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.Bottom) {
        values.forEachIndexed { i, value ->
            Column(Modifier.weight(1f), horizontalAlignment = Alignment.CenterHorizontally) {
                Box(
                    Modifier.fillMaxWidth().height((value * 1.8f).dp).clip(RoundedCornerShape(6.dp))
                        .background(Brush.verticalGradient(listOf(Color(0xFF8D93FF), accent))),
                )
                days.getOrNull(i)?.let { Text(it.getDisplayName(TextStyle.NARROW_STANDALONE, locale()), fontSize = 12.sp, color = muted) }
            }
        }
    }
}

@Preview
@Composable
private fun NightPreview() = SleepTracker(Screen.Night)

@Preview
@Composable
private fun WeekPreview() = SleepTracker(Screen.Week)

@Preview
@Composable
private fun ScorePreview() = SleepTracker(Screen.Score)

@Preview
@Composable
private fun BedtimePreview() = SleepTracker(Screen.Bedtime)
