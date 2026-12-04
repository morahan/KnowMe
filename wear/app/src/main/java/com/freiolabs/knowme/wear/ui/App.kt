package com.freiolabs.knowme.wear.ui

import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.wear.compose.material3.AppScaffold
import androidx.wear.compose.material3.ColorScheme
import androidx.wear.compose.material3.MaterialTheme
import androidx.wear.compose.navigation.SwipeDismissableNavHost
import androidx.wear.compose.navigation.composable
import androidx.wear.compose.navigation.currentBackStackEntryAsState
import androidx.wear.compose.navigation.rememberSwipeDismissableNavController
import com.freiolabs.knowme.wear.AppModel
import com.freiolabs.knowme.wear.generated.Brand

private object Routes {
    const val HOME = "home"
    const val LOG = "log"
    const val IN_IT = "inIt"
    const val SUPPORT = "support"
    const val LINK = "link"
}

// The brand, for the parts the system draws: the clock and the scroll bar.
private val colors = ColorScheme(
    primary = Brand.accent,
    onPrimary = Brand.onAccent,
    background = Brand.bg,
    onBackground = Brand.text,
    surfaceContainer = Brand.surface,
    onSurface = Brand.text,
    onSurfaceVariant = Brand.muted,
    outline = Brand.border,
)

/** Every screen sits in a swipe-to-dismiss host: a swipe from the left edge goes back. */
@Composable
fun App(model: AppModel) {
    MaterialTheme(colorScheme = colors) {
        AppScaffold {
            val nav = rememberSwipeDismissableNavController()
            // A second tap on the same row must not stack the screen twice.
            fun open(route: String) = nav.navigate(route) { launchSingleTop = true }
            // Only the screen on top may close itself, so a late timer cannot close the one beneath it.
            fun close(route: String) {
                if (nav.currentDestination?.route == route) nav.popBackStack()
            }
            SwipeDismissableNavHost(navController = nav, startDestination = Routes.HOME) {
                composable(Routes.HOME) {
                    if (model.screen.habits.isEmpty()) {
                        SetupScreen(model, onSupport = { open(Routes.SUPPORT) })
                    } else {
                        TodayScreen(
                            model,
                            onInIt = { open(Routes.IN_IT) },
                            onLog = { open(Routes.LOG) },
                            onSupport = { open(Routes.SUPPORT) },
                            onLink = { model.askToLink() },
                        )
                    }
                }
                composable(Routes.LOG) { LogScreen(model, onDone = { close(Routes.LOG) }) }
                composable(Routes.IN_IT) {
                    InItScreen(
                        model,
                        // The person left the screen. If the system took it away instead, the session waits.
                        left = { nav.currentDestination?.route != Routes.IN_IT },
                        onDone = { close(Routes.IN_IT) },
                    )
                }
                composable(Routes.SUPPORT) { SupportScreen() }
                composable(Routes.LINK) {
                    LinkScreen(model, left = { nav.currentDestination?.route != Routes.LINK })
                }
            }
            // The question opens when the model asks, and closes when it has its answer.
            // It waits for Today: it never comes up over a breath or a half-made log.
            val showing = nav.currentBackStackEntryAsState().value?.destination?.route
            LaunchedEffect(model.askingToLink, showing) {
                if (!model.askingToLink) close(Routes.LINK) else if (showing == Routes.HOME) open(Routes.LINK)
            }
            // A session cut short by the system picks up where its clock says it is.
            LaunchedEffect(Unit) { if (model.session != null) nav.navigate(Routes.IN_IT) { launchSingleTop = true } }
        }
    }
}
