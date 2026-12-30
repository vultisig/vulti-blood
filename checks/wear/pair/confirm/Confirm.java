// For two emulators: says yes to every pairing request for some minutes, as the system does when a person presses it. Runs as the system's user:
//   su 1000 app_process -cp confirm.jar /system/bin Confirm OTHER-ADDRESS SECONDS
import android.bluetooth.*;
import android.content.Context;
public class Confirm {
    public static void main(String[] a) { try { run(a); } catch (Throwable e) { e.printStackTrace(System.out); System.exit(2); } }
    static void run(String[] a) throws Exception {
        android.os.Looper.prepareMainLooper();
        Class.forName("android.app.ActivityThread").getMethod("initializeMainlineModules").invoke(null);      // an app's process does this first
        Object t = Class.forName("android.app.ActivityThread").getMethod("systemMain").invoke(null);
        Context c = (Context) t.getClass().getMethod("getSystemContext").invoke(t);
        BluetoothDevice d = c.getSystemService(BluetoothManager.class).getAdapter().getRemoteDevice(a[0]);
        System.out.println("waiting for " + a[0]);
        for (long end = System.currentTimeMillis() + 1000L * Integer.parseInt(a[1]); System.currentTimeMillis() < end; Thread.sleep(300)) {
            if (d.getBondState() == BluetoothDevice.BOND_BONDED) { System.out.println("bonded"); System.exit(0); }
            if (d.getBondState() == BluetoothDevice.BOND_BONDING && d.setPairingConfirmation(true)) System.out.println("said yes");
        }
        System.out.println("no pairing"); System.exit(1);
    }
}
