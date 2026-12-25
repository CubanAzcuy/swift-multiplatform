package dev.swiftmultiplatform.lab.android;

import android.app.Activity;
import android.os.Bundle;
import dev.swiftmultiplatform.ComposeView;

/** One named screen alone: ShaderScreen.swift, or the one the intent names in "screen". */
public class ShaderActivity extends Activity {
    @Override protected void onCreate(Bundle saved) {
        super.onCreate(saved);
        ComposeView view = new ComposeView(this);
        view.setFitsSystemWindows(true);
        String name = getIntent().getStringExtra("screen");
        view.setContent(name == null ? "shaders" : name);
        setContentView(view);
    }
}
