package com.keystoneai

import android.app.Application
import dagger.hilt.android.HiltAndroidApp

@HiltAndroidApp
class KeystoneAIApplication : Application() {

    override fun onCreate() {
        super.onCreate()

        // Initialize any app-wide components here
        // TODO: Initialize crash reporting, analytics, etc.
    }
}