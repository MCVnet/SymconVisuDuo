package de.mcvnet.symconvisuduo;

import android.content.Context;
import android.view.*;
import android.webkit.WebView;

// WebView measures in physical pixels. Keep the requested CSS dimensions
// independent of display density and scale both drawing and touch together.
final class Viewport extends ViewGroup {
    static final String[] OPTIONS={"Automatisch","HD · 1280 × 720","Full HD · 1920 × 1080",
        "QHD · 2560 × 1440","UHD · 3840 × 2160"};
    static final int[] WIDTH={0,1280,1920,2560,3840};
    final WebView web;
    final int mode;
    Viewport(Context c,WebView web,int mode) {
        super(c);
        this.web=web;
        this.mode=mode;
        addView(web);
        web.setPivotX(0); web.setPivotY(0);
    }
    protected void onMeasure(int ws,int hs) {
        int w=MeasureSpec.getSize(ws),h=MeasureSpec.getSize(hs);
        setMeasuredDimension(w,h);
        int width=mode==0?w:Math.round(WIDTH[mode]*getResources().getDisplayMetrics().density);
        int height=mode==0?h:Math.round(width*9f/16);
        web.measure(MeasureSpec.makeMeasureSpec(width,MeasureSpec.EXACTLY),
            MeasureSpec.makeMeasureSpec(height,MeasureSpec.EXACTLY));
    }
    protected void onLayout(boolean changed,int l,int t,int r,int b) {
        int w=web.getMeasuredWidth(),h=web.getMeasuredHeight();
        if(w==0||h==0)return;
        float scale=Math.min((r-l)/(float)w,(b-t)/(float)h);
        web.setScaleX(scale); web.setScaleY(scale);
        int x=Math.round((r-l-w*scale)/2),y=Math.round((b-t-h*scale)/2);
        web.layout(x,y,x+w,y+h);
    }
}
