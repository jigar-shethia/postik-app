package com.postik.app

import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Surface
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import com.postik.app.swiftbridge.PostikSwiftBridge
import com.postik.app.ui.auth.HomeScreen
import com.postik.app.ui.auth.LoginScreen
import com.postik.app.ui.auth.OtpVerificationScreen
import com.postik.app.ui.auth.RegisterScreen
import com.postik.app.ui.theme.PostikColors
import com.postik.app.ui.theme.PostikTheme
import kotlinx.coroutines.flow.collectLatest

/**
 * Type-safe UI routes for the Android authentication and home flow.
 */
sealed interface AndroidRoute {
    data object Splash : AndroidRoute
    data object Login : AndroidRoute
    data class OtpVerification(val phone: String, val retryInSeconds: Int) : AndroidRoute
    data object Register : AndroidRoute
    data object Home : AndroidRoute
}

/**
 * Single-activity Jetpack Compose host that initializes `PostikSwiftBridge` and renders `PostikAppRoot`.
 */
class MainActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)

        setContent {
            PostikTheme {
                PostikAppRoot(context = applicationContext)
            }
        }
    }
}

@Composable
private fun PostikAppRoot(context: android.content.Context) {
    var route by remember { mutableStateOf<AndroidRoute>(AndroidRoute.Splash) }
    var sessionExpiredBanner by remember { mutableStateOf<String?>(null) }

    LaunchedEffect(Unit) {
        PostikSwiftBridge.initialize(context)
        val initial = PostikSwiftBridge.determineInitialRoute()
        route = if (initial == "home") AndroidRoute.Home else AndroidRoute.Login

        PostikSwiftBridge.sessionExpiredEvents?.collectLatest {
            sessionExpiredBanner = "Your session expired. Please sign in again."
            route = AndroidRoute.Login
        }
    }

    when (val current = route) {
        AndroidRoute.Splash -> {
            Surface(modifier = Modifier.fillMaxSize(), color = PostikColors.palette.background) {
                Box(modifier = Modifier.fillMaxSize(), contentAlignment = Alignment.Center) {
                    CircularProgressIndicator(color = PostikColors.palette.primary)
                }
            }
        }
        AndroidRoute.Login -> {
            LoginScreen(
                sessionExpiredBanner = sessionExpiredBanner,
                onNavigateToOtp = { phone, retryInSeconds ->
                    sessionExpiredBanner = null
                    route = AndroidRoute.OtpVerification(phone, retryInSeconds)
                }
            )
        }
        is AndroidRoute.OtpVerification -> {
            OtpVerificationScreen(
                phone = current.phone,
                retryInSeconds = current.retryInSeconds,
                onNavigateToHome = { route = AndroidRoute.Home },
                onNavigateToRegister = { route = AndroidRoute.Register },
                onNavigateBackToLogin = { route = AndroidRoute.Login }
            )
        }
        AndroidRoute.Register -> {
            RegisterScreen(
                onNavigateToHome = { route = AndroidRoute.Home }
            )
        }
        AndroidRoute.Home -> {
            HomeScreen(
                onLoggedOut = { route = AndroidRoute.Login }
            )
        }
    }
}
