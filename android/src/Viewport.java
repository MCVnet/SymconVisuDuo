package de.mcvnet.symconvisuduo;

import android.webkit.WebView;
import androidx.webkit.WebViewCompat;
import androidx.webkit.WebViewFeature;
import java.net.URI;
import java.util.Collections;

final class Viewport {
    static final String[] OPTIONS={"Automatisch","HD · 1280 px breit","Full HD · 1920 px breit",
        "QHD · 2560 px breit","UHD · 3840 px breit"};
    static final int[] WIDTH={0,1280,1920,2560,3840};

    // Keep the Android surface screen-sized. A UHD WebView scaled after layout
    // can exceed the GPU texture limit on high-density tablets.
    static void loadingBackground(WebView web,String target) {
        if(!WebViewFeature.isFeatureSupported(WebViewFeature.DOCUMENT_START_SCRIPT)) return;
        URI uri=URI.create(target);
        String script="(()=>{if(window!==top)return;const s=document.createElement('style');"+
            "s.textContent='html,body{background-color:#0c1729!important}';"+
            "function apply(){if(!document.documentElement)return;document.documentElement.appendChild(s);o.disconnect()}"+
            "const o=new MutationObserver(apply);o.observe(document,{childList:true});apply();"+
            "let n=0;const timer=setInterval(()=>{if(document.querySelector('flutter-view,flt-glass-pane,canvas')||++n>=100){"+
            "clearInterval(timer);setTimeout(()=>s.remove(),350)}},100)})();";
        WebViewCompat.addDocumentStartJavaScript(web,script,Collections.singleton(uri.getScheme()+"://"+uri.getRawAuthority()));
    }

    static boolean install(WebView web,String target,int mode) {
        if(!WebViewFeature.isFeatureSupported(WebViewFeature.DOCUMENT_START_SCRIPT)) return false;
        URI uri=URI.create(target);
        String origin=uri.getScheme()+"://"+uri.getRawAuthority();
        String script="(()=>{if(window!==top)return;"+
            "const content='width="+WIDTH[mode]+", user-scalable=yes';"+
            "function apply(){const head=document.head;if(!head)return;"+
            "const tags=head.querySelectorAll('meta[name=viewport i]');"+
            "if(!tags.length){const tag=document.createElement('meta');tag.name='viewport';"+
            "tag.content=content;head.appendChild(tag)}"+
            "for(const tag of tags)if(tag.content!==content)tag.content=content}"+
            "const observer=new MutationObserver(()=>{apply();if(document.head){"+
            "observer.disconnect();observer.observe(document.head,{childList:true,subtree:true,"+
            "attributes:true,attributeFilter:['content','name']})}});"+
            "observer.observe(document,{subtree:true,childList:true});apply()})();";
        WebViewCompat.addDocumentStartJavaScript(web,script,Collections.singleton(origin));
        return true;
    }
}
