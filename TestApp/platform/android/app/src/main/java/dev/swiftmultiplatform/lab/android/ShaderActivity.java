package dev.swiftmultiplatform.lab.android;

import android.app.Activity;
import android.os.Bundle;
import dev.swiftmultiplatform.ComposeView;

/** One named screen alone: ShaderScreen.swift, or the one the intent names in "screen". */
public class ShaderActivity extends Activity {
    @Override protected void onCreate(Bundle saved) {
        super.onCreate(saved);
        if ("edittext".equals(getIntent().getStringExtra("screen"))) {      // Android's own, to compare keyboards with
            android.widget.EditText field = new android.widget.EditText(this);
            field.setInputType(android.text.InputType.TYPE_CLASS_PHONE);
            field.setPadding(40, 200, 40, 40);
            setContentView(field, new android.view.ViewGroup.LayoutParams(-1, -2));
            return;
        }
        ComposeView view = new ComposeView(this);
        view.setFitsSystemWindows(true);
        String name = getIntent().getStringExtra("screen");
        view.setContent(name == null ? "shaders" : name);
        setContentView(view);
    }
}
