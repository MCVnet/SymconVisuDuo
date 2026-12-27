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
    String value(EditText field) { return field.getText().toString().trim(); }
    void browse(int tab,String target,Button button,EditText id,TextView selection) {
        if(target.isEmpty()) { toast("Bitte zuerst den Server eintragen."); return; }
        button.setEnabled(false); button.setText("Lädt …");
        new Thread(()->{
            java.util.List<String> entries;
            try { entries=Catalog.fetch(target,tab); }
            catch(Exception e) { entries=null; }
            final java.util.List<String> rows=entries;
            runOnUiThread(()->{
                if(!button.isAttachedToWindow()||isFinishing())return;
                button.setEnabled(true); button.setText("Liste laden");
                if(rows==null) { toast("Abruf fehlgeschlagen. Server, Zugriff und Zertifikat prüfen."); return; }
                if(rows.isEmpty()) { toast("Keine Visualisierungen gefunden."); return; }
                LinearLayout box=column();
                EditText search=new EditText(this);
                search.setHint("Name oder ID suchen"); search.setSingleLine();
                box.addView(search,MATCH_PARENT,WRAP_CONTENT);
                ListView list=new ListView(this);
                ArrayAdapter<String> adapter=new ArrayAdapter<>(this,android.R.layout.simple_list_item_1,
                    new java.util.ArrayList<>(rows));
                list.setAdapter(adapter);
                box.addView(list,new LinearLayout.LayoutParams(MATCH_PARENT,0,1));
                AlertDialog dialog=new AlertDialog.Builder(this).setTitle(NAMES[tab]).setView(box)
                    .setNegativeButton("Abbrechen",null).show();
                search.addTextChangedListener(new Change(){
                    public void afterTextChanged(android.text.Editable e) {
                        String q=e.toString().trim().toLowerCase(java.util.Locale.ROOT);
                        adapter.clear();
                        for(String row:rows) if(row.toLowerCase(java.util.Locale.ROOT).contains(q)) adapter.add(row);
                    }
                });
                list.setOnItemClickListener((parent,v,pos,key)->{
                    String row=adapter.getItem(pos);
                    id.setText(row.substring(row.lastIndexOf(' ')+1));
                    selection.setText(row); dialog.dismiss();
                });
            });
        }).start();
    }
    abstract static class Change implements android.text.TextWatcher {
        public void beforeTextChanged(CharSequence s,int start,int count,int after){}
        public void onTextChanged(CharSequence s,int start,int before,int count){}
    }
    void settings() {
        LinearLayout form=column();
        form.setPadding(dp(16),0,dp(16),dp(8));
        form.addView(label("Gemeinsamer Server · ohne Protokoll gilt HTTP mit Port 3777",14));
        EditText shared=field("shared","192.168.1.10 oder https://mein-server.de",false);
        form.addView(shared,MATCH_PARENT,WRAP_CONTENT);
        RadioGroup tabs=new RadioGroup(this);
        tabs.setOrientation(LinearLayout.HORIZONTAL);
        form.addView(tabs,MATCH_PARENT,WRAP_CONTENT);
        EditText[] url=new EditText[3],id=new EditText[3],pass=new EditText[3];
        TextView[] selection=new TextView[3];
        CheckBox[] clear=new CheckBox[3];
        Spinner[] resolution=new Spinner[3];
        LinearLayout[] section=new LinearLayout[3];
        for(int i=0;i<3;i++) {
            final int n=i;
            RadioButton radio=new RadioButton(this);
            radio.setId(i+1); radio.setText(NAMES[i]); tabs.addView(radio);
            LinearLayout panel=section[i]=column();
            form.addView(panel,MATCH_PARENT,WRAP_CONTENT);
            panel.addView(url[i]=field("url"+i,"Eigene Adresse (optional) · "+Address.PATH[i],false),MATCH_PARENT,WRAP_CONTENT);
            LinearLayout row=new LinearLayout(this);
            row.addView(id[i]=field("id"+i,"ID (optional)",true),new LinearLayout.LayoutParams(0,WRAP_CONTENT,1));
            Button load=button("Liste laden",true,()->{});
            row.addView(load);
            panel.addView(row,MATCH_PARENT,WRAP_CONTENT);
            panel.addView(selection[i]=label(get("name"+i),15));
            load.setOnClickListener(v->{
                try { browse(n,Address.target(value(shared),value(url[n]),"",n),load,id[n],selection[n]); }
                catch(IllegalArgumentException ex) { toast("Serveradresse prüfen."); }
            });
            EditText p=pass[i]=new EditText(this);
            p.setSingleLine(); p.setTextSize(16);
            p.setInputType(InputType.TYPE_CLASS_TEXT|InputType.TYPE_TEXT_VARIATION_PASSWORD);
            p.setImportantForAutofill(View.IMPORTANT_FOR_AUTOFILL_NO);
            p.setSaveEnabled(false);
            p.setHint(get("secret"+i).isEmpty()?"Visu-Passwort (optional)":"Passwort gespeichert · zum Ändern eingeben");
            panel.addView(p,MATCH_PARENT,WRAP_CONTENT);
            clear[i]=new CheckBox(this);
            clear[i].setText("Gespeichertes Passwort löschen");
            clear[i].setVisibility(get("secret"+i).isEmpty()?View.GONE:View.VISIBLE);
            panel.addView(clear[i]);
            Change changed=new Change(){
                public void afterTextChanged(android.text.Editable e) {
                    selection[n].setText("");
                    p.setText("");
                    p.setHint("Neues Ziel · Passwort bei Bedarf eingeben");
                }
            };
            id[i].addTextChangedListener(changed); url[i].addTextChangedListener(changed);
            shared.addTextChangedListener(new Change(){
                public void afterTextChanged(android.text.Editable e) {
                    if(value(url[n]).isEmpty()) changed.afterTextChanged(e);
                }
            });
            if(i!=0) {
                panel.addView(label("Auflösung der Visualisierung",15));
                Spinner spinner=resolution[i]=new Spinner(this);
                spinner.setAdapter(new ArrayAdapter<>(this,android.R.layout.simple_spinner_dropdown_item,Viewport.OPTIONS));
                spinner.setSelection(prefs.getInt("mode"+i,0));
                panel.addView(spinner,MATCH_PARENT,dp(50));
            }
        }
        tabs.setOnCheckedChangeListener((group,checked)->{
            for(int i=0;i<3;i++) section[i].setVisibility(i+1==checked?View.VISIBLE:View.GONE);
        });
        tabs.check(first+1);
        ScrollView scroll=new ScrollView(this);
        scroll.addView(form);
        AlertDialog d=new AlertDialog.Builder(this).setTitle("Server und Visualisierungen").setView(scroll)
            .setNegativeButton("Abbrechen",null).setPositiveButton("Speichern",null).show();
        d.getButton(AlertDialog.BUTTON_POSITIVE).setOnClickListener(v->{
            String base=value(shared);
            SharedPreferences.Editor edit=prefs.edit().putString("shared",base);
            boolean[] reload=new boolean[3];
            boolean any=false;
            try {
                Address.target(base,"","",0);
                for(int i=0;i<3;i++) {
                    String own=value(url[i]),number=value(id[i]);
                    String target=Address.target(base,own,number,i);
                    boolean changed=!target.equals(get("target"+i));
                    any|=!target.isEmpty();
                    int mode=i==0?0:resolution[i].getSelectedItemPosition();
                    String password=pass[i].getText().toString();
                    if(!password.isEmpty() && (target.isEmpty()||clear[i].isChecked())) {
                        tabs.check(i+1); toast("Server angeben und Passwortlöschung abwählen."); return;
                    }
                    if(clear[i].isChecked()||changed) edit.remove("secret"+i);
                    if(!password.isEmpty()) edit.putString("secret"+i,Vault.seal(i+"|"+target,password));
                    reload[i]=changed||!password.isEmpty()||clear[i].isChecked()||mode!=prefs.getInt("mode"+i,0);
                    edit.putString("url"+i,own).putString("id"+i,number).putString("target"+i,target)
                        .putInt("mode"+i,mode).putString("name"+i,selection[i].getText().toString());
                }
            } catch(IllegalArgumentException ex) {
                toast("Adresse und ID prüfen. Eigene Adresse ohne Passwort, ? oder #."); return;
            } catch(Exception ex) { toast("Android Keystore konnte das Passwort nicht speichern."); return; }
            if(!any) { toast("Bitte einen Server eintragen."); return; }
            for(int i=0;i<3;i++) if(pages[i]!=null && reload[i]) {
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
            int mode=prefs.getInt("mode"+i,0);
            s.setUseWideViewPort(mode==0);
            s.setLoadWithOverviewMode(mode==0);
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
                @Override public WebResourceResponse shouldInterceptRequest(WebView w,WebResourceRequest r) {
                    android.net.Uri u=r.getUrl();
                    if(u.isHierarchical() && (index==0||index==2) && u.getQueryParameter(index==0?"Pwd64":"password")!=null)
                        return new WebResourceResponse("text/plain","utf-8",new java.io.ByteArrayInputStream(new byte[0]));
                    return null;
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
                    // Classic WebFront can start with a zero-height root on direct ID links.
                    if(index==2 && w==web) w.evaluateJavascript(
                        "(()=>{let tries=0;const timer=setInterval(()=>{"+
                        "const root=document.querySelector('.ipsWebFront');"+
                        "if(root&&root.offsetWidth&&root.offsetHeight===0){"+
                        "const fit=()=>root.style.setProperty('height',innerHeight+'px','important');"+
                        "fit();window.addEventListener('resize',fit);window.dispatchEvent(new Event('resize'));clearInterval(timer)}"+
                        "if(++tries>60)clearInterval(timer)},250)})()",null);
                }
                @Override public boolean onRenderProcessGone(WebView w,RenderProcessGoneDetail detail) {
                    if(web==w) { dispose(); message("Webansicht beendet",false); }
                    return true;
                }
            });
            addView(new Viewport(MainActivity.this,web,mode));
            String secret=get("secret"+i);
            if(!secret.isEmpty()) {
                try {
                    if(!Login.install(web,i,target,Vault.open(i+"|"+target,secret)))
                        toast("Automatische Anmeldung benötigt ein aktuelles Android System WebView.");
                } catch(Exception e) { toast("Anmeldung fehlgeschlagen. Passwort neu speichern."); }
            }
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
            if(web!=null) { WebView old=web; web=null; if(old.getParent()!=null) ((ViewGroup)old.getParent()).removeView(old); old.destroy(); }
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
