package de.mcvnet.symconvisuduo;

import android.app.*;
import android.content.*;
import android.graphics.*;
import android.graphics.drawable.GradientDrawable;
import android.os.*;
import android.text.InputType;
import android.view.*;
import android.webkit.*;
import android.widget.*;
import static android.view.ViewGroup.LayoutParams.*;

public class MainActivity extends Activity {
    static final String[] NAMES = {"IPSView", "Symcon Kacheln", "WebFront"};
    static final int NAVY=0xff0c1729, PANEL=0xff1a2b42, BLUE=0xff1166cc, LIGHT=0xffc6d6ed;
    SharedPreferences prefs;
    FrameLayout root;
    LinearLayout content, toolbar, panes;
    Button handle;
    final Pane[] pages = new Pane[3];
    int first, second;
    float ratio;
    boolean full, ready;
    final Handler timer = new Handler(Looper.getMainLooper());

    int dp(int n) { return Math.round(n*getResources().getDisplayMetrics().density); }
    LinearLayout column() {
        LinearLayout l=new LinearLayout(this);
        l.setOrientation(LinearLayout.VERTICAL);
        l.setGravity(Gravity.CENTER);
        return l;
    }
    TextView label(String s, int size) {
        TextView t=new TextView(this);
        t.setText(s);
        t.setGravity(Gravity.CENTER);
        t.setTextSize(size);
        t.setTextColor(LIGHT);
        t.setPadding(dp(8),dp(10),dp(8),dp(10));
        return t;
    }
    Button button(String text, boolean selected, Runnable action) {
        Button b=new Button(this);
        b.setText(text);
        b.setTextSize(15);
        b.setAllCaps(false);
        b.setTextColor(Color.WHITE);
        b.setMinWidth(0);
        b.setMinimumWidth(0);
        b.setPadding(dp(14),0,dp(14),0);
        GradientDrawable bg=new GradientDrawable();
        bg.setCornerRadius(dp(12));
        bg.setColor(selected ? BLUE : PANEL);
        b.setBackground(bg);
        b.setOnClickListener(v -> action.run());
        LinearLayout.LayoutParams lp=new LinearLayout.LayoutParams(WRAP_CONTENT,dp(46));
        lp.setMargins(dp(3),dp(4),dp(3),dp(4));
        b.setLayoutParams(lp);
        return b;
    }
    @Override public void onCreate(Bundle state) {
        super.onCreate(state);
        prefs=getSharedPreferences("tablet",MODE_PRIVATE);
        full=prefs.getBoolean("full",true);
        first=prefs.getInt("first",0);
        second=prefs.getInt("second",-1);
        ratio=prefs.getFloat("ratio",0.5f);
        root=new FrameLayout(this);
        root.setBackgroundColor(NAVY);
        setContentView(root);
        if (Build.VERSION.SDK_INT>=30) {
            getWindow().setDecorFitsSystemWindows(false);
            root.setOnApplyWindowInsetsListener((v,i)->{
                Insets s=i.getInsets(WindowInsets.Type.displayCutout() | WindowInsets.Type.ime()
                    | (full ? 0 : WindowInsets.Type.systemBars()));
                v.setPadding(s.left,s.top,s.right,s.bottom);
                return i;
            });
        }
        immersive();
        LinearLayout splash=column();
        ImageView icon=new ImageView(this);
        icon.setImageResource(getApplicationInfo().icon);
        splash.addView(icon,dp(164),dp(164));
        splash.addView(label("Copyright by Matthias Vogel",18));
        root.addView(splash);
        timer.postDelayed(this::start,1400);
    }
    void immersive() {
        if (Build.VERSION.SDK_INT>=30) {
            WindowInsetsController c=getWindow().getInsetsController();
            if(c==null) return;
            c.setSystemBarsBehavior(WindowInsetsController.BEHAVIOR_SHOW_TRANSIENT_BARS_BY_SWIPE);
            if(full) c.hide(WindowInsets.Type.systemBars()); else c.show(WindowInsets.Type.systemBars());
            root.requestApplyInsets();
        } else getWindow().getDecorView().setSystemUiVisibility(full ?
            View.SYSTEM_UI_FLAG_FULLSCREEN | View.SYSTEM_UI_FLAG_HIDE_NAVIGATION |
            View.SYSTEM_UI_FLAG_IMMERSIVE_STICKY : 0);
    }
    @Override public void onWindowFocusChanged(boolean focus) {
        super.onWindowFocusChanged(focus);
        if(focus && root!=null) immersive();
    }
    void start() {
        root.removeAllViews();
        content=column();
        root.addView(content);
        HorizontalScrollView scroll=new HorizontalScrollView(this);
        scroll.setHorizontalScrollBarEnabled(false);
        toolbar=new LinearLayout(this);
        toolbar.setPadding(dp(5),dp(2),dp(5),dp(2));
        scroll.addView(toolbar);
        content.addView(scroll,MATCH_PARENT,WRAP_CONTENT);
        panes=new LinearLayout(this);
        content.addView(panes,new LinearLayout.LayoutParams(MATCH_PARENT,0,1));
        handle=button("☰",false,()->menu(true));
        handle.setContentDescription("Menü einblenden");
        handle.setAlpha(.78f);
        FrameLayout.LayoutParams hp=new FrameLayout.LayoutParams(dp(48),dp(48),Gravity.END|Gravity.TOP);
        hp.setMargins(dp(6),dp(6),dp(6),dp(6));
        root.addView(handle,hp);
        // Keep the handle on the right edge, even after rotation.
        root.addOnLayoutChangeListener((v,l,t,r,b,ol,ot,or,ob)->
            handle.setTranslationY(prefs.getFloat("handleY",0)*handleRange()));
        handle.setOnTouchListener(new View.OnTouchListener() {
            float down, start;
            boolean dragging;
            public boolean onTouch(View v,MotionEvent e) {
                float y=e.getRawY();
                switch(e.getActionMasked()) {
                    case MotionEvent.ACTION_DOWN:
                        down=y; start=v.getTranslationY(); dragging=false; break;
                    case MotionEvent.ACTION_MOVE:
                        if(Math.abs(y-down)>dp(6)) dragging=true;
                        if(dragging) v.setTranslationY(Math.max(0,Math.min(handleRange(),start+y-down)));
                        break;
                    case MotionEvent.ACTION_UP:
                        if(!dragging) v.performClick();
                        else prefs.edit().putFloat("handleY",v.getTranslationY()/handleRange()).apply();
                        break;
                }
                return true;
            }
        });
        ready=true;
        render();
        menu(!full);
        if(!prefs.getBoolean("configured",false)) settings();
    }
    float handleRange() {
        return Math.max(1,root.getHeight()-root.getPaddingTop()-root.getPaddingBottom()-dp(60));
    }
    void menu(boolean show) {
        ((View)toolbar.getParent()).setVisibility(show?View.VISIBLE:View.GONE);
        handle.setVisibility(show?View.GONE:View.VISIBLE);
    }
    void render() {
        prefs.edit().putInt("first",first).putInt("second",second).putBoolean("full",full).apply();
        toolbar.removeAllViews();
        panes.removeAllViews();
        for(int i=0;i<3;i++) {
            final int n=i;
            toolbar.addView(button(NAMES[i],i==first||i==second,()->{
                first=n; second=-1; render(); menu(!full);
            }));
        }
        toolbar.addView(button("Teilen",second>=0,()->new AlertDialog.Builder(this)
            .setTitle("Ansicht wählen").setItems(new String[]{"IPSView + Symcon Kacheln",
                "IPSView + WebFront","Symcon Kacheln + WebFront"},(d,i)->{
                    first=i==2?1:0; second=i==0?1:2; render(); menu(!full);
                }).show()));
        toolbar.addView(button("Neu laden",false,()->{
            pages[first].load(); if(second>=0) pages[second].load(); menu(!full);
        }));
        toolbar.addView(button("Einstellungen",false,this::settings));
        toolbar.addView(button(full?"Vollbild beenden":"Vollbild",full,()->{
            full=!full; immersive(); render(); menu(!full);
        }));
        if(full) toolbar.addView(button("Ausblenden",false,()->menu(false)));
        attach(first,second<0?1:ratio);
        if(second>=0) {
            TextView grip=label("⋮",22);
            grip.setPadding(0,0,0,0);
            grip.setBackgroundColor(PANEL);
            grip.setGravity(Gravity.CENTER);
            grip.setContentDescription("Trennlinie verschieben");
            panes.addView(grip,dp(24),MATCH_PARENT);
            attach(second,1-ratio);
            grip.setOnTouchListener((v,e)->{
                if(e.getAction()==MotionEvent.ACTION_MOVE) {
                    int[] pos=new int[2]; panes.getLocationOnScreen(pos);
                    ratio=Math.max(.2f,Math.min(.8f,(e.getRawX()-pos[0]-v.getWidth()/2f)/(panes.getWidth()-v.getWidth())));
                    pages[first].setLayoutParams(weight(ratio));
                    pages[second].setLayoutParams(weight(1-ratio));
                }
                if(e.getAction()==MotionEvent.ACTION_UP) prefs.edit().putFloat("ratio",ratio).apply();
                return true;
            });
        }
    }
    LinearLayout.LayoutParams weight(float w) { return new LinearLayout.LayoutParams(0,MATCH_PARENT,w); }
    void attach(int i,float w) {
        if(pages[i]==null) pages[i]=new Pane(i);
        panes.addView(pages[i],weight(w));
    }
    String get(String key) { return prefs.getString(key,""); }
    EditText field(String key,String hint,boolean numeric) {
        EditText t=new EditText(this);
        t.setSingleLine();
        t.setTextSize(16);
        t.setHint(hint);
        t.setInputType(numeric?InputType.TYPE_CLASS_NUMBER:InputType.TYPE_CLASS_TEXT|InputType.TYPE_TEXT_VARIATION_URI);
        t.setText(get(key));
        return t;
    }
    void settings() {
        ScrollView scroll=new ScrollView(this);
        LinearLayout form=column();
        form.setGravity(Gravity.START);
        form.setPadding(dp(18),0,dp(18),dp(10));
        scroll.addView(form);
        form.addView(label("Gemeinsamer Server · ohne Protokoll gilt HTTP mit Port 3777",15));
        EditText shared=field("shared","192.168.1.10 oder https://mein-server.de",false);
        form.addView(shared,MATCH_PARENT,WRAP_CONTENT);
        EditText[] url=new EditText[3], id=new EditText[3];
        for(int i=0;i<3;i++) {
            form.addView(label(NAMES[i]+"   ·   "+Address.PATH[i],15));
            LinearLayout row=new LinearLayout(this);
            row.addView(url[i]=field("url"+i,"Eigene Adresse (optional)",false),
                new LinearLayout.LayoutParams(0,WRAP_CONTENT,1));
            row.addView(id[i]=field("id"+i,"ID (optional)",true),dp(120),WRAP_CONTENT);
            form.addView(row,MATCH_PARENT,WRAP_CONTENT);
        }
        form.addView(label("Die Anmeldung erfolgt direkt in der jeweiligen Visualisierung.",14));
        AlertDialog d=new AlertDialog.Builder(this).setTitle("Server einrichten").setView(scroll)
            .setNegativeButton("Abbrechen",null).setPositiveButton("Speichern",null).show();
        d.getButton(AlertDialog.BUTTON_POSITIVE).setOnClickListener(v->{
            String base=shared.getText().toString().trim();
            SharedPreferences.Editor edit=prefs.edit().putString("shared",base);
            String[] targets=new String[3];
            boolean any=false;
            try {
                Address.target(base,"","",0);
                for(int i=0;i<3;i++) {
                    String own=url[i].getText().toString().trim(), number=id[i].getText().toString().trim();
                    targets[i]=Address.target(base,own,number,i);
                    any|=!targets[i].isEmpty();
                    edit.putString("url"+i,own).putString("id"+i,number).putString("target"+i,targets[i]);
                }
            } catch(IllegalArgumentException ex) {
                toast("Adresse und ID prüfen. Pfade nur bei eigener Adresse, ohne Passwort, ? oder #."); return;
            }
            if(!any) { toast("Bitte einen Server eintragen."); return; }
            for(int i=0;i<3;i++) if(pages[i]!=null && !targets[i].equals(get("target"+i))) {
                pages[i].dispose(); pages[i]=null;
            }
            edit.putBoolean("configured",true).apply();
            d.dismiss(); render(); menu(!full);
        });
    }
    void toast(String message) { Toast.makeText(this,message,Toast.LENGTH_LONG).show(); }
    class Pane extends FrameLayout {
        final String target;
        final int index;
        WebView web;
        int delay=3000;
        final Runnable retry=this::load;
        Pane(int i) {
            super(MainActivity.this);
            index=i; target=get("target"+i);
            if(target.isEmpty()) { message("Server einrichten",false); return; }
            web=new WebView(MainActivity.this);
            WebSettings s=web.getSettings();
            s.setJavaScriptEnabled(true);
            s.setDomStorageEnabled(true);
            s.setAllowFileAccess(false);
            s.setAllowContentAccess(false);
            s.setUseWideViewPort(true);
            s.setLoadWithOverviewMode(true);
            s.setSupportZoom(true);
            s.setBuiltInZoomControls(true);
            s.setDisplayZoomControls(false);
            CookieManager.getInstance().setAcceptThirdPartyCookies(web,i==0);
            web.setWebChromeClient(new WebChromeClient());
            web.setWebViewClient(new WebViewClient(){
                @Override public boolean shouldOverrideUrlLoading(WebView w,WebResourceRequest r) {
                    String scheme=r.getUrl().getScheme();
                    return !"http".equals(scheme) && !"https".equals(scheme);
                }
                @Override public void onReceivedError(WebView w,WebResourceRequest r,WebResourceError e) {
                    if(w==web && r.isForMainFrame()) {
                        boolean tls=e.getErrorCode()==ERROR_FAILED_SSL_HANDSHAKE;
                        message(tls?"Zertifikat oder TLS-Verbindung prüfen":"Server nicht erreichbar ("+e.getDescription()+")",!tls);
                    }
                }
                @Override public void onReceivedHttpError(WebView w,WebResourceRequest r,WebResourceResponse res) {
                    int code=res.getStatusCode();
                    if(w==web && r.isForMainFrame() && code!=401) message("HTTP-Fehler "+code,code>=500);
                }
                @Override public void onReceivedHttpAuthRequest(WebView w,HttpAuthHandler handler,String host,String realm) {
                    LinearLayout form=column();
                    EditText user=new EditText(MainActivity.this), pass=new EditText(MainActivity.this);
                    user.setHint("Benutzername"); pass.setHint("Passwort");
                    pass.setInputType(InputType.TYPE_CLASS_TEXT|InputType.TYPE_TEXT_VARIATION_PASSWORD);
                    form.addView(user,MATCH_PARENT,WRAP_CONTENT); form.addView(pass,MATCH_PARENT,WRAP_CONTENT);
                    new AlertDialog.Builder(MainActivity.this).setTitle("Anmeldung bei "+host).setView(form)
                        .setOnCancelListener(d->handler.cancel()).setNegativeButton("Abbrechen",(d,n)->handler.cancel())
                        .setPositiveButton("Anmelden",(d,n)->handler.proceed(user.getText().toString(),pass.getText().toString())).show();
                }
                @Override public void onPageFinished(WebView w,String url) {
                    if(w==web && getChildCount()==1) delay=3000;
                }
                @Override public boolean onRenderProcessGone(WebView w,RenderProcessGoneDetail detail) {
                    if(web==w) { dispose(); message("Webansicht beendet",false); }
                    return true;
                }
            });
            addView(web);
            load();
        }
        void load() {
            timer.removeCallbacks(retry);
            if(web==null) {
                if(!target.isEmpty()) { pages[index]=null; render(); }
                return;
            }
            while(getChildCount()>1) removeViewAt(1);
            web.setVisibility(VISIBLE);
            web.loadUrl(target);
        }
        void message(String reason,boolean auto) {
            timer.removeCallbacks(retry);
            if(web!=null) web.setVisibility(GONE);
            while(getChildCount()>(web==null?0:1)) removeViewAt(getChildCount()-1);
            LinearLayout box=column();
            box.setBackgroundColor(NAVY);
            box.addView(label(NAMES[index],24));
            box.addView(label(reason+(auto?" · Neuer Versuch in "+delay/1000+" s":""),16));
            if(!target.isEmpty()) box.addView(button("Neu verbinden",true,this::load));
            box.addView(button("Einstellungen",target.isEmpty(),MainActivity.this::settings));
            addView(box);
            if(auto) { timer.postDelayed(retry,delay); delay=Math.min(60000,delay*2); }
        }
        void dispose() {
            timer.removeCallbacks(retry);
            removeAllViews();
            if(web!=null) { WebView old=web; web=null; old.destroy(); }
        }
    }
    @Override public void onBackPressed() {
        if(ready && full && handle.getVisibility()==View.GONE) { menu(false); return; }
        if(ready && second<0 && pages[first].web!=null && pages[first].web.canGoBack()) {
            pages[first].web.goBack(); return;
        }
        super.onBackPressed();
    }
    @Override protected void onPause() {
        super.onPause();
        if(ready) CookieManager.getInstance().flush();
    }
    @Override protected void onDestroy() {
        timer.removeCallbacksAndMessages(null);
        for(Pane p:pages) if(p!=null) p.dispose();
        super.onDestroy();
    }
}
