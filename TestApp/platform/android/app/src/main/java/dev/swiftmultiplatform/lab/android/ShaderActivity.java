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
        if ("html".equals(getIntent().getStringExtra("screen"))) printHtml();
        ComposeView view = new ComposeView(this);
        view.setFitsSystemWindows(true);
        String name = getIntent().getStringExtra("screen");
        view.setContent(name == null ? "shaders" : name);
        setContentView(view);
    }

    /** Android's reading of each case: the text's units, then what each has (as HtmlCasesScreen.swift). */
    private static void printHtml() {
        for (int i = 0; i < HtmlCases.ALL.length; i++) {
            android.text.Spanned t = android.text.Html.fromHtml("<ContentHandlerReplacementTag />" + HtmlCases.ALL[i], android.text.Html.FROM_HTML_MODE_COMPACT);
            int[] mask = new int[t.length()];
            for (Object s : t.getSpans(0, t.length(), Object.class)) {
                int m = 0;
                if (s instanceof android.text.style.StyleSpan) m = ((android.text.style.StyleSpan) s).getStyle() & 3;
                else if (s instanceof android.text.style.UnderlineSpan) m = 4;
                else if (s instanceof android.text.style.StrikethroughSpan) m = 8;
                else if (s instanceof android.text.style.URLSpan) m = 16;
                else if (s instanceof android.text.style.RelativeSizeSpan) m = 32;
                else if (s instanceof android.text.style.SuperscriptSpan || s instanceof android.text.style.SubscriptSpan) m = 64;
                else if (s instanceof android.text.style.ForegroundColorSpan) m = 128;
                for (int k = t.getSpanStart(s); k < t.getSpanEnd(s); k++) mask[k] |= m;
            }
            StringBuilder a = new StringBuilder(), b = new StringBuilder();
            for (int k = 0; k < mask.length; k++) { a.append(k == 0 ? "" : ",").append((int) t.charAt(k)); b.append(k == 0 ? "" : ",").append(mask[k]); }
            android.util.Log.i("Html", "HTMLCASE google " + i + " " + a + " " + b);
        }
    }
}
