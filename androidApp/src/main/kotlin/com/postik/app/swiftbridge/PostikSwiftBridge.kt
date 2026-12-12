package com.postik.app.swiftbridge

import android.content.Context
import android.os.Build
import com.postik.app.storage.AndroidSecureTokenStorage
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.flow.SharedFlow
import kotlinx.coroutines.withContext
import org.json.JSONArray
import org.json.JSONObject

/**
 * Callback interface invoked from native Swift via CPostikJNI.
 * Method names and signatures must stay aligned with `postik_jni.c`.
 */
interface PostikStorageCallback {
    fun saveTokens(accessToken: String, refreshToken: String)
    fun getAccessToken(): String?
    fun getRefreshToken(): String?
    fun saveRegistrationToken(token: String)
    fun getRegistrationToken(): String?
    fun clearAllTokens()
    fun onSessionExpired()
}

/**
 * Color token ARGB values deserialized from Swift `PostikDesignTokensSnapshot`.
 */
data class DesignTokensSnapshot(
    val primaryArgb: Long,
    val primaryVariantArgb: Long,
    val backgroundArgb: Long,
    val surfaceArgb: Long,
    val surfaceMutedArgb: Long,
    val surfaceBorderArgb: Long,
    val textPrimaryArgb: Long,
    val textSecondaryArgb: Long,
    val textPlaceholderArgb: Long,
    val onPrimaryArgb: Long,
    val successArgb: Long,
    val errorArgb: Long,
    val primaryGlowArgb: Long
)

/**
 * Mirror of Swift `LoginState` rendered by `LoginScreen`.
 */
data class LoginUiState(
    val phone: String = "",
    val countryCode: String = "+1",
    val isLoading: Boolean = false,
    val errorMessage: String? = null
) {
    val isContinueEnabled: Boolean
        get() {
            val digits = phone.filter { it.isDigit() }
            val codeDigits = countryCode.filter { it.isDigit() }
            val total = codeDigits + digits
            return !isLoading && total.isNotEmpty() && total.first() != '0' && total.length in 8..15
        }
}

/**
 * One-off navigation or error side effects emitted by Swift `LoginStore`.
 */
sealed interface LoginEffect {
    data class NavigateToOtp(val phone: String, val retryInSeconds: Int) : LoginEffect
    data class ShowError(val message: String) : LoginEffect
}

/**
 * Result of a Login event dispatch containing updated state and emitted effects.
 */
data class LoginTransition(val state: LoginUiState, val effects: List<LoginEffect>)

/**
 * Mirror of Swift `OtpState` rendered by `OtpVerificationScreen`.
 */
data class OtpUiState(
    val phone: String,
    val digits: List<String> = List(6) { "" },
    val remainingSeconds: Int = 60,
    val isLoading: Boolean = false,
    val errorMessage: String? = null
) {
    val activeIndex: Int
        get() {
            val idx = digits.indexOfFirst { it.isEmpty() }
            return if (idx == -1) 6 else idx
        }

    val isComplete: Boolean
        get() = digits.joinToString("").length == 6

    val isResendEnabled: Boolean
        get() = remainingSeconds <= 0 && !isLoading
}

/**
 * One-off navigation or error side effects emitted by Swift `OtpStore`.
 */
sealed interface OtpEffect {
    data object NavigateToHome : OtpEffect
    data object NavigateToRegister : OtpEffect
    data object NavigateBackToLogin : OtpEffect
    data class ShowError(val message: String) : OtpEffect
}

/**
 * Initial OTP session ID + state returned by Swift when opening the verification screen.
 */
data class OtpStartResult(val sessionId: String, val state: OtpUiState)

/**
 * Result of an OTP event dispatch containing updated state and emitted effects.
 */
data class OtpTransition(val state: OtpUiState, val effects: List<OtpEffect>)

/**
 * Mirror of Swift `RegisterState` rendered by `RegisterScreen`.
 */
data class RegisterUiState(
    val name: String = "",
    val email: String = "",
    val isLoading: Boolean = false,
    val errorMessage: String? = null
) {
    val isSubmitEnabled: Boolean
        get() = !isLoading && name.trim().length >= 2
}

/**
 * One-off navigation or error side effects emitted by Swift `RegisterStore`.
 */
sealed interface RegisterEffect {
    data class NavigateToHome(val user: UserProfile) : RegisterEffect
    data class ShowError(val message: String) : RegisterEffect
}

/**
 * Result of a Register event dispatch containing updated state and emitted effects.
 */
data class RegisterTransition(val state: RegisterUiState, val effects: List<RegisterEffect>)

/**
 * Authenticated user profile model returned from Swift (`User`).
 */
data class UserProfile(
    val id: String,
    val phone: String,
    val name: String,
    val email: String?
)

/**
 * Result wrapper for fetching the current user profile from Swift `/auth/me`.
 */
data class UserFetchResult(
    val user: UserProfile?,
    val errorMessage: String?
)

/**
 * JNI bridge to the shared Swift 6.3 core (`libPostikAndroidJNI.so`).
 */
object PostikSwiftBridge {
    init {
        System.loadLibrary("PostikAndroidJNI")
    }

    @Volatile
    private var storageInstance: AndroidSecureTokenStorage? = null

    @Volatile
    private var initialized = false

    val sessionExpiredEvents: SharedFlow<Unit>?
        get() = storageInstance?.sessionExpiredEvents

    suspend fun initialize(
        context: Context,
        baseUrl: String = "http://10.0.2.2:8000/api/v1",
        debugLogging: Boolean = true
    ) {
        if (initialized) return
        withContext(Dispatchers.IO) {
            if (!initialized) {
                val storage = AndroidSecureTokenStorage(context)
                storageInstance = storage
                val deviceId = "${Build.MANUFACTURER} ${Build.MODEL}".trim()
                nativeInitialize(baseUrl, deviceId, storage, debugLogging)
                initialized = true
            }
        }
    }

    fun designTokens(): DesignTokensSnapshot {
        val json = JSONObject(nativeDesignTokensJson())
        return DesignTokensSnapshot(
            primaryArgb = json.getLong("primaryArgb"),
            primaryVariantArgb = json.getLong("primaryVariantArgb"),
            backgroundArgb = json.getLong("backgroundArgb"),
            surfaceArgb = json.getLong("surfaceArgb"),
            surfaceMutedArgb = json.getLong("surfaceMutedArgb"),
            surfaceBorderArgb = json.getLong("surfaceBorderArgb"),
            textPrimaryArgb = json.getLong("textPrimaryArgb"),
            textSecondaryArgb = json.getLong("textSecondaryArgb"),
            textPlaceholderArgb = json.getLong("textPlaceholderArgb"),
            onPrimaryArgb = json.getLong("onPrimaryArgb"),
            successArgb = json.getLong("successArgb"),
            errorArgb = json.getLong("errorArgb"),
            primaryGlowArgb = json.getLong("primaryGlowArgb")
        )
    }

    suspend fun determineInitialRoute(): String = withContext(Dispatchers.IO) {
        nativeDetermineInitialRoute()
    }

    suspend fun logout() = withContext(Dispatchers.IO) {
        nativeLogout()
    }

    suspend fun getCurrentUser(): UserFetchResult = withContext(Dispatchers.IO) {
        val obj = JSONObject(nativeGetCurrentUserJson())
        val userObj = obj.optJSONObject("user")
        val user = userObj?.let(::parseUser)
        val error = obj.optString("errorMessage").takeIf { it.isNotEmpty() && !obj.isNull("errorMessage") }
        UserFetchResult(user = user, errorMessage = error)
    }

    suspend fun loginReset(): LoginTransition = withContext(Dispatchers.IO) {
        parseLoginTransition(nativeLoginResetJson())
    }

    suspend fun loginPhoneChanged(phone: String): LoginTransition = dispatchLogin(
        JSONObject().put("phoneChanged", JSONObject().put("_0", phone))
    )

    suspend fun loginCountrySelected(code: String): LoginTransition = dispatchLogin(
        JSONObject().put("countrySelected", JSONObject().put("_0", code))
    )

    suspend fun loginContinueClicked(): LoginTransition = dispatchLogin(
        JSONObject().put("continueClicked", JSONObject())
    )

    suspend fun otpStart(phone: String, retryInSeconds: Int): OtpStartResult = withContext(Dispatchers.IO) {
        val obj = JSONObject(nativeOtpStartJson(phone, retryInSeconds))
        OtpStartResult(
            sessionId = obj.getString("sessionId"),
            state = parseOtpState(obj.getJSONObject("state"))
        )
    }

    suspend fun otpDigitPressed(sessionId: String, digit: String): OtpTransition = dispatchOtp(
        sessionId,
        JSONObject().put("digitPressed", JSONObject().put("_0", digit))
    )

    suspend fun otpBackspacePressed(sessionId: String): OtpTransition = dispatchOtp(
        sessionId,
        JSONObject().put("backspacePressed", JSONObject())
    )

    suspend fun otpVerifyClicked(sessionId: String): OtpTransition = dispatchOtp(
        sessionId,
        JSONObject().put("verifyClicked", JSONObject())
    )

    suspend fun otpResendClicked(sessionId: String): OtpTransition = dispatchOtp(
        sessionId,
        JSONObject().put("resendClicked", JSONObject())
    )

    suspend fun otpEditNumberClicked(sessionId: String): OtpTransition = dispatchOtp(
        sessionId,
        JSONObject().put("editNumberClicked", JSONObject())
    )

    suspend fun otpTick(sessionId: String): OtpUiState = withContext(Dispatchers.IO) {
        val raw = nativeOtpTickJson(sessionId)
        if (raw == "{}") OtpUiState(phone = "") else parseOtpState(JSONObject(raw))
    }

    suspend fun otpDispose(sessionId: String) = withContext(Dispatchers.IO) {
        nativeOtpDispose(sessionId)
    }

    suspend fun registerReset(): RegisterTransition = withContext(Dispatchers.IO) {
        parseRegisterTransition(nativeRegisterResetJson())
    }

    suspend fun registerNameChanged(name: String): RegisterTransition = dispatchRegister(
        JSONObject().put("nameChanged", JSONObject().put("_0", name))
    )

    suspend fun registerEmailChanged(email: String): RegisterTransition = dispatchRegister(
        JSONObject().put("emailChanged", JSONObject().put("_0", email))
    )

    suspend fun registerSubmitClicked(): RegisterTransition = dispatchRegister(
        JSONObject().put("submitClicked", JSONObject())
    )

    private suspend fun dispatchLogin(eventJson: JSONObject): LoginTransition = withContext(Dispatchers.IO) {
        parseLoginTransition(nativeLoginDispatchJson(eventJson.toString()))
    }

    private suspend fun dispatchOtp(sessionId: String, eventJson: JSONObject): OtpTransition = withContext(Dispatchers.IO) {
        parseOtpTransition(nativeOtpDispatchJson(sessionId, eventJson.toString()))
    }

    private suspend fun dispatchRegister(eventJson: JSONObject): RegisterTransition = withContext(Dispatchers.IO) {
        parseRegisterTransition(nativeRegisterDispatchJson(eventJson.toString()))
    }

    private fun parseLoginTransition(raw: String): LoginTransition {
        val obj = JSONObject(raw)
        val stateObj = obj.getJSONObject("state")
        val state = LoginUiState(
            phone = stateObj.getString("phone"),
            countryCode = stateObj.getString("countryCode"),
            isLoading = stateObj.getBoolean("isLoading"),
            errorMessage = stateObj.optString("errorMessage").takeIf { !stateObj.isNull("errorMessage") && it.isNotEmpty() }
        )
        val effects = mutableListOf<LoginEffect>()
        val effectsArr = obj.optJSONArray("effects") ?: JSONArray()
        for (i in 0 until effectsArr.length()) {
            val e = effectsArr.getJSONObject(i)
            when {
                e.has("navigateToOtp") -> {
                    val nav = e.getJSONObject("navigateToOtp")
                    effects.add(LoginEffect.NavigateToOtp(nav.getString("phone"), nav.getInt("retryInSeconds")))
                }
                e.has("showError") -> {
                    val err = e.getJSONObject("showError")
                    effects.add(LoginEffect.ShowError(err.getString("_0")))
                }
            }
        }
        return LoginTransition(state, effects)
    }

    private fun parseOtpState(stateObj: JSONObject): OtpUiState {
        val digitsArr = stateObj.getJSONArray("digits")
        val digits = List(digitsArr.length()) { idx -> digitsArr.getString(idx) }
        return OtpUiState(
            phone = stateObj.getString("phone"),
            digits = digits,
            remainingSeconds = stateObj.getInt("remainingSeconds"),
            isLoading = stateObj.getBoolean("isLoading"),
            errorMessage = stateObj.optString("errorMessage").takeIf { !stateObj.isNull("errorMessage") && it.isNotEmpty() }
        )
    }

    private fun parseOtpTransition(raw: String): OtpTransition {
        val obj = JSONObject(raw)
        val state = parseOtpState(obj.getJSONObject("state"))
        val effects = mutableListOf<OtpEffect>()
        val effectsArr = obj.optJSONArray("effects") ?: JSONArray()
        for (i in 0 until effectsArr.length()) {
            val e = effectsArr.getJSONObject(i)
            when {
                e.has("navigateToHome") -> effects.add(OtpEffect.NavigateToHome)
                e.has("navigateToRegister") -> effects.add(OtpEffect.NavigateToRegister)
                e.has("navigateBackToLogin") -> effects.add(OtpEffect.NavigateBackToLogin)
                e.has("showError") -> effects.add(OtpEffect.ShowError(e.getJSONObject("showError").getString("_0")))
            }
        }
        return OtpTransition(state, effects)
    }

    private fun parseRegisterTransition(raw: String): RegisterTransition {
        val obj = JSONObject(raw)
        val stateObj = obj.getJSONObject("state")
        val state = RegisterUiState(
            name = stateObj.getString("name"),
            email = stateObj.getString("email"),
            isLoading = stateObj.getBoolean("isLoading"),
            errorMessage = stateObj.optString("errorMessage").takeIf { !stateObj.isNull("errorMessage") && it.isNotEmpty() }
        )
        val effects = mutableListOf<RegisterEffect>()
        val effectsArr = obj.optJSONArray("effects") ?: JSONArray()
        for (i in 0 until effectsArr.length()) {
            val e = effectsArr.getJSONObject(i)
            when {
                e.has("navigateToHome") -> {
                    val userObj = e.getJSONObject("navigateToHome").getJSONObject("_0")
                    effects.add(RegisterEffect.NavigateToHome(parseUser(userObj)))
                }
                e.has("showError") -> {
                    effects.add(RegisterEffect.ShowError(e.getJSONObject("showError").getString("_0")))
                }
            }
        }
        return RegisterTransition(state, effects)
    }

    private fun parseUser(obj: JSONObject): UserProfile {
        return UserProfile(
            id = obj.getString("id"),
            phone = obj.getString("phone"),
            name = obj.getString("name"),
            email = obj.optString("email").takeIf { !obj.isNull("email") && it.isNotEmpty() }
        )
    }

    @JvmStatic external fun nativeGreeting(): String
    @JvmStatic external fun nativeRuntimeSummary(): String
    @JvmStatic external fun nativePrimaryColorArgb(): Long
    @JvmStatic external fun nativeDesignTokensJson(): String
    @JvmStatic external fun nativeInitialize(
        baseUrl: String,
        deviceId: String?,
        callback: PostikStorageCallback,
        debugLogging: Boolean
    )
    @JvmStatic external fun nativeDetermineInitialRoute(): String
    @JvmStatic external fun nativeLogout()
    @JvmStatic external fun nativeGetCurrentUserJson(): String
    @JvmStatic external fun nativeLoginResetJson(): String
    @JvmStatic external fun nativeLoginDispatchJson(eventJson: String): String
    @JvmStatic external fun nativeOtpStartJson(phone: String, retryInSeconds: Int): String
    @JvmStatic external fun nativeOtpDispatchJson(sessionId: String, eventJson: String): String
    @JvmStatic external fun nativeOtpTickJson(sessionId: String): String
    @JvmStatic external fun nativeOtpDispose(sessionId: String)
    @JvmStatic external fun nativeRegisterResetJson(): String
    @JvmStatic external fun nativeRegisterDispatchJson(eventJson: String): String
}
