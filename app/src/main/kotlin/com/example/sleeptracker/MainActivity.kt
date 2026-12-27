package com.example.sleeptracker

import android.graphics.Color.TRANSPARENT
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.SystemBarStyle
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge

class MainActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        enableEdgeToEdge(SystemBarStyle.dark(TRANSPARENT), SystemBarStyle.dark(TRANSPARENT))
        // capture.sh chooses the screen: am start ... --es screen week
        val name = intent.getStringExtra("screen")
        val screen = Screen.entries.find { it.name.equals(name, ignoreCase = true) } ?: Screen.Night
        setContent { SleepTracker(screen) }
    }
}
