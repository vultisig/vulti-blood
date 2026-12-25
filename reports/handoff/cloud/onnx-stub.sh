#!/bin/bash
# onnx-stub.sh <worktree> : a stand-in for ONNX Runtime's .aar, for Android's JVM unit tests on a machine that may not
# build the real one (scripts/build-onnxruntime.sh clones GitHub and uses PyPI and the NDK). It has the names PaddleOcr.kt
# compiles against and nothing else: every call throws. bindings/android is ignored by git. NEVER build an app with it.
set -e
W=$1; out=$W/bindings/android/onnxruntime-android-1.32.0-ocr.aar
[ -f "$out" ] && exit 0
. /opt/vt/env.sh
t=$(mktemp -d); mkdir -p "$t/src/ai/onnxruntime" "$t/c" "$t/aar" "$W/bindings/android"; cd "$t/src/ai/onnxruntime"
X='{ throw new UnsupportedOperationException("ONNX Runtime stand-in"); }'
cat > OrtEnvironment.java <<J
package ai.onnxruntime;
public final class OrtEnvironment implements AutoCloseable {
  public static OrtEnvironment getEnvironment() $X
  public void setTelemetry(boolean on) throws OrtException $X
  public OrtSession createSession(byte[] model, OrtSession.SessionOptions o) throws OrtException $X
  public void close() {}
}
J
cat > OrtException.java <<J
package ai.onnxruntime;
public class OrtException extends Exception { public OrtException(String s) { super(s); } }
J
cat > OnnxValue.java <<J
package ai.onnxruntime;
public interface OnnxValue extends AutoCloseable { void close(); }
J
cat > TensorInfo.java <<J
package ai.onnxruntime;
public class TensorInfo { public long[] getShape() $X }
J
cat > OnnxTensor.java <<J
package ai.onnxruntime;
public class OnnxTensor implements OnnxValue {
  public static OnnxTensor createTensor(OrtEnvironment e, java.nio.FloatBuffer b, long[] shape) throws OrtException $X
  public java.nio.FloatBuffer getFloatBuffer() $X
  public TensorInfo getInfo() $X
  public void close() {}
}
J
cat > OrtSession.java <<J
package ai.onnxruntime;
public class OrtSession implements AutoCloseable {
  public static class SessionOptions implements AutoCloseable { public void close() {} }
  public static class Result implements AutoCloseable { public OnnxValue get(int i) $X public void close() {} }
  public java.util.Set<String> getInputNames() $X
  public Result run(java.util.Map<String, ? extends OnnxTensor> in) throws OrtException $X
  public void close() throws OrtException {}
}
J
javac -d "$t/c" --release 17 ./*.java
jar cf "$t/aar/classes.jar" -C "$t/c" .
echo '<manifest xmlns:android="http://schemas.android.com/apk/res/android" package="ai.onnxruntime.standin"/>' > "$t/aar/AndroidManifest.xml"
: > "$t/aar/R.txt"
(cd "$t/aar" && jar cfM "$out" AndroidManifest.xml classes.jar R.txt)
rm -rf "$t"; echo "stand-in: $out"
