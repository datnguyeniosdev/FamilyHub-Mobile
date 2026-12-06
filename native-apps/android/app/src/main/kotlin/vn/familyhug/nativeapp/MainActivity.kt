package vn.familyhug.nativeapp

import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.material3.windowsizeclass.ExperimentalMaterial3WindowSizeClassApi
import androidx.compose.material3.windowsizeclass.calculateWindowSizeClass
import vn.familyhug.nativeapp.features.shell.FamilyHugApp
import vn.familyhug.nativeapp.ui.FamilyHugTheme

/**
 * Entry point, mirroring `FamilyHugApp.swift`: one window, edge to edge, window size class resolved once per
 * size change and handed to the shell. The theme follows the selected presentation style (Standard/Senior/Kids).
 */
class MainActivity : ComponentActivity() {
    @OptIn(ExperimentalMaterial3WindowSizeClassApi::class)
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        enableEdgeToEdge()
        setContent {
            val windowSize = calculateWindowSizeClass(this)
            FamilyHugTheme(darkTheme = isSystemInDarkTheme()) {
                FamilyHugApp(widthSizeClass = windowSize.widthSizeClass)
            }
        }
    }
}
