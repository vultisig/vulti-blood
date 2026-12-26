package org.slf4j;

/** The part of slf4j that JmDNS 3.6.5 calls, saying nothing: written here so that no other jar is needed. */
public interface Logger {
    default boolean isDebugEnabled() { return false; }
    default boolean isTraceEnabled() { return false; }
    default void trace(String s, Object a) {}
    default void trace(String s, Object a, Object b) {}
    default void trace(String s, Object... a) {}
    default void debug(String s) {}
    default void debug(String s, Object a) {}
    default void debug(String s, Object a, Object b) {}
    default void debug(String s, Object... a) {}
    default void debug(String s, Throwable t) {}
    default void info(String s) {}
    default void info(String s, Throwable t) {}
    default void warn(String s) { say(s); }
    default void warn(String s, Object a) { say(s + " " + a); }
    default void warn(String s, Object a, Object b) { say(s + " " + a + " " + b); }
    default void warn(String s, Object... a) { say(s + " " + java.util.Arrays.toString(a)); }
    default void warn(String s, Throwable t) { say(s + " " + t); }
    /** What JmDNS finds wrong with a packet is a finding of the test. */
    static void say(String s) { System.err.println("jmdns warns: " + s); }
}
