package dev.swiftmultiplatform.lab.android;

import android.app.Activity;
import android.app.Dialog;
import android.content.Intent;
import android.os.Bundle;
import dev.swiftmultiplatform.ComposeActivity;
import dev.swiftmultiplatform.ComposeView;

/** Two ComposeViews side by side in an XML layout, one in a dialog, and another activity on top. */
public class TwoViewsActivity extends Activity {
    @Override protected void onCreate(Bundle saved) {
        super.onCreate(saved);
        setContentView(R.layout.two_views);
        findViewById(R.id.open).setOnClickListener(v -> startActivity(new Intent(this, ComposeActivity.class)));
        findViewById(R.id.dialog).setOnClickListener(v -> {
            Dialog d = new Dialog(this);
            ComposeView view = new ComposeView(d.getContext());
            view.setContent("right");
            d.setContentView(view, new android.view.ViewGroup.LayoutParams(800, 1000));
            d.show();
        });
    }
}
