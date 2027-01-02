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
    LinearLayout toolbar, panes;
    HorizontalScrollView scroll;
    final Runnable hideMenu=()->menu(false);
    float startX,startY;
    boolean tracking,consumed;
    final Pane[] pages = new Pane[3];
    int first;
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
        prefs.edit().remove("second").remove("ratio").apply();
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
        start();
        FrameLayout splash=new FrameLayout(this);
        GradientDrawable gradient=new GradientDrawable(GradientDrawable.Orientation.TOP_BOTTOM,
            new int[]{0xff132f4d,0xff081424});
        gradient.setGradientType(GradientDrawable.RADIAL_GRADIENT);
        gradient.setGradientCenter(.5f,.4f);
        gradient.setGradientRadius(Math.max(getResources().getDisplayMetrics().widthPixels,
            getResources().getDisplayMetrics().heightPixels)*.65f);
        splash.setBackground(gradient);
        splash.setClickable(true);
        ImageView mark=new ImageView(this);
        mark.setImageResource(getResources().getIdentifier("splash","drawable",getPackageName()));
        mark.setContentDescription("SymconVisuDuo, powered by Bluebird Group, © Matthias Vogel");
        mark.setScaleType(ImageView.ScaleType.FIT_CENTER);
        splash.addView(mark,new FrameLayout.LayoutParams(Math.min(dp(320),getResources().getDisplayMetrics().widthPixels),
            Math.min(dp(346),getResources().getDisplayMetrics().heightPixels),Gravity.CENTER));
        root.addView(splash,MATCH_PARENT,MATCH_PARENT);
        splash.animate().alpha(0).setStartDelay(1000).setDuration(200).withEndAction(()->{
            root.removeView(splash);
            if(!isFinishing() && !isDestroyed()) finishStartup();
        });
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
        panes=new LinearLayout(this);
        root.addView(panes,MATCH_PARENT,MATCH_PARENT);
        scroll=new HorizontalScrollView(this);
        scroll.setBackgroundColor(NAVY);
        scroll.setClickable(true);
        scroll.setHorizontalScrollBarEnabled(false);
        toolbar=new LinearLayout(this);
        toolbar.setPadding(dp(5),dp(2),dp(5),dp(2));
        scroll.addView(toolbar);
        root.addView(scroll,MATCH_PARENT,WRAP_CONTENT);
        root.setAccessibilityDelegate(new View.AccessibilityDelegate() {
            @Override public void onInitializeAccessibilityNodeInfo(View v,android.view.accessibility.AccessibilityNodeInfo info) {
                super.onInitializeAccessibilityNodeInfo(v,info);
                info.addAction(new android.view.accessibility.AccessibilityNodeInfo.AccessibilityAction(
                    android.R.id.toggle,"Menü ein- oder ausblenden"));
            }
            @Override public boolean performAccessibilityAction(View v,int action,Bundle args) {
                if(action==android.R.id.toggle) { menu(!menuVisible()); return true; }
                return super.performAccessibilityAction(v,action,args);
            }
        });
        render();
        menu(false);
    }
    void finishStartup() {
        ready=true;
        if(!prefs.getBoolean("swipeHint",false)) {
            toast("Menü öffnen: knapp unter dem oberen Rand nach unten wischen.");
            prefs.edit().putBoolean("swipeHint",true).remove("handleY").apply();
        }
        if(!prefs.getBoolean("configured",false)) settings();
        else if(needsView()) settings(true);
    }
    boolean menuVisible() { return ready && scroll.getVisibility()==View.VISIBLE; }
    void menu(boolean show) {
        timer.removeCallbacks(hideMenu);
        scroll.setVisibility(show?View.VISIBLE:View.GONE);
        if(show) {
            scroll.scrollTo(0,0);
            scheduleHide();
        }
    }
    void scheduleHide() {
        timer.removeCallbacks(hideMenu);
        android.view.accessibility.AccessibilityManager am=getSystemService(android.view.accessibility.AccessibilityManager.class);
        if(menuVisible() && !am.isTouchExplorationEnabled()) timer.postDelayed(hideMenu,5000);
    }
    @Override public boolean dispatchTouchEvent(MotionEvent e) {
        if(!ready) return super.dispatchTouchEvent(e);
        int action=e.getActionMasked();
        if(action==MotionEvent.ACTION_DOWN) {
            consumed=false;
            startX=e.getX(); startY=e.getY();
            int[] pos=new int[2];
            root.getLocationInWindow(pos);
            float y=startY-pos[1]-root.getPaddingTop();
            tracking=!menuVisible() && y>=0 && y<=dp(64);
            if(menuVisible()) {
                timer.removeCallbacks(hideMenu);
                // Closing the bar must never activate a smart-home control underneath.
                if(y>=scroll.getHeight()) { menu(false); consumed=true; }
            }
        }
        if(consumed) return true;
        if(action==MotionEvent.ACTION_POINTER_DOWN) tracking=false;
        if(tracking && action==MotionEvent.ACTION_MOVE) {
            float dy=e.getY()-startY, dx=Math.abs(e.getX()-startX);
            if(dy < -dp(10) || dx>dp(28)) tracking=false;
            else if(dy>=dp(42) && dy>dx*1.5f) {
                MotionEvent cancel=MotionEvent.obtain(e);
                cancel.setAction(MotionEvent.ACTION_CANCEL);
                super.dispatchTouchEvent(cancel);
                cancel.recycle();
                consumed=true; tracking=false;
                menu(true);
                return true;
            }
        }
        boolean handled=super.dispatchTouchEvent(e);
        if(action==MotionEvent.ACTION_UP || action==MotionEvent.ACTION_CANCEL) {
            tracking=false;
            if(menuVisible()) scheduleHide();
        }
        return handled;
    }
    @Override public boolean onKeyUp(int key,KeyEvent e) {
        if(ready && key==KeyEvent.KEYCODE_MENU) { menu(!menuVisible()); return true; }
        return super.onKeyUp(key,e);
    }
    void render() {
        prefs.edit().putInt("first",first).putBoolean("full",full).apply();
        toolbar.removeAllViews();
        panes.removeAllViews();
        for(int i=0;i<3;i++) {
            final int n=i;
            toolbar.addView(button(NAMES[i],i==first,()->{
                first=n; render(); menu(false);
                if(needsView()) settings(true);
            }));
        }
        if(first==0 && !prefs.getBoolean("clientSettings",false)) toolbar.addView(button("View wählen",false,()->settings(true)));
        toolbar.addView(button("Neu laden",false,()->{
            pages[first].load(); menu(false);
        }));
        toolbar.addView(button("Einstellungen",false,this::settings));
        toolbar.addView(button(full?"Vollbild beenden":"Vollbild",full,()->{
            full=!full; immersive(); render(); menu(false);
        }));
        toolbar.addView(button("Ausblenden",false,()->menu(false)));
        if(pages[first]==null) pages[first]=new Pane(first);
        panes.addView(pages[first],MATCH_PARENT,MATCH_PARENT);
    }
    boolean needsView() {
        return first==0 && !prefs.getBoolean("clientSettings",false) && !get("target0").isEmpty() && get("id0").isEmpty();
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
        String caption=button.getText().toString();
        button.setEnabled(false); button.setText("Lädt …");
        new Thread(()->{
            String failure=null;
            java.util.List<String> entries;
            try { entries=Catalog.fetch(target,tab); }
            catch(Exception e) { entries=null; failure=Catalog.describe(e); }
            final String reason=failure;
            final java.util.List<String> rows=entries;
            runOnUiThread(()->{
                if(!button.isAttachedToWindow()||isFinishing())return;
                button.setEnabled(true); button.setText(caption);
                if(rows==null || rows.isEmpty()) {
                    String hint=tab==0?" IPSViewConnect und die Freigabe der Views prüfen.":"";
                    new AlertDialog.Builder(this).setTitle(NAMES[tab])
                        .setMessage((reason==null?"Der Server meldet keine Einträge.":reason)+hint+
                            " Alternativ die ID direkt eintragen.")
                        .setPositiveButton("Erneut versuchen",(d,n)->button.performClick())
                        .setNegativeButton("Schließen",null).show();
                    return;
                }
                LinearLayout box=column();
                EditText search=new EditText(this);
                search.setHint("Name oder ID suchen"); search.setSingleLine();
                box.addView(search,MATCH_PARENT,WRAP_CONTENT);
                ListView list=new ListView(this);
                ArrayAdapter<String> adapter=new ArrayAdapter<>(this,android.R.layout.simple_list_item_1,
                    new java.util.ArrayList<>(rows));
                list.setAdapter(adapter);
                box.addView(list,MATCH_PARENT,Math.min(dp(420),getResources().getDisplayMetrics().heightPixels/2));
                AlertDialog dialog=new AlertDialog.Builder(this).setTitle(NAMES[tab]+" · "+rows.size()+" gefunden").setView(box)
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
                    String number=row.substring(row.lastIndexOf(' ')+1);
                    if(!value(id).equals(number)) id.setText(number);
                    selection.setText(row); dialog.dismiss();
                });
            });
        }).start();
    }
    abstract static class Change implements android.text.TextWatcher {
        public void beforeTextChanged(CharSequence s,int start,int count,int after){}
        public void onTextChanged(CharSequence s,int start,int before,int count){}
    }
    void settings() { settings(false); }
    void settings(boolean pickView) {
        menu(false);
        Button[] loaders=new Button[3];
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
        Spinner auth=new Spinner(this);
        auth.setAdapter(new ArrayAdapter<>(this,android.R.layout.simple_spinner_dropdown_item,
            new String[]{"RemoteAccess","ViewConnect","Benutzername und Kennwort"}));
        auth.setSelection(prefs.getInt("auth",1));
        EditText user=field("ipsUser","Benutzername der Verbindung",false);
        CheckBox client=new CheckBox(this);
        client.setText("Verbindung in IPSView verwalten (View, Anmeldung und Lizenz-E-Mail)");
        client.setChecked(prefs.getBoolean("clientSettings",false));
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
            Button load=loaders[i]=button(i==0?"Views suchen":"Liste laden",true,()->{});
            row.addView(load);
            if(i==0) {
                panel.addView(client);
                panel.addView(label("Für automatischen Start mit Passwort den Haken entfernen und die Anmeldung hier speichern.",14));
                panel.addView(auth,MATCH_PARENT,dp(50));
                panel.addView(user,MATCH_PARENT,WRAP_CONTENT);
            }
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
            if(i==0) {
                Runnable refresh=()->{
                    int visibility=client.isChecked()?View.GONE:View.VISIBLE;
                    auth.setVisibility(visibility);
                    user.setVisibility(auth.getSelectedItemPosition()==1?View.GONE:visibility);
                    row.setVisibility(visibility);
                    selection[0].setVisibility(visibility);
                    p.setVisibility(visibility);
                    if(client.isChecked()) { p.setText(""); clear[0].setChecked(false); }
                    clear[0].setVisibility(get("secret0").isEmpty()?View.GONE:visibility);
                };
                auth.setOnItemSelectedListener(new AdapterView.OnItemSelectedListener(){
                    public void onNothingSelected(AdapterView<?> v) {}
                    public void onItemSelected(AdapterView<?> v,View view,int pos,long id) {
                        refresh.run();
                        if(pos!=prefs.getInt("auth",1)) p.setHint("Passwort für neue Anmeldung eingeben");
                    }
                });
                user.addTextChangedListener(new Change(){
                    public void afterTextChanged(android.text.Editable e) { p.setHint("Passwort für neue Anmeldung eingeben"); }
                });
                client.setOnCheckedChangeListener((button,checked)->refresh.run());
                refresh.run();
            }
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
        if(pickView) loaders[0].post(()->loaders[0].performClick());
        d.getButton(AlertDialog.BUTTON_POSITIVE).setOnClickListener(v->{
            String base=value(shared);
            SharedPreferences.Editor edit=prefs.edit().putString("shared",base).putBoolean("clientSettings",client.isChecked());
            int method=client.isChecked()?prefs.getInt("auth",1):auth.getSelectedItemPosition();
            String username=client.isChecked()?get("ipsUser"):method==1?"":value(user);
            boolean accountChanged=method!=prefs.getInt("auth",1)||!username.equals(get("ipsUser"));
            edit.putInt("auth",method).putString("ipsUser",username);
            boolean[] reload=new boolean[3];
            boolean any=false;
            try {
                Address.target(base,"","",0);
                for(int i=0;i<3;i++) {
                    String own=value(url[i]),number=value(id[i]);
                    String target=Address.target(base,own,number,i);
                    boolean changed=!target.equals(get("target"+i))||(i==0 && accountChanged);
                    if(i==0 && !client.isChecked() && method!=1 && !target.isEmpty() &&
                       (username.isEmpty() || (pass[i].length()==0 && (changed || get("secret0").isEmpty() || clear[i].isChecked())))) {
                        tabs.check(1); toast("Bitte Benutzername und Passwort für IPSView eintragen."); return;
                    }
                    any|=!target.isEmpty();
                    int mode=i==0?0:resolution[i].getSelectedItemPosition();
                    String password=pass[i].getText().toString();
                    if(!password.isEmpty() && (target.isEmpty()||clear[i].isChecked())) {
                        tabs.check(i+1); toast("Server angeben und Passwortlöschung abwählen."); return;
                    }
                    if(clear[i].isChecked()||changed) edit.remove("secret"+i);
                    if(!password.isEmpty()) edit.putString("secret"+i,Vault.seal(secretKey(i,target,method,username),password));
                    reload[i]=(i==0 && client.isChecked()!=prefs.getBoolean("clientSettings",false))||changed||!password.isEmpty()||clear[i].isChecked()||mode!=prefs.getInt("mode"+i,0);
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

            int selected=tabs.getCheckedRadioButtonId()-1;
            if(selected>=0 && !get("target"+selected).isEmpty()) first=selected;
            d.dismiss(); render(); menu(false);
            if(!pickView && needsView() && reload[0]) {
                settings(true);
            }
        });
    }
    void toast(String message) { Toast.makeText(this,message,Toast.LENGTH_LONG).show(); }
    static String secretKey(int i,String target,int method,String username) {
        String key=i+"|"+target;
        return i==0 && method!=1 ? key+"|"+method+"|"+username : key;
    }
    class Pane extends FrameLayout {
        final String target;
        final int index;
        WebView web;
        int delay=3000;
        final Runnable retry=this::load;
        private boolean zooming;
        private float span, centerX, centerY;

        // Intercept the second finger before the WebClient handles the pinch.
        // FrameLayout maps later single-finger touches through the child transform.
        @Override public boolean onInterceptTouchEvent(MotionEvent event) {
            if(event.getActionMasked()==MotionEvent.ACTION_DOWN) zooming=false;
            if(index==0 && web!=null && web.getVisibility()==VISIBLE && event.getPointerCount()>=2) {
                zooming=true;
                span=0;
                getParent().requestDisallowInterceptTouchEvent(true);
            }
            return zooming;
        }
        @Override public void requestDisallowInterceptTouchEvent(boolean disallow) {
            if(index!=0 || !disallow) super.requestDisallowInterceptTouchEvent(disallow);
        }
        @Override public boolean onTouchEvent(MotionEvent event) {
            if(!zooming || web==null) return super.onTouchEvent(event);
            int action=event.getActionMasked();
            if(event.getPointerCount()!=2 || action==MotionEvent.ACTION_POINTER_UP) {
                span=0;
                return true;
            }
            float x=(event.getX(0)+event.getX(1))/2, y=(event.getY(0)+event.getY(1))/2;
            float distance=(float)Math.hypot(event.getX(0)-event.getX(1),event.getY(0)-event.getY(1));
            if(span>1 && distance>1) {
                float old=web.getScaleX(), scale=Math.max(1f,Math.min(5f,old*distance/span));
                float dx=x-(centerX-web.getTranslationX())*scale/old;
                float dy=y-(centerY-web.getTranslationY())*scale/old;
                web.setScaleX(scale); web.setScaleY(scale);
                web.setTranslationX(Math.max(getWidth()*(1-scale),Math.min(0,dx)));
                web.setTranslationY(Math.max(getHeight()*(1-scale),Math.min(0,dy)));
            }
            span=distance; centerX=x; centerY=y;
            return true;
        }
        @Override protected void onSizeChanged(int w,int h,int oldW,int oldH) {
            super.onSizeChanged(w,h,oldW,oldH);
            resetZoom();
        }
        void resetZoom() {
            if(index!=0 || web==null) return;
            web.setScaleX(1); web.setScaleY(1);
            web.setTranslationX(0); web.setTranslationY(0);
            span=0;
        }
        Pane(int i) {
            super(MainActivity.this);
            index=i;
            boolean client=i==0 && prefs.getBoolean("clientSettings",false);
            target=client?get("target0").split("[?]",2)[0]:get("target"+i);
            if(target.isEmpty()) { message("Server einrichten",false); return; }
            web=new WebView(MainActivity.this);
            if(i==2 && androidx.webkit.WebViewFeature.isFeatureSupported(androidx.webkit.WebViewFeature.MULTI_PROFILE))
                androidx.webkit.WebViewCompat.setProfile(web,"WebFront");
            WebSettings s=web.getSettings();
            s.setJavaScriptEnabled(true);
            s.setDomStorageEnabled(true);
            s.setAllowFileAccess(false);
            s.setAllowContentAccess(false);
            int mode=prefs.getInt("mode"+i,0);
            s.setUseWideViewPort(true);
            s.setLoadWithOverviewMode(true);
            if(i==0) {
                web.setBackgroundColor(NAVY);
                web.setPivotX(0); web.setPivotY(0);
                Viewport.loadingBackground(web,target);
            }
            s.setSupportZoom(i!=0);
            s.setBuiltInZoomControls(i!=0);
            s.setDisplayZoomControls(false);
            CookieManager.getInstance().setAcceptThirdPartyCookies(web,i==0);
            web.setWebChromeClient(new WebChromeClient());
            web.setWebViewClient(new WebViewClient(){
                @Override public boolean shouldOverrideUrlLoading(WebView w,WebResourceRequest r) {
                    String scheme=r.getUrl().getScheme();
                    if(index==0 && !r.isForMainFrame() && ("data".equals(scheme) || "blob".equals(scheme) || "about".equals(scheme))) return false;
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
            addView(web,MATCH_PARENT,MATCH_PARENT);
            if(mode!=0 && !Viewport.install(web,target,mode))
                toast("Automatische Breite aktiv. Für feste Auflösungen Android System WebView aktualisieren.");
            String secret=client?"":get("secret"+i);
            if(!secret.isEmpty()) {
                try {
                    int method=i==0?prefs.getInt("auth",1):1;
                    String username=i==0?get("ipsUser"):"";
                    if(!Login.install(web,i,target,Vault.open(secretKey(i,target,method,username),secret),method,username))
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
            resetZoom();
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
        if(menuVisible()) { menu(false); return; }
        if(ready && pages[first].web!=null && pages[first].web.canGoBack()) {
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
