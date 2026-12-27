package de.mcvnet.symconvisuduo;

import java.net.URI;

final class Address {
    static final String[] PATH = {"/hook/ipsviewconnect/index.html", "/tile/", "/legacy/"};

    static String target(String shared, String custom, String id, int index) {
        String input = custom.isEmpty() ? shared : custom;
        if (input.isEmpty()) return "";
        boolean simple = !input.contains("://");
        URI u = URI.create(simple ? "http://" + input : input);
        if (u.getHost() == null || u.getUserInfo() != null || u.getPort() == 0 ||
            u.getPort() > 65535 || !u.getScheme().matches("(?i)https?") ||
            u.getQuery() != null || u.getFragment() != null)
            throw new IllegalArgumentException("Adresse ohne Zugangsdaten, ? oder # eingeben.");
        String path = u.getRawPath();
        if (path.isEmpty() || path.equals("/")) path = PATH[index];
        else if (custom.isEmpty()) throw new IllegalArgumentException("Eigene Pfade bitte beim jeweiligen Tab eintragen.");
        if (!id.isEmpty() && !id.matches("[1-9][0-9]{0,8}"))
            throw new IllegalArgumentException("Bitte eine gültige numerische ID eintragen.");
        return u.getScheme() + "://" + u.getRawAuthority() + (simple && u.getPort()<0 ? ":3777" : "")
            + path + (id.isEmpty() ? "" : (index == 0 ? "?View=" : "#") + id);
    }
}
