package pixel.panel;

import android.app.Activity;
import android.content.Intent;
import android.content.IntentFilter;
import android.graphics.Color;
import android.os.BatteryManager;
import android.os.Bundle;
import android.os.Handler;
import android.view.View;
import android.view.WindowManager;
import android.webkit.JavascriptInterface;
import android.webkit.RenderProcessGoneDetail;
import android.webkit.WebResourceError;
import android.webkit.WebResourceRequest;
import android.webkit.WebSettings;
import android.webkit.WebView;
import android.webkit.WebViewClient;

/** Muestra la pagina del panel a pantalla completa y sin que se apague. Solo acepta direcciones de la red local. */
public class Panel extends Activity {
    private static final String VALIDA = "http://192\\.168\\.\\d{1,3}\\.\\d{1,3}:8770/#[0-9a-f]{48}";
    private static final String ESPERA = "<body style='background:#000;color:#97938a;font:20px sans-serif;display:grid;place-items:center;height:95vh;margin:0'>Esperando a la PC</body>";
    private final Handler reloj = new Handler();
    private final Runnable cargar = new Runnable() { public void run() { abrir(); } };
    private WebView web;

    /** Lo unico del telefono que puede leer la pagina: la temperatura de la bateria, en decimas de grado. */
    private final class Telefono {
        @JavascriptInterface public int temperatura() {
            Intent b = getApplicationContext().registerReceiver(null, new IntentFilter(Intent.ACTION_BATTERY_CHANGED));
            return b == null ? 0 : b.getIntExtra(BatteryManager.EXTRA_TEMPERATURE, 0);
        }
    }

    @Override protected void onCreate(Bundle b) {
        super.onCreate(b);
        getWindow().addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON);
        crear();
        recibir(getIntent());
    }

    @Override protected void onNewIntent(Intent i) { super.onNewIntent(i); recibir(i); }

    private void recibir(Intent i) {
        String u = i == null ? null : i.getStringExtra("url");
        if (u != null && u.matches(VALIDA)) getPreferences(MODE_PRIVATE).edit().putString("url", u).apply();
        abrir();
    }

    private void abrir() {
        reloj.removeCallbacks(cargar);
        String u = getPreferences(MODE_PRIVATE).getString("url", null);
        // La pagina de espera primero: cambiar solo lo que va despues del # no recargaria.
        web.loadData(ESPERA, "text/html", "utf-8");
        if (u != null) web.loadUrl(u);
    }

    private void crear() {
        web = new WebView(this);
        web.setBackgroundColor(Color.BLACK);
        WebSettings s = web.getSettings();
        s.setJavaScriptEnabled(true);
        s.setDomStorageEnabled(true);
        s.setAllowFileAccess(false);
        s.setAllowContentAccess(false);
        s.setTextZoom(100);
        s.setUserAgentString(s.getUserAgentString() + " PanelPixel/1");
        web.addJavascriptInterface(new Telefono(), "Telefono");
        web.setWebViewClient(new WebViewClient() {
            @Override public boolean shouldOverrideUrlLoading(WebView v, WebResourceRequest r) { return true; }
            @Override public void onReceivedError(WebView v, WebResourceRequest r, WebResourceError e) {
                if (!r.isForMainFrame()) return;
                v.loadData(ESPERA, "text/html", "utf-8");
                reloj.removeCallbacks(cargar);
                reloj.postDelayed(cargar, 5000);
            }
            @Override public boolean onRenderProcessGone(WebView v, RenderProcessGoneDetail d) {
                v.destroy(); crear(); reloj.postDelayed(cargar, 1000); return true;
            }
        });
        setContentView(web);
    }

    @Override public void onWindowFocusChanged(boolean f) {
        super.onWindowFocusChanged(f);
        if (f) getWindow().getDecorView().setSystemUiVisibility(View.SYSTEM_UI_FLAG_IMMERSIVE_STICKY | View.SYSTEM_UI_FLAG_FULLSCREEN
            | View.SYSTEM_UI_FLAG_HIDE_NAVIGATION | View.SYSTEM_UI_FLAG_LAYOUT_STABLE | View.SYSTEM_UI_FLAG_LAYOUT_FULLSCREEN | View.SYSTEM_UI_FLAG_LAYOUT_HIDE_NAVIGATION);
    }

    @Override protected void onStop() { super.onStop(); web.onPause(); }
    @Override protected void onStart() { super.onStart(); web.onResume(); }
    @Override protected void onDestroy() { reloj.removeCallbacksAndMessages(null); web.destroy(); super.onDestroy(); }
}
