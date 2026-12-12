package com.postik.app.ui.components

import androidx.compose.animation.core.RepeatMode
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.tween
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.postik.app.ui.theme.PostikColors

/**
 * Vector icon variants displayed inside `HeroBadge` on Login and OTP screens.
 */
enum class HeroBadgeIcon {
    DELIVERY_BIKE,
    LOCK
}

/**
 * Circular soft mint badge with subtle shadow used at the top of auth screens.
 */
@Composable
fun HeroBadge(
    modifier: Modifier = Modifier,
    icon: HeroBadgeIcon = HeroBadgeIcon.DELIVERY_BIKE,
    size: Dp = 96.dp,
    tintColor: Color = PostikColors.palette.primary,
    fillColor: Color = PostikColors.palette.primaryGlow
) {
    Box(
        modifier = modifier
            .size(size)
            .shadow(elevation = 8.dp, shape = CircleShape, clip = false)
            .clip(CircleShape)
            .background(fillColor),
        contentAlignment = Alignment.Center
    ) {
        when (icon) {
            HeroBadgeIcon.DELIVERY_BIKE -> {
                Canvas(modifier = Modifier.size(size * 0.34f)) {
                    val w = this.size.width
                    val h = this.size.height
                    val strokeWidth = 2.dp.toPx()

                    val wheelRadius = w * 0.19f
                    val rearWheelCenter = Offset(wheelRadius + 1.dp.toPx(), h - wheelRadius - 1.dp.toPx())
                    val frontWheelCenter = Offset(w - wheelRadius - 1.dp.toPx(), h - wheelRadius - 1.dp.toPx())

                    drawCircle(tintColor, radius = wheelRadius, center = rearWheelCenter, style = Stroke(strokeWidth))
                    drawCircle(tintColor, radius = wheelRadius, center = frontWheelCenter, style = Stroke(strokeWidth))

                    val bottomBracket = Offset(w * 0.45f, h - wheelRadius - 2.dp.toPx())
                    val seatPost = Offset(w * 0.38f, h * 0.35f)
                    val headTube = Offset(w * 0.70f, h * 0.32f)

                    drawLine(tintColor, rearWheelCenter, bottomBracket, strokeWidth, StrokeCap.Round)
                    drawLine(tintColor, rearWheelCenter, seatPost, strokeWidth, StrokeCap.Round)
                    drawLine(tintColor, bottomBracket, seatPost, strokeWidth, StrokeCap.Round)
                    drawLine(tintColor, bottomBracket, headTube, strokeWidth, StrokeCap.Round)
                    drawLine(tintColor, seatPost, headTube, strokeWidth, StrokeCap.Round)
                    drawLine(tintColor, headTube, frontWheelCenter, strokeWidth, StrokeCap.Round)

                    val handlebarTop = Offset(w * 0.65f, h * 0.16f)
                    drawLine(tintColor, headTube, handlebarTop, strokeWidth, StrokeCap.Round)
                    drawLine(tintColor, handlebarTop, Offset(w * 0.58f, h * 0.22f), strokeWidth, StrokeCap.Round)
                }
            }
            HeroBadgeIcon.LOCK -> {
                Canvas(modifier = Modifier.size(size * 0.30f)) {
                    val w = this.size.width
                    val h = this.size.height
                    val strokeWidth = 2.dp.toPx()
                    drawArc(
                        color = tintColor,
                        startAngle = 180f,
                        sweepAngle = 180f,
                        useCenter = false,
                        topLeft = Offset(w * 0.26f, h * 0.08f),
                        size = Size(w * 0.48f, h * 0.44f),
                        style = Stroke(width = strokeWidth, cap = StrokeCap.Round)
                    )
                    drawRoundRect(
                        color = tintColor,
                        topLeft = Offset(w * 0.14f, h * 0.40f),
                        size = Size(w * 0.72f, h * 0.50f),
                        cornerRadius = CornerRadius(4.dp.toPx(), 4.dp.toPx()),
                        style = Stroke(width = strokeWidth)
                    )
                }
            }
        }
    }
}

/**
 * Pill-shaped forest green primary CTA button supporting disabled and loading spinner states.
 */
@Composable
fun AppButton(
    text: String,
    onClick: () -> Unit,
    modifier: Modifier = Modifier,
    enabled: Boolean = true,
    isLoading: Boolean = false,
    height: Dp = 54.dp
) {
    val palette = PostikColors.palette
    val isActive = enabled && !isLoading
    Button(
        onClick = { if (isActive) onClick() },
        modifier = modifier
            .fillMaxWidth()
            .height(height)
            .shadow(
                elevation = if (isActive) 8.dp else 0.dp,
                shape = RoundedCornerShape(28.dp),
                clip = false
            ),
        enabled = isActive,
        shape = RoundedCornerShape(28.dp),
        colors = ButtonDefaults.buttonColors(
            containerColor = palette.primary,
            contentColor = palette.onPrimary,
            disabledContainerColor = palette.primary.copy(alpha = 0.45f),
            disabledContentColor = palette.onPrimary.copy(alpha = 0.7f)
        ),
        elevation = ButtonDefaults.buttonElevation(defaultElevation = 0.dp, pressedElevation = 0.dp)
    ) {
        if (isLoading) {
            CircularProgressIndicator(
                modifier = Modifier.size(22.dp),
                color = palette.onPrimary,
                strokeWidth = 2.5.dp
            )
        } else {
            Text(
                text = text,
                fontSize = 16.sp,
                fontWeight = FontWeight.SemiBold,
                color = palette.onPrimary
            )
        }
    }
}

/**
 * Elevated white rounded card containing the country code dropdown, divider, and numeric phone field.
 */
@Composable
fun PhoneInputField(
    phoneNumber: String,
    onPhoneNumberChange: (String) -> Unit,
    selectedCountryCode: String = "+1",
    onCountryCodeChange: (String) -> Unit = {},
    availableCountryCodes: List<String> = listOf("+1", "+91", "+44", "+61", "+81"),
    placeholderText: String = "Enter mobile number",
    modifier: Modifier = Modifier,
    enabled: Boolean = true,
    isError: Boolean = false,
    onDoneAction: () -> Unit = {}
) {
    val palette = PostikColors.palette
    var expanded by remember { mutableStateOf(false) }
    val borderColor = if (isError) palette.error else palette.surfaceBorder.copy(alpha = 0.7f)

    Box(
        modifier = modifier
            .fillMaxWidth()
            .height(56.dp)
            .shadow(elevation = 4.dp, shape = RoundedCornerShape(16.dp), clip = false)
            .background(palette.surface, RoundedCornerShape(16.dp))
            .border(if (isError) 1.5.dp else 0.8.dp, borderColor, RoundedCornerShape(16.dp))
            .padding(horizontal = 16.dp),
        contentAlignment = Alignment.CenterStart
    ) {
        Row(
            modifier = Modifier.fillMaxWidth(),
            verticalAlignment = Alignment.CenterVertically
        ) {
            Box {
                Row(
                    modifier = Modifier
                        .clickable(enabled = enabled) { expanded = true }
                        .padding(vertical = 8.dp, horizontal = 4.dp),
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Text(
                        text = selectedCountryCode,
                        color = palette.textPrimary,
                        fontSize = 16.sp,
                        fontWeight = FontWeight.SemiBold
                    )
                    Spacer(modifier = Modifier.width(4.dp))
                    Text(
                        text = "▼",
                        color = palette.textPrimary,
                        fontSize = 10.sp
                    )
                }

                DropdownMenu(
                    expanded = expanded,
                    onDismissRequest = { expanded = false },
                    modifier = Modifier.background(palette.surface)
                ) {
                    availableCountryCodes.forEach { code ->
                        DropdownMenuItem(
                            text = {
                                Text(text = code, color = palette.textPrimary, fontSize = 15.sp)
                            },
                            onClick = {
                                onCountryCodeChange(code)
                                expanded = false
                            }
                        )
                    }
                }
            }

            Spacer(modifier = Modifier.width(8.dp))
            Box(
                modifier = Modifier
                    .width(1.dp)
                    .fillMaxHeight(0.50f)
                    .background(palette.surfaceBorder)
            )
            Spacer(modifier = Modifier.width(12.dp))

            BasicTextField(
                value = phoneNumber,
                onValueChange = { input ->
                    onPhoneNumberChange(input.filter { it.isDigit() }.take(15))
                },
                modifier = Modifier.weight(1f),
                enabled = enabled,
                singleLine = true,
                textStyle = TextStyle(
                    color = palette.textPrimary,
                    fontSize = 16.sp,
                    fontWeight = FontWeight.Normal
                ),
                cursorBrush = SolidColor(palette.primary),
                keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Number),
                keyboardActions = KeyboardActions(onDone = { onDoneAction() }),
                decorationBox = { innerTextField ->
                    if (phoneNumber.isEmpty()) {
                        Text(
                            text = placeholderText,
                            color = palette.textPlaceholder,
                            fontSize = 16.sp
                        )
                    }
                    innerTextField()
                }
            )
        }
    }
}

/**
 * 6-digit OTP box matrix with elevated white active/filled boxes, blinking cursor, and muted upcoming boxes.
 */
@Composable
fun PinCodeInput(
    digits: List<String>,
    activeIndex: Int,
    modifier: Modifier = Modifier,
    pinLength: Int = 6,
    boxWidth: Dp = 46.dp,
    boxHeight: Dp = 54.dp,
    boxSpacing: Dp = 8.dp,
    isError: Boolean = false
) {
    val palette = PostikColors.palette
    val infiniteTransition = rememberInfiniteTransition(label = "pinCursor")
    val cursorAlpha by infiniteTransition.animateFloat(
        initialValue = 1f,
        targetValue = 0f,
        animationSpec = infiniteRepeatable(
            animation = tween(550),
            repeatMode = RepeatMode.Reverse
        ),
        label = "cursorAlpha"
    )

    Row(
        modifier = modifier.fillMaxWidth(),
        horizontalArrangement = Arrangement.spacedBy(boxSpacing, Alignment.CenterHorizontally),
        verticalAlignment = Alignment.CenterVertically
    ) {
        for (index in 0 until pinLength) {
            val char = digits.getOrNull(index).orEmpty()
            val isFocused = index == activeIndex && activeIndex < pinLength
            val isFilled = char.isNotEmpty()
            val isElevated = isFilled || isFocused

            val bgColor = if (isElevated) palette.surface else palette.surfaceMuted
            val borderColor = when {
                isError -> palette.error
                isFocused -> palette.primary
                else -> Color.Transparent
            }
            val borderWidth = if (isFocused || isError) 1.8.dp else 0.dp

            Box(
                modifier = Modifier
                    .width(boxWidth)
                    .height(boxHeight)
                    .shadow(
                        elevation = if (isElevated) 3.dp else 0.dp,
                        shape = RoundedCornerShape(12.dp),
                        clip = false
                    )
                    .background(bgColor, RoundedCornerShape(12.dp))
                    .then(
                        if (borderWidth > 0.dp) {
                            Modifier.border(borderWidth, borderColor, RoundedCornerShape(12.dp))
                        } else {
                            Modifier
                        }
                    ),
                contentAlignment = Alignment.Center
            ) {
                if (isFilled) {
                    Text(
                        text = char,
                        color = palette.textPrimary,
                        fontSize = 20.sp,
                        fontWeight = FontWeight.Bold
                    )
                } else if (isFocused) {
                    Box(
                        modifier = Modifier
                            .width(1.5.dp)
                            .height(22.dp)
                            .alpha(cursorAlpha)
                            .background(palette.textPrimary)
                    )
                }
            }
        }
    }
}

/**
 * Custom 3x4 numeric keypad (`1–9`, `0`, `⌫`) rendered as elevated white rounded key cards with haptics.
 */
@Composable
fun KeypadGrid(
    onDigitClick: (String) -> Unit,
    onBackspaceClick: () -> Unit,
    modifier: Modifier = Modifier,
    rowSpacing: Dp = 10.dp,
    keyHeight: Dp = 48.dp
) {
    val palette = PostikColors.palette
    val haptics = LocalHapticFeedback.current
    val rows = remember {
        listOf(
            listOf("1", "2", "3"),
            listOf("4", "5", "6"),
            listOf("7", "8", "9"),
            listOf("", "0", "⌫")
        )
    }

    Column(
        modifier = modifier.fillMaxWidth(),
        verticalArrangement = Arrangement.spacedBy(rowSpacing)
    ) {
        rows.forEach { rowKeys ->
            Row(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.spacedBy(10.dp),
                verticalAlignment = Alignment.CenterVertically
            ) {
                rowKeys.forEach { key ->
                    if (key.isEmpty()) {
                        Spacer(
                            modifier = Modifier
                                .weight(1f)
                                .height(keyHeight)
                        )
                    } else {
                        Box(
                            modifier = Modifier
                                .weight(1f)
                                .height(keyHeight)
                                .shadow(elevation = 2.dp, shape = RoundedCornerShape(10.dp), clip = false)
                                .clip(RoundedCornerShape(10.dp))
                                .background(palette.surface)
                                .clickable {
                                    haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                                    if (key == "⌫") onBackspaceClick() else onDigitClick(key)
                                },
                            contentAlignment = Alignment.Center
                        ) {
                            Text(
                                text = key,
                                color = palette.textPrimary,
                                fontSize = 18.sp,
                                fontWeight = FontWeight.SemiBold
                            )
                        }
                    }
                }
            }
        }
    }
}
