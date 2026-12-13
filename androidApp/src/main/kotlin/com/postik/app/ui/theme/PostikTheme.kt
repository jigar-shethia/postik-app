package com.postik.app.ui.theme

import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Shapes
import androidx.compose.material3.Typography
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.postik.app.swiftbridge.DesignTokensSnapshot
import com.postik.app.swiftbridge.PostikSwiftBridge

/**
 * Compose color palette populated dynamically from the shared Swift `PostikDesignSystem` tokens.
 */
class PostikPalette(tokens: DesignTokensSnapshot) {
    val primary = Color(tokens.primaryArgb)
    val primaryVariant = Color(tokens.primaryVariantArgb)
    val background = Color(tokens.backgroundArgb)
    val surface = Color(tokens.surfaceArgb)
    val surfaceMuted = Color(tokens.surfaceMutedArgb)
    val surfaceBorder = Color(tokens.surfaceBorderArgb)
    val textPrimary = Color(tokens.textPrimaryArgb)
    val textSecondary = Color(tokens.textSecondaryArgb)
    val textPlaceholder = Color(tokens.textPlaceholderArgb)
    val onPrimary = Color(tokens.onPrimaryArgb)
    val success = Color(tokens.successArgb)
    val error = Color(tokens.errorArgb)
    val primaryGlow = Color(tokens.primaryGlowArgb)
}

/**
 * Lazily caches the color palette fetched over JNI from Swift.
 */
object PostikColors {
    val palette: PostikPalette by lazy {
        PostikPalette(PostikSwiftBridge.designTokens())
    }
}

val PostikShapes = Shapes(
    small = RoundedCornerShape(10.dp),
    medium = RoundedCornerShape(16.dp),
    large = RoundedCornerShape(24.dp)
)

@Composable
fun PostikTheme(content: @Composable () -> Unit) {
    val palette = remember { PostikColors.palette }
    val colorScheme = remember(palette) {
        lightColorScheme(
            primary = palette.primary,
            onPrimary = palette.onPrimary,
            primaryContainer = palette.primaryGlow,
            onPrimaryContainer = palette.primary,
            secondary = palette.primaryVariant,
            onSecondary = palette.onPrimary,
            background = palette.background,
            onBackground = palette.textPrimary,
            surface = palette.surface,
            onSurface = palette.textPrimary,
            surfaceVariant = palette.surfaceMuted,
            onSurfaceVariant = palette.textSecondary,
            outline = palette.surfaceBorder,
            error = palette.error,
            onError = palette.onPrimary
        )
    }

    val typography = remember(palette) {
        Typography(
            headlineLarge = TextStyle(
                fontFamily = FontFamily.Default,
                fontWeight = FontWeight.Bold,
                fontSize = 26.sp,
                lineHeight = 32.sp,
                color = palette.textPrimary
            ),
            headlineMedium = TextStyle(
                fontFamily = FontFamily.Default,
                fontWeight = FontWeight.Bold,
                fontSize = 22.sp,
                lineHeight = 28.sp,
                color = palette.textPrimary
            ),
            titleLarge = TextStyle(
                fontFamily = FontFamily.Default,
                fontWeight = FontWeight.Bold,
                fontSize = 17.sp,
                lineHeight = 22.sp,
                color = palette.textPrimary
            ),
            bodyLarge = TextStyle(
                fontFamily = FontFamily.Default,
                fontWeight = FontWeight.Normal,
                fontSize = 16.sp,
                lineHeight = 22.sp,
                color = palette.textPrimary
            ),
            bodyMedium = TextStyle(
                fontFamily = FontFamily.Default,
                fontWeight = FontWeight.Normal,
                fontSize = 14.sp,
                lineHeight = 20.sp,
                color = palette.textSecondary
            )
        )
    }

    MaterialTheme(
        colorScheme = colorScheme,
        typography = typography,
        shapes = PostikShapes,
        content = content
    )
}
