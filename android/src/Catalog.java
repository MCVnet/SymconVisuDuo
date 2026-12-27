package de.mcvnet.symconvisuduo;

import java.net.*;
import java.util.*;
import java.io.*;
import org.json.*;

final class Catalog {
    static final String[] METHODS={"IVC_ListViews","WFC_GetVisualizations","WFC_GetConfigurators"};
    static List<String> fetch(String target,int tab) throws Exception {
        URL base=new URL(target);
        if(tab==0 && !base.getPath().endsWith("/") && !base.getPath().contains("."))
            base=new URL(base,base.getPath()+"/");
        URL url=new URL(base,tab==0?"api/":"/api/");
        try { return request(url,tab); }
        catch(FileNotFoundException ex) {
            URL standard=new URL(base,"/hook/ipsviewconnect/api/");
            if(tab!=0 || standard.getPath().equals(url.getPath())) throw ex;
            return request(standard,tab);
        }
    }
    static String describe(Exception e) {
        if(e instanceof UnknownHostException) return "Servername nicht gefunden. Adresse oder IP prüfen.";
        if(e instanceof SocketTimeoutException) return "Der Server antwortet nicht rechtzeitig.";
        if(e instanceof javax.net.ssl.SSLException) return "HTTPS-Verbindung oder Zertifikat ungültig.";
        if(e instanceof FileNotFoundException) return "API nicht gefunden (HTTP 404).";
        if(e instanceof JSONException) return "Der Server hat keine gültige Liste geliefert.";
        if(e instanceof ProtocolException) return e.getMessage();
        return "Server nicht erreichbar. WLAN, Adresse und Port prüfen.";
    }
    private static List<String> request(URL url,int tab) throws Exception {
        HttpURLConnection c=(HttpURLConnection)url.openConnection();
        try {
            c.setInstanceFollowRedirects(false);
            c.setConnectTimeout(10000);
            c.setReadTimeout(10000);
            c.setRequestMethod("POST");
            c.setRequestProperty("Content-Type","application/json");
            c.setDoOutput(true);
            JSONObject query=new JSONObject().put("jsonrpc","2.0").put("id","1")
                .put("method",METHODS[tab]).put("params",new JSONArray());
            try(OutputStream out=c.getOutputStream()) { out.write(query.toString().getBytes("UTF-8")); }
            int status=c.getResponseCode();
            if(status==404) throw new FileNotFoundException();
            if(status!=200) throw new ProtocolException("HTTP "+status+
                (status==401||status==403?" – Zugriff verweigert.":" – Serveradresse prüfen."));
            StringBuilder body=new StringBuilder();
            try(Reader in=new InputStreamReader(c.getInputStream(),"UTF-8")) {
                char[] buf=new char[4096];
                int n;
                while((n=in.read(buf))!=-1) {
                    body.append(buf,0,n);
                    if(body.length()>2097152) throw new IOException();
                }
            }
            JSONObject response=new JSONObject(body.toString().trim());
            if(!response.isNull("error")) throw new ProtocolException("Der Server hat die Listenabfrage abgelehnt.");
            JSONArray items=response.getJSONArray("result");
            List<String> rows=new ArrayList<>();
            for(int j=0;j<items.length();j++) {
                JSONObject item=items.optJSONObject(j);
                if(item==null) continue;
                int id=item.optInt(tab==0?"viewID":"id");
                String name=item.optString(tab==0?"viewName":"title","").replaceFirst("\\.ipsView$","");
                if(id>0) rows.add((name.isEmpty()?"Ohne Namen":name)+" · "+id);
            }
            Collections.sort(rows,String.CASE_INSENSITIVE_ORDER);
            return rows;
        } finally { c.disconnect(); }
    }
}
