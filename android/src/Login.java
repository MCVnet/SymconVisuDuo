package de.mcvnet.symconvisuduo;

import android.util.Base64;
import android.webkit.WebView;
import androidx.webkit.WebViewCompat;
import androidx.webkit.WebViewFeature;
import java.net.URI;
import java.nio.charset.StandardCharsets;
import java.util.Collections;
import org.json.JSONObject;

final class Login {
    static boolean install(WebView web,int tab,String target,String password,int method,String username) {
        if(!WebViewFeature.isFeatureSupported(WebViewFeature.DOCUMENT_START_SCRIPT)) return false;
        URI uri=URI.create(target);
        String origin=uri.getScheme()+"://"+uri.getRawAuthority();
        String guard="(()=>{const t=new URL("+JSONObject.quote(target)+");"+
            "if(self!==top||location.origin!==t.origin||location.pathname!==t.pathname"+
            "||location.search!==t.search||location.hash!==t.hash)return;";
        String script;
        if(tab==1) {
            script="let done=false;function fill(el){if(done||!el||el.tagName!=='INPUT'||"+
                "el.type!=='password'||el.value||location.hash!==t.hash)return;done=true;"+
                "Object.getOwnPropertyDescriptor(HTMLInputElement.prototype,'value').set.call(el,"+
                JSONObject.quote(password)+");el.dispatchEvent(new InputEvent('input',{bubbles:true,composed:true}));"+
                "setTimeout(()=>['keydown','keyup'].forEach(type=>el.dispatchEvent(new KeyboardEvent(type,"+
                "{key:'Enter',code:'Enter',keyCode:13,which:13,bubbles:true,composed:true}))),250)}"+
                "document.addEventListener('focusin',e=>{const el=e.composedPath()[0];setTimeout(()=>fill(el),150)},true);"+
                "let count=0;const timer=setInterval(()=>{fill(document.querySelector('input[type=password]'));"+
                "if(done||++count>80)clearInterval(timer)},250);";
        } else {
            String secret=tab==0?Base64.encodeToString(password.getBytes(StandardCharsets.UTF_8),Base64.NO_WRAP):password;
            String name=tab==0?"Pwd64":"password";
            // Add the client parameter only after the clean document request.
            script="const meta=document.createElement('meta');meta.name='referrer';meta.content='no-referrer';"+
                "function policy(){if(!document.documentElement)return false;document.documentElement.prepend(meta);return true}"+
                "if(!policy()){const obs=new MutationObserver(()=>{if(policy())obs.disconnect()});obs.observe(document,{childList:true})}"+
                "const clean=location.href;const clear=()=>{if(location.href===t.href)history.replaceState(history.state,'',clean)};"+
                (tab==0 && method!=1 ? "t.searchParams.set('User',"+JSONObject.quote(username)+");t.searchParams.set('Auth','"+method+"');" : "")+
                "t.searchParams.set('"+name+"',"+JSONObject.quote(secret)+");t.search=t.search.replaceAll('+','%20');history.replaceState(history.state,'',t.href);"+
                "addEventListener('pagehide',clear);setTimeout(clear,15000);";
        }
        WebViewCompat.addDocumentStartJavaScript(web,guard+script+"})();",Collections.singleton(origin));
        return true;
    }
}
