package vn.familyhug.nativeapp.ui

import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.CalendarMonth
import androidx.compose.material.icons.outlined.Check
import androidx.compose.material.icons.outlined.Close
import androidx.compose.material.icons.outlined.Home
import androidx.compose.material.icons.outlined.Notifications
import androidx.compose.material.icons.outlined.NotificationsActive
import androidx.compose.material.icons.outlined.Palette
import androidx.compose.material.icons.outlined.People
import androidx.compose.material.icons.outlined.Person
import androidx.compose.material.icons.outlined.Phone
import androidx.compose.material.icons.outlined.Refresh
import androidx.compose.material.icons.outlined.Schedule
import androidx.compose.material.icons.outlined.SentimentSatisfied
import androidx.compose.material.icons.outlined.Visibility
import androidx.compose.material.icons.outlined.WavingHand
import androidx.compose.ui.graphics.vector.ImageVector

/**
 * Maps the SF Symbol names stored in domain data (and the shell icons) to Material icons.
 * iOS stores the symbol name on `Occurrence`; Android resolves it here so data stays identical.
 */
object SfIcons {
    fun map(name: String): ImageVector = when (name) {
        "hand.wave" -> Icons.Outlined.WavingHand
        "clock" -> Icons.Outlined.Schedule
        "checkmark" -> Icons.Outlined.Check
        "arrow.clockwise" -> Icons.Outlined.Refresh
        "xmark" -> Icons.Outlined.Close
        "phone" -> Icons.Outlined.Phone
        "light.beacon.max" -> Icons.Outlined.NotificationsActive
        "bell" -> Icons.Outlined.Notifications
        "paintpalette" -> Icons.Outlined.Palette
        "house" -> Icons.Outlined.Home
        "calendar" -> Icons.Outlined.CalendarMonth
        "person.2" -> Icons.Outlined.People
        "person" -> Icons.Outlined.Person
        "eye" -> Icons.Outlined.Visibility
        "face.smiling" -> Icons.Outlined.SentimentSatisfied
        else -> Icons.Outlined.WavingHand
    }
}
