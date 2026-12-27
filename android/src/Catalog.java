package de.mcvnet.symconvisuduo;

import java.net.*;
import java.util.*;
import java.io.*;
import org.json.*;

final class Catalog {
    static final String[] METHODS={"IVC_ListViews","WFC_GetVisualizations","WFC_GetConfigurators"};
    static List<String> fetch(String target,int tab) throws Exception {
        URL url=new URL(new URL(target), tab==0?"/hook/ipsviewconnect/api/":"/api/");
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
            if(c.getResponseCode()!=200) throw new IOException();
            StringBuilder body=new StringBuilder();
            try(Reader in=new InputStreamReader(c.getInputStream(),"UTF-8")) {
                char[] buf=new char[4096];
                int n;
                while((n=in.read(buf))!=-1) {
                    body.append(buf,0,n);
                    if(body.length()>2097152) throw new IOException();
                }
            }
            JSONArray items=new JSONObject(body.toString()).getJSONArray("result");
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
