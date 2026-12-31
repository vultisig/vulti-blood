import com.vulti.desktop.platform.*; import com.vulti.desktop.platform.linux.*; import java.nio.file.*; import java.util.*;
/** For tpm.py. TpmReleased FOLDER COMMAND ...: the released app's own TpmKeys, from its jar. A folder stands for its SecretStore. zgen PEER | sign MESSAGE | pub */
public class TpmReleased {
  static String hex(byte[] b){ return HexFormat.of().formatHex(b); }
  public static void main(String[] a) throws Exception {
    Path d = Paths.get(a[0]);
    SecretStore st = (SecretStore) java.lang.reflect.Proxy.newProxyInstance(TpmReleased.class.getClassLoader(), new Class[]{SecretStore.class}, (p, m, x) -> {
      Path f = x == null ? null : d.resolve((String) x[0]);
      switch (m.getName()) { case "get": return Files.exists(f) ? Files.readAllBytes(f) : null; case "put": Files.write(f, (byte[]) x[1]); return null; case "delete": Files.deleteIfExists(f); return null; default: return null; } });
    var o = TpmKeys.Companion.open(st); var keys = o.getFirst(); var c = o.getSecond();
    for (int i = 1; i < a.length; i += 2) switch (a[i]) {
      case "pub": System.out.println(hex(c.getFirst().getPublicKey()) + " " + hex(c.getSecond().getPublicKey())); i--; break;
      case "zgen": { byte[] peer = HexFormat.of().parseHex(a[i+1]); System.out.println(hex(keys.use(c.getFirst(), (s, h) -> s.zgen(h, peer)))); break; }
      case "sign": { byte[] m = java.security.MessageDigest.getInstance("SHA-256").digest(HexFormat.of().parseHex(a[i+1])); System.out.println(hex(keys.use(c.getSecond(), (s, h) -> s.sign(h, m)))); break; }
    }
  }
}
