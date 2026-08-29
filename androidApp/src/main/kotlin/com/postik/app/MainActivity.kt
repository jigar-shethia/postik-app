package com.postik.app

import android.app.Activity
import android.os.Bundle
import android.view.Gravity
import android.widget.TextView
import com.postik.shared.Greeting

class MainActivity : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)

        setContentView(TextView(this).apply {
            gravity = Gravity.CENTER
            text = Greeting().message()
            textSize = 20f
        })
    }
}
