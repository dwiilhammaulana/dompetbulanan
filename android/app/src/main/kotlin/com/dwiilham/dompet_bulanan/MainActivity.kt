package com.dwiilham.dompet_bulanan

import android.os.Bundle
import android.view.ViewTreeObserver
import androidx.core.view.ViewCompat
import androidx.core.view.WindowCompat
import androidx.core.view.WindowInsetsCompat
import androidx.core.view.WindowInsetsControllerCompat
import io.flutter.embedding.android.FlutterActivity

class MainActivity : FlutterActivity() {
    private var keyboardWasVisible = false

    private val keyboardLayoutListener = ViewTreeObserver.OnGlobalLayoutListener {
        val insets = ViewCompat.getRootWindowInsets(window.decorView)
        val keyboardIsVisible =
            insets?.isVisible(WindowInsetsCompat.Type.ime()) == true

        if (keyboardWasVisible && !keyboardIsVisible) {
            // Android temporarily restores the navigation bar while the IME is
            // closing. Reapply immersive navigation after its safety delay.
            window.decorView.postDelayed(::hideNavigationBar, 1100)
        }
        keyboardWasVisible = keyboardIsVisible
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        window.decorView.viewTreeObserver.addOnGlobalLayoutListener(
            keyboardLayoutListener,
        )
        window.decorView.post(::hideNavigationBar)
    }

    override fun onResume() {
        super.onResume()
        window.decorView.post(::hideNavigationBar)
    }

    override fun onWindowFocusChanged(hasFocus: Boolean) {
        super.onWindowFocusChanged(hasFocus)
        if (hasFocus) window.decorView.post(::hideNavigationBar)
    }

    override fun onDestroy() {
        window.decorView.viewTreeObserver.removeOnGlobalLayoutListener(
            keyboardLayoutListener,
        )
        super.onDestroy()
    }

    private fun hideNavigationBar() {
        val insets = ViewCompat.getRootWindowInsets(window.decorView)
        if (insets?.isVisible(WindowInsetsCompat.Type.ime()) == true) return

        WindowCompat.setDecorFitsSystemWindows(window, false)
        WindowCompat.getInsetsController(window, window.decorView).apply {
            hide(WindowInsetsCompat.Type.navigationBars())
            systemBarsBehavior =
                WindowInsetsControllerCompat.BEHAVIOR_SHOW_TRANSIENT_BARS_BY_SWIPE
        }
    }
}
