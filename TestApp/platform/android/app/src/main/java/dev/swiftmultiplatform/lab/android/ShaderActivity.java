package dev.swiftmultiplatform.lab.android;

import android.app.Activity;
import android.os.Bundle;
import dev.swiftmultiplatform.ComposeView;

/** ShaderScreen.swift alone. */
public class ShaderActivity extends Activity {
    @Override protected void onCreate(Bundle saved) {
        super.onCreate(saved);
        ComposeView view = new ComposeView(this);
        view.setFitsSystemWindows(true);
        view.setContent("shaders");
        setContentView(view);
    }
}
