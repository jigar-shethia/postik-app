package com.postik.shared

import kotlin.test.Test
import kotlin.test.assertEquals

class GreetingTest {
    @Test
    fun messageIsAvailable() {
        assertEquals("Hello from Postik", Greeting().message())
    }
}
