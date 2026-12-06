package vn.familyhug.nativeapp.features.shell

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.material.icons.Icons
import androidx.compose.material3.Icon
import androidx.compose.material3.NavigationBar
import androidx.compose.material3.NavigationBarItem
import androidx.compose.material3.NavigationRail
import androidx.compose.material3.NavigationRailItem
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.windowsizeclass.WindowWidthSizeClass
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalConfiguration
import androidx.navigation.NavGraph.Companion.findStartDestination
import androidx.navigation.NavHostController
import androidx.navigation.compose.NavHost
import androidx.navigation.compose.composable
import androidx.navigation.compose.currentBackStackEntryAsState
import androidx.navigation.compose.rememberNavController
import androidx.navigation.navDeepLink
import vn.familyhug.nativeapp.core.InMemoryCheckInRepository
import vn.familyhug.nativeapp.core.Loc
import vn.familyhug.nativeapp.core.rememberFoldInfo
import vn.familyhug.nativeapp.features.checkin.FocusedCheckInScreen
import vn.familyhug.nativeapp.features.home.HomeScreen
import vn.familyhug.nativeapp.ui.LocalPalette
import vn.familyhug.nativeapp.ui.SfIcons

/** Tab roots, mirroring the iOS Shell: Home, Routines, Family, History, Settings (ADR 0007). */
private enum class AppTab(val route: String, val labelKey: String, val iconKey: String) {
    HOME("home", "nav_home", "house"),
    SCHEDULES("schedules", "routines", "calendar"),
    FAMILY("family", "family", "person.2"),
    HISTORY("history", "history", "clock"),
    SETTINGS("settings", "settings_title", "person"),
}

/**
 * Adaptive shell per ADR 0007: bottom tab bar on compact windows, a left rail on wider windows (labels from
 * 1100dp). A separating fold is cut out of the layout — panes never cross it, so it falls back to the safe
 * single-pane form. The nav controller and ViewModels live above the layout: switching never recreates state
 * (spec §3, state continuity).
 */
@Composable
fun FamilyHugApp(widthSizeClass: WindowWidthSizeClass, repo: InMemoryCheckInRepository? = null) {
    val p = LocalPalette.current
    val actualRepo = repo ?: remember { InMemoryCheckInRepository() }
    val nav = rememberNavController()
    val backStackEntry by nav.currentBackStackEntryAsState()
    val currentRoute = backStackEntry?.destination?.route
    val fold = rememberFoldInfo()
    val compact = widthSizeClass == WindowWidthSizeClass.Compact || fold.separating
    val inTabs = AppTab.entries.any { it.route == currentRoute }

    val navHost: @Composable (Modifier) -> Unit = { modifier ->
        NavHost(navController = nav, startDestination = AppTab.HOME.route, modifier = modifier) {
            composable(AppTab.HOME.route) {
                HomeScreen(
                    repo = actualRepo,
                    onOpenModeSettings = { nav.navigate("modeSettings") },
                    onOpenInbox = { nav.navigate("inbox") },
                )
            }
            composable("inbox") { PendingPortScreen("I01 · Thông báo") }
            composable("modeSettings") { ModeSettingsScreen() }
            composable(AppTab.SCHEDULES.route) { PendingPortScreen("H01 · Lịch") }
            composable(AppTab.FAMILY.route) { PendingPortScreen("G01 · Gia đình") }
            composable(AppTab.HISTORY.route) { PendingPortScreen("K01 · Lịch sử") }
            composable(AppTab.SETTINGS.route) { PendingPortScreen("L01 · Cài đặt") }
            composable(
                route = "checkin/{id}",
                deepLinks = listOf(navDeepLink { uriPattern = "familyhug://checkin/{id}" }),
            ) { entry ->
                val id = entry.arguments?.getString("id") ?: "oc-demo"
                // Entry from outside only; never linked from Home (rules R1).
                FocusedCheckInScreen(id = id, repo = actualRepo)
            }
        }
    }

    when {
        // F01: exactly one CTA, back only. No tabs, no SOS, no second CTA.
        currentRoute?.startsWith("checkin/") == true -> {
            Surface(Modifier.fillMaxSize(), color = p.page) { navHost(Modifier.fillMaxSize()) }
        }
        compact -> {
            Scaffold(
                containerColor = p.page,
                bottomBar = {
                    if (inTabs) {
                        NavigationBar(containerColor = p.surface, contentColor = p.ink) {
                            AppTab.entries.forEach { tab ->
                                NavigationBarItem(
                                    selected = currentRoute == tab.route,
                                    onClick = { nav.navigateTab(tab.route) },
                                    icon = { Icon(SfIcons.map(tab.iconKey), contentDescription = null) },
                                    label = { Text(Loc.tr(tab.labelKey)) },
                                )
                            }
                        }
                    }
                },
            ) { padding ->
                navHost(Modifier.fillMaxSize().padding(padding))
            }
        }
        else -> {
            val withLabels = LocalConfiguration.current.screenWidthDp >= 1100 // ADR 0007: labels from 1100
            Row(Modifier.fillMaxSize().background(p.page)) {
                if (inTabs) {
                    NavigationRail(containerColor = p.surface, contentColor = p.ink) {
                        AppTab.entries.forEach { tab ->
                            NavigationRailItem(
                                selected = currentRoute == tab.route,
                                onClick = { nav.navigateTab(tab.route) },
                                icon = { Icon(SfIcons.map(tab.iconKey), contentDescription = null) },
                                label = if (withLabels) {
                                    { Text(Loc.tr(tab.labelKey)) }
                                } else {
                                    null
                                },
                            )
                        }
                    }
                }
                Box(Modifier.weight(1f)) { navHost(Modifier.fillMaxSize()) }
            }
        }
    }
}

/** One shared tab stack with saved state, so switching tabs keeps each tab's history (iOS `Router`). */
private fun NavHostController.navigateTab(route: String) {
    navigate(route) {
        popUpTo(graph.findStartDestination().id) { saveState = true }
        launchSingleTop = true
        restoreState = true
    }
}
