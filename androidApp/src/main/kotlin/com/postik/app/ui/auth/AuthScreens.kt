package com.postik.app.ui.auth

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.postik.app.swiftbridge.LoginEffect
import com.postik.app.swiftbridge.LoginUiState
import com.postik.app.swiftbridge.OtpEffect
import com.postik.app.swiftbridge.OtpUiState
import com.postik.app.swiftbridge.PostikSwiftBridge
import com.postik.app.swiftbridge.RegisterEffect
import com.postik.app.swiftbridge.RegisterUiState
import com.postik.app.swiftbridge.UserProfile
import com.postik.app.ui.components.AppButton
import com.postik.app.ui.components.HeroBadge
import com.postik.app.ui.components.HeroBadgeIcon
import com.postik.app.ui.components.KeypadGrid
import com.postik.app.ui.components.PhoneInputField
import com.postik.app.ui.components.PinCodeInput
import com.postik.app.ui.theme.PostikColors
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch

/**
 * Phone-first Login screen (`3.0 Screen — Login`) forwarding events to Swift `LoginStore` via `PostikSwiftBridge`.
 */
@Composable
fun LoginScreen(
    sessionExpiredBanner: String?,
    onNavigateToOtp: (phone: String, retryInSeconds: Int) -> Unit
) {
    val palette = PostikColors.palette
    val scope = rememberCoroutineScope()
    var state by remember { mutableStateOf(LoginUiState()) }

    LaunchedEffect(Unit) {
        state = PostikSwiftBridge.loginReset().state
    }

    fun handleEffects(effects: List<LoginEffect>) {
        effects.forEach { effect ->
            if (effect is LoginEffect.NavigateToOtp) {
                onNavigateToOtp(effect.phone, effect.retryInSeconds)
            }
        }
    }

    Surface(modifier = Modifier.fillMaxSize(), color = palette.background) {
        Column(
            modifier = Modifier
                .fillMaxSize()
                .padding(horizontal = 24.dp, vertical = 16.dp),
            horizontalAlignment = Alignment.CenterHorizontally
        ) {
            Spacer(modifier = Modifier.weight(0.55f))

            HeroBadge(icon = HeroBadgeIcon.DELIVERY_BIKE)

            Spacer(modifier = Modifier.height(24.dp))

            Text(
                text = "Welcome to Postik",
                fontSize = 26.sp,
                fontWeight = FontWeight.Bold,
                color = palette.textPrimary,
                textAlign = TextAlign.Center
            )
            Spacer(modifier = Modifier.height(8.dp))
            Text(
                text = "Enter your phone number to continue",
                fontSize = 14.sp,
                color = palette.textSecondary,
                textAlign = TextAlign.Center
            )

            if (sessionExpiredBanner != null) {
                Spacer(modifier = Modifier.height(14.dp))
                Text(
                    text = sessionExpiredBanner,
                    fontSize = 13.sp,
                    fontWeight = FontWeight.Medium,
                    color = palette.error,
                    textAlign = TextAlign.Center
                )
            }

            Spacer(modifier = Modifier.height(24.dp))

            PhoneInputField(
                phoneNumber = state.phone,
                onPhoneNumberChange = { phone ->
                    scope.launch {
                        state = PostikSwiftBridge.loginPhoneChanged(phone).state
                    }
                },
                selectedCountryCode = state.countryCode,
                onCountryCodeChange = { code ->
                    scope.launch {
                        state = PostikSwiftBridge.loginCountrySelected(code).state
                    }
                },
                enabled = !state.isLoading,
                isError = state.errorMessage != null,
                onDoneAction = {
                    scope.launch {
                        val t = PostikSwiftBridge.loginContinueClicked()
                        state = t.state
                        handleEffects(t.effects)
                    }
                }
            )

            if (state.errorMessage != null) {
                Spacer(modifier = Modifier.height(10.dp))
                Text(
                    text = state.errorMessage.orEmpty(),
                    fontSize = 13.sp,
                    fontWeight = FontWeight.Medium,
                    color = palette.error,
                    modifier = Modifier.fillMaxWidth()
                )
            }

            Spacer(modifier = Modifier.height(22.dp))

            AppButton(
                text = "Continue →",
                enabled = state.isContinueEnabled,
                isLoading = state.isLoading,
                onClick = {
                    scope.launch {
                        val t = PostikSwiftBridge.loginContinueClicked()
                        state = t.state
                        handleEffects(t.effects)
                    }
                }
            )

            Spacer(modifier = Modifier.weight(1f))

            Text(
                text = "By continuing, you agree to our Terms of Service & Privacy Policy",
                fontSize = 11.sp,
                color = palette.textSecondary,
                textAlign = TextAlign.Center,
                modifier = Modifier.padding(bottom = 8.dp)
            )
        }
    }
}

/**
 * 6-digit OTP Verification screen (`3.0b Screen — OTP Verification`) driving the 1s timer and keypad via Swift `OtpStore`.
 */
@Composable
fun OtpVerificationScreen(
    phone: String,
    retryInSeconds: Int,
    onNavigateToHome: () -> Unit,
    onNavigateToRegister: () -> Unit,
    onNavigateBackToLogin: () -> Unit
) {
    val palette = PostikColors.palette
    val scope = rememberCoroutineScope()
    var sessionId by remember { mutableStateOf<String?>(null) }
    var state by remember { mutableStateOf(OtpUiState(phone = phone, remainingSeconds = retryInSeconds)) }

    LaunchedEffect(phone, retryInSeconds) {
        val started = PostikSwiftBridge.otpStart(phone, retryInSeconds)
        sessionId = started.sessionId
        state = started.state
    }

    LaunchedEffect(sessionId) {
        val activeId = sessionId ?: return@LaunchedEffect
        while (true) {
            delay(1000L)
            state = PostikSwiftBridge.otpTick(activeId)
        }
    }

    DisposableEffect(sessionId) {
        val activeId = sessionId
        onDispose {
            if (activeId != null) {
                scope.launch { PostikSwiftBridge.otpDispose(activeId) }
            }
        }
    }

    fun handleEffects(effects: List<OtpEffect>) {
        effects.forEach { effect ->
            when (effect) {
                OtpEffect.NavigateToHome -> onNavigateToHome()
                OtpEffect.NavigateToRegister -> onNavigateToRegister()
                OtpEffect.NavigateBackToLogin -> onNavigateBackToLogin()
                is OtpEffect.ShowError -> Unit
            }
        }
    }

    Surface(modifier = Modifier.fillMaxSize(), color = palette.background) {
        Column(
            modifier = Modifier
                .fillMaxSize()
                .padding(horizontal = 20.dp, vertical = 14.dp),
            horizontalAlignment = Alignment.CenterHorizontally
        ) {
            Row(
                modifier = Modifier.fillMaxWidth(),
                verticalAlignment = Alignment.CenterVertically
            ) {
                Box(
                    modifier = Modifier
                        .size(40.dp)
                        .shadow(elevation = 4.dp, shape = CircleShape, clip = false)
                        .clip(CircleShape)
                        .background(palette.surface)
                        .clickable {
                            val id = sessionId ?: return@clickable
                            scope.launch {
                                val t = PostikSwiftBridge.otpEditNumberClicked(id)
                                state = t.state
                                handleEffects(t.effects)
                            }
                        },
                    contentAlignment = Alignment.Center
                ) {
                    Text(text = "←", color = palette.textPrimary, fontSize = 18.sp, fontWeight = FontWeight.SemiBold)
                }
                Text(
                    text = "Verification",
                    fontSize = 17.sp,
                    fontWeight = FontWeight.Bold,
                    color = palette.textPrimary,
                    modifier = Modifier.weight(1f),
                    textAlign = TextAlign.Center
                )
                Spacer(modifier = Modifier.width(40.dp))
            }

            Spacer(modifier = Modifier.height(14.dp))

            HeroBadge(icon = HeroBadgeIcon.LOCK, size = 84.dp)

            Spacer(modifier = Modifier.height(14.dp))

            Text(
                text = "Enter Verification Code",
                fontSize = 22.sp,
                fontWeight = FontWeight.Bold,
                color = palette.textPrimary
            )
            Spacer(modifier = Modifier.height(6.dp))
            Text(
                text = "We have sent a 6-digit code to\n${state.phone}",
                fontSize = 13.sp,
                color = palette.textSecondary,
                textAlign = TextAlign.Center
            )
            Spacer(modifier = Modifier.height(6.dp))
            Text(
                text = "Edit number",
                fontSize = 13.sp,
                fontWeight = FontWeight.SemiBold,
                color = palette.primary,
                modifier = Modifier.clickable {
                    val id = sessionId ?: return@clickable
                    scope.launch {
                        val t = PostikSwiftBridge.otpEditNumberClicked(id)
                        state = t.state
                        handleEffects(t.effects)
                    }
                }
            )

            Spacer(modifier = Modifier.height(16.dp))

            PinCodeInput(
                digits = state.digits,
                activeIndex = state.activeIndex,
                isError = state.errorMessage != null
            )

            if (state.errorMessage != null) {
                Spacer(modifier = Modifier.height(10.dp))
                Text(
                    text = state.errorMessage.orEmpty(),
                    fontSize = 13.sp,
                    fontWeight = FontWeight.Medium,
                    color = palette.error,
                    textAlign = TextAlign.Center
                )
            }

            Spacer(modifier = Modifier.height(14.dp))

            Row(verticalAlignment = Alignment.CenterVertically) {
                Text(
                    text = "Didn't receive the code? ",
                    fontSize = 12.sp,
                    color = palette.textSecondary
                )
                if (state.isResendEnabled) {
                    Text(
                        text = "Resend code",
                        fontSize = 12.sp,
                        fontWeight = FontWeight.SemiBold,
                        color = palette.primary,
                        modifier = Modifier.clickable {
                            val id = sessionId ?: return@clickable
                            scope.launch {
                                val t = PostikSwiftBridge.otpResendClicked(id)
                                state = t.state
                                handleEffects(t.effects)
                            }
                        }
                    )
                } else {
                    val secondsFormatted = state.remainingSeconds.toString().padStart(2, '0')
                    Text(
                        text = "Resend in 00:$secondsFormatted",
                        fontSize = 12.sp,
                        color = palette.textSecondary
                    )
                }
            }

            Spacer(modifier = Modifier.height(16.dp))

            AppButton(
                text = "Verify & Continue →",
                enabled = state.isComplete,
                isLoading = state.isLoading,
                onClick = {
                    val id = sessionId ?: return@AppButton
                    scope.launch {
                        val t = PostikSwiftBridge.otpVerifyClicked(id)
                        state = t.state
                        handleEffects(t.effects)
                    }
                }
            )

            Spacer(modifier = Modifier.weight(1f))

            KeypadGrid(
                onDigitClick = { digit ->
                    val id = sessionId ?: return@KeypadGrid
                    scope.launch {
                        val t = PostikSwiftBridge.otpDigitPressed(id, digit)
                        state = t.state
                        handleEffects(t.effects)
                    }
                },
                onBackspaceClick = {
                    val id = sessionId ?: return@KeypadGrid
                    scope.launch {
                        val t = PostikSwiftBridge.otpBackspacePressed(id)
                        state = t.state
                        handleEffects(t.effects)
                    }
                }
            )
        }
    }
}

/**
 * New-user profile onboarding screen collecting full name and optional email via Swift `RegisterStore`.
 */
@Composable
fun RegisterScreen(
    onNavigateToHome: () -> Unit
) {
    val palette = PostikColors.palette
    val scope = rememberCoroutineScope()
    var state by remember { mutableStateOf(RegisterUiState()) }

    LaunchedEffect(Unit) {
        state = PostikSwiftBridge.registerReset().state
    }

    Surface(modifier = Modifier.fillMaxSize(), color = palette.background) {
        Column(
            modifier = Modifier
                .fillMaxSize()
                .padding(24.dp),
            verticalArrangement = Arrangement.Top
        ) {
            Spacer(modifier = Modifier.height(24.dp))
            Text(
                text = "Complete Your Profile",
                fontSize = 26.sp,
                fontWeight = FontWeight.Bold,
                color = palette.textPrimary
            )
            Spacer(modifier = Modifier.height(8.dp))
            Text(
                text = "Tell us your name so riders know who to deliver to.",
                fontSize = 14.sp,
                color = palette.textSecondary
            )

            Spacer(modifier = Modifier.height(24.dp))

            PostikInputBox(
                value = state.name,
                placeholder = "Full name",
                onValueChange = { name ->
                    scope.launch { state = PostikSwiftBridge.registerNameChanged(name).state }
                }
            )

            Spacer(modifier = Modifier.height(14.dp))

            PostikInputBox(
                value = state.email,
                placeholder = "Email (optional)",
                onValueChange = { email ->
                    scope.launch { state = PostikSwiftBridge.registerEmailChanged(email).state }
                }
            )

            if (state.errorMessage != null) {
                Spacer(modifier = Modifier.height(10.dp))
                Text(
                    text = state.errorMessage.orEmpty(),
                    fontSize = 13.sp,
                    fontWeight = FontWeight.Medium,
                    color = palette.error
                )
            }

            Spacer(modifier = Modifier.height(24.dp))

            AppButton(
                text = "Complete Setup →",
                enabled = state.isSubmitEnabled,
                isLoading = state.isLoading,
                onClick = {
                    scope.launch {
                        val t = PostikSwiftBridge.registerSubmitClicked()
                        state = t.state
                        if (t.effects.any { it is RegisterEffect.NavigateToHome }) {
                            onNavigateToHome()
                        }
                    }
                }
            )
        }
    }
}

@Composable
private fun PostikInputBox(
    value: String,
    placeholder: String,
    onValueChange: (String) -> Unit
) {
    val palette = PostikColors.palette
    Box(
        modifier = Modifier
            .fillMaxWidth()
            .height(56.dp)
            .shadow(elevation = 4.dp, shape = RoundedCornerShape(16.dp), clip = false)
            .background(palette.surface, RoundedCornerShape(16.dp))
            .border(0.8.dp, palette.surfaceBorder.copy(alpha = 0.7f), RoundedCornerShape(16.dp))
            .padding(horizontal = 16.dp),
        contentAlignment = Alignment.CenterStart
    ) {
        BasicTextField(
            value = value,
            onValueChange = onValueChange,
            singleLine = true,
            modifier = Modifier.fillMaxWidth(),
            textStyle = TextStyle(color = palette.textPrimary, fontSize = 16.sp),
            cursorBrush = SolidColor(palette.primary),
            decorationBox = { inner ->
                if (value.isEmpty()) {
                    Text(text = placeholder, color = palette.textPlaceholder, fontSize = 16.sp)
                }
                inner()
            }
        )
    }
}

/**
 * Authenticated landing screen loading the current user profile from Swift `/auth/me` and exposing Sign Out.
 */
@Composable
fun HomeScreen(
    onLoggedOut: () -> Unit
) {
    val palette = PostikColors.palette
    val scope = rememberCoroutineScope()
    var user by remember { mutableStateOf<UserProfile?>(null) }
    var errorMessage by remember { mutableStateOf<String?>(null) }

    LaunchedEffect(Unit) {
        val res = PostikSwiftBridge.getCurrentUser()
        user = res.user
        errorMessage = res.errorMessage
    }

    Surface(modifier = Modifier.fillMaxSize(), color = palette.background) {
        Column(
            modifier = Modifier
                .fillMaxSize()
                .padding(24.dp),
            verticalArrangement = Arrangement.Center,
            horizontalAlignment = Alignment.CenterHorizontally
        ) {
            HeroBadge(size = 88.dp, tintColor = palette.primary)

            Spacer(modifier = Modifier.height(16.dp))

            when {
                user != null -> {
                    Text(
                        text = "Welcome, ${user!!.name}",
                        fontSize = 24.sp,
                        fontWeight = FontWeight.Bold,
                        color = palette.textPrimary
                    )
                    Spacer(modifier = Modifier.height(6.dp))
                    Text(
                        text = user!!.phone,
                        fontSize = 15.sp,
                        color = palette.textSecondary
                    )
                }
                errorMessage != null -> {
                    Text(
                        text = errorMessage.orEmpty(),
                        fontSize = 14.sp,
                        color = palette.error,
                        textAlign = TextAlign.Center
                    )
                }
                else -> {
                    CircularProgressIndicator(color = palette.primary)
                }
            }

            Spacer(modifier = Modifier.height(24.dp))

            AppButton(
                text = "Sign Out",
                onClick = {
                    scope.launch {
                        PostikSwiftBridge.logout()
                        onLoggedOut()
                    }
                }
            )
        }
    }
}
