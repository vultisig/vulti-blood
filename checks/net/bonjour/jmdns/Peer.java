import java.net.InetAddress;
import java.util.Map;
import javax.jmdns.JmDNS;
import javax.jmdns.ServiceEvent;
import javax.jmdns.ServiceInfo;
import javax.jmdns.ServiceListener;

/**
 * JmDNS as Vulti's desktop app calls it (Mdns.kt at 3f6bfc16), on 127.0.0.1:
 *   Peer advertise NAME PORT SECONDS [auto]   JmdnsAdvertiser, JmdnsSyncAdvertiser
 *   Peer browse SECONDS                       JmdnsSyncBrowser's listener, for every instance
 *   Peer list SECONDS                         JmdnsHubFinder's list()
 */
public class Peer {
    static final String TYPE = "_vulti._tcp.local.";

    static String line(ServiceInfo i) {
        String at = i.getInet4Addresses().length == 0 ? "-" : i.getInet4Addresses()[0].getHostAddress() + ":" + i.getPort();
        boolean auto = "1".equals(i.getPropertyString("auto"));
        return (auto && i.getName().matches("[0-9a-f]{16}") ? "sync " : auto ? "other " : "code ") + at + " " + i.getName();
    }

    static synchronized void say(String s) { System.out.println(s); System.out.flush(); }

    public static void main(String[] a) throws Exception {
        JmDNS m = JmDNS.create(InetAddress.getByName("127.0.0.1"), "vulti");
        if (a[0].equals("advertise")) {
            int port = Integer.parseInt(a[2]);
            ServiceInfo i = a.length > 4 ? ServiceInfo.create(TYPE, a[1], port, 0, 0, Map.of("auto", "1")) : ServiceInfo.create(TYPE, a[1], port, "");
            m.registerService(i);
            say("up " + i.getName());
            Thread.sleep(Long.parseLong(a[3]) * 1000);
            m.unregisterService(i);
        } else if (a[0].equals("list")) {
            for (ServiceInfo i : m.list(TYPE, Long.parseLong(a[1]) * 1000)) say("found " + line(i));
        } else {
            m.addServiceListener(TYPE, new ServiceListener() {
                public void serviceAdded(ServiceEvent e) { m.requestServiceInfo(e.getType(), e.getName(), 5000); }
                public void serviceRemoved(ServiceEvent e) { say("lost " + e.getName()); }
                public void serviceResolved(ServiceEvent e) { say("found " + line(e.getInfo())); }
            });
            Thread.sleep(Long.parseLong(a[1]) * 1000);
        }
        m.close();
        System.exit(0);
    }
}
