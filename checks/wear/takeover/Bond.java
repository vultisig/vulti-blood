// For two emulators: pairs them, as two people would who press yes. On each, as the system's user:  su 1000 app_process -cp bond.jar /system/bin Bond ADDRESS SECONDS [first]
// With `first` it asks for the pairing; without, it lets itself be found. Both say yes.
import android.bluetooth.*;
import android.content.Context;
public class Bond {
    public static void main(String[] a) { try { run(a); } catch (Throwable e) { e.printStackTrace(System.out); System.exit(2); } }
    static void run(String[] a) throws Exception {
        android.os.Looper.prepareMainLooper();
        Class.forName("android.app.ActivityThread").getMethod("initializeMainlineModules").invoke(null);
        Object t = Class.forName("android.app.ActivityThread").getMethod("systemMain").invoke(null);
        Context c = (Context) t.getClass().getMethod("getSystemContext").invoke(t);
        BluetoothAdapter b = c.getSystemService(BluetoothManager.class).getAdapter(); BluetoothDevice d = b.getRemoteDevice(a[0]); boolean first = a.length > 2;
        try { System.out.println("to be found: " + BluetoothAdapter.class.getMethod("setScanMode", int.class).invoke(b, 23)); } catch (Exception e) { System.out.println("not to be found: " + e); }
        System.out.println("waits for " + a[0]); long next = 0;
        for (long end = System.currentTimeMillis() + 1000L * Integer.parseInt(a[1]); System.currentTimeMillis() < end; Thread.sleep(200)) {
            int s = d.getBondState();
            if (s == BluetoothDevice.BOND_BONDED) { System.out.println("bonded"); System.exit(0); }
            if (s == BluetoothDevice.BOND_BONDING && d.setPairingConfirmation(true)) System.out.println("said yes");
            if (first && s == BluetoothDevice.BOND_NONE && System.currentTimeMillis() > next) { next = System.currentTimeMillis() + 10000; System.out.println("asked: " + d.createBond()); }
        }
        System.out.println("no pairing"); System.exit(1);
    }
}
