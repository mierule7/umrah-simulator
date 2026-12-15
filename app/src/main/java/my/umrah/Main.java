package my.umrah;

import android.app.Activity;
import android.graphics.Insets;
import android.content.Intent;
import android.os.Build;
import android.os.Bundle;
import android.webkit.CookieManager;
import android.webkit.WebResourceRequest;
import android.webkit.WebResourceResponse;
import android.webkit.WebView;
import android.webkit.WebViewClient;
import java.io.IOException;
import android.widget.FrameLayout;
import android.view.WindowInsets;

/** Shows the bundled simulator. Internet is used only for login and progress. */
public class Main extends Activity {
  @Override
  protected void onCreate(Bundle state) {
    super.onCreate(state);
    WebView web = new WebView(this);
    web.getSettings().setJavaScriptEnabled(true);
    web.getSettings().setAllowFileAccess(false);
    web.getSettings().setAllowContentAccess(false);
    web.getSettings().setDomStorageEnabled(true);
    CookieManager.getInstance().setAcceptThirdPartyCookies(web, true);
    web.setWebViewClient(new WebViewClient() {
      // Serve bundled files as https://localhost, an origin Neon Auth can trust.
      @Override
      public WebResourceResponse shouldInterceptRequest(WebView v, WebResourceRequest request) {
        if (!"localhost".equals(request.getUrl().getHost())) return null;
        String name = String.valueOf(request.getUrl().getPath()).replaceFirst("^/", "");
        if (name.isEmpty()) name = "index.html";
        if (!name.matches("[A-Za-z0-9_.-]+")) return null;
        try {
          String type = name.endsWith(".js") ? "text/javascript" : "text/html";
          return new WebResourceResponse(type, "UTF-8", getAssets().open(name));
        } catch (IOException e) {
          return null;
        }
      }

      // Links to other sites (privacy policy, mail) open outside the app.
      @Override
      public boolean shouldOverrideUrlLoading(WebView v, WebResourceRequest request) {
        if ("localhost".equals(request.getUrl().getHost())) return false;
        try {
          startActivity(new Intent(Intent.ACTION_VIEW, request.getUrl()));
        } catch (RuntimeException e) {
          // No app can open this link; ignore it.
        }
        return true;
      }
    });
    web.loadUrl("https://localhost/index.html");

    FrameLayout root = new FrameLayout(this);
    root.addView(web);
    root.setOnApplyWindowInsetsListener((view, insets) -> {
      if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
        Insets bars = insets.getInsets(WindowInsets.Type.systemBars());
        view.setPadding(bars.left, bars.top, bars.right, bars.bottom);
      }
      return insets;
    });
    setContentView(root);
  }
}
