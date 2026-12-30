/** One version of the app's engine, behind a door that knows no version's types. */
public interface Side {
    Object call(String op, Object... a) throws Exception;
}
