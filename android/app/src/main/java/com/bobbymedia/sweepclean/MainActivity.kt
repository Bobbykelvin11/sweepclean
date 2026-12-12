package com.bobbymedia.sweepclean

import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import com.bobbymedia.sweepclean.ui.SweepCleanApp
import com.bobbymedia.sweepclean.ui.SweepCleanTheme

class MainActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        enableEdgeToEdge()
        setContent {
            SweepCleanTheme {
                SweepCleanApp()
            }
        }
    }
}
