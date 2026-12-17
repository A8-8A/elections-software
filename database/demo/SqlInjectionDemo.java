import java.sql.Connection;
import java.sql.DriverManager;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.sql.Statement;
import java.util.List;

/**
 * SQL injection, live: the same searches and the same login check written twice against the real database.
 *   - VULNERABLE: user input is concatenated into the SQL text and run with a plain Statement.
 *   - SAFE:       the SQL text is fixed and the input is bound as a parameter of a PreparedStatement,
 *                 which is what the application does everywhere (Spring Data JPA uses PreparedStatement).
 *
 * This file is a teaching demo and is NOT part of the application: the backend contains no concatenated SQL.
 * The vulnerable queries run in a READ-ONLY transaction that is always rolled back, so even the attack that
 * tries to delete data cannot change anything.
 *
 * Run (after database/01..07 and one backend build, which downloads the PostgreSQL driver):
 *   java -cp ~/.m2/repository/org/postgresql/postgresql/42.7.11/postgresql-42.7.11.jar \
 *        database/demo/SqlInjectionDemo.java
 *   Optional: one argument = your own search text, e.g.  "x' OR 'a'='a"
 *   Connection: DB_URL (default jdbc:postgresql://localhost:5432/elections), DB_USER (postgres), DB_PASSWORD (postgres)

 */
public class SqlInjectionDemo {

    public static void main(String[] args) throws SQLException {
        String url = env("DB_URL", "jdbc:postgresql://localhost:5432/elections");
        try (Connection db = DriverManager.getConnection(url, env("DB_USER", "postgres"), env("DB_PASSWORD", "postgres"))) {
            db.setAutoCommit(false);

            if (args.length > 0) {                       // try your own input
                compareSearch(db, "Your input", args[0]);
                return;
            }

            title("1. Searching voters by name");
            compareSearch(db, "Normal input", "Lynn Harb");
            compareSearch(db, "Attack: always-true condition", "x' OR '1'='1");
            compareSearch(db, "Attack: UNION reads another table", "x' UNION SELECT email, account_type FROM accounts ORDER BY 2, 1 --");
            compareSearch(db, "Attack: a second statement (DELETE)", "x'; DELETE FROM follow_ups; --");

            title("2. Signing in (email + password)");
            compareLogin(db, "Right password", "rana.khoury@campaign.lb", "Admin-Pass-2026");
            compareLogin(db, "Wrong password", "rana.khoury@campaign.lb", "guess");
            compareLogin(db, "Attack: comment out the password check", "rana.khoury@campaign.lb') --", "anything");
            compareLogin(db, "Attack: any account, no email or password", "') OR 1=1 --", "anything");
        }
    }

    // ------------------------------------------------------------------------------------------------
    // VULNERABLE: the input becomes part of the SQL text.
    // ------------------------------------------------------------------------------------------------
    static List<String> searchUnsafe(Connection db, String name) throws SQLException {
        String sql = "SELECT full_name, phone FROM voters WHERE full_name = '" + name + "'";   // DON'T
        System.out.println("    unsafe SQL sent: " + sql);
        return readOnly(db, () -> {
            try (Statement st = db.createStatement()) {
                st.execute(sql);                                    // runs EVERY statement in the text
                try (ResultSet rs = st.getResultSet()) {
                    return rows(rs);
                }
            }
        });
    }

    static boolean loginUnsafe(Connection db, String email, String password) throws SQLException {
        String sql = "SELECT account_id FROM accounts WHERE lower(email) = lower('" + email + "')"
                   + " AND password_hash = crypt('" + password + "', password_hash)";        // DON'T
        System.out.println("    unsafe SQL sent: " + sql);
        return readOnly(db, () -> {
            try (Statement st = db.createStatement(); ResultSet rs = st.executeQuery(sql)) {
                return rs.next();
            }
        });
    }

    // ------------------------------------------------------------------------------------------------
    // SAFE: fixed SQL text with "?" placeholders; the input is sent separately, as a value.
    // ------------------------------------------------------------------------------------------------
    static List<String> searchSafe(Connection db, String name) throws SQLException {
        String sql = "SELECT full_name, phone FROM voters WHERE full_name = ?";
        return readOnly(db, () -> {
            try (PreparedStatement ps = db.prepareStatement(sql)) {
                ps.setString(1, name);                              // bound as a value, never parsed as SQL
                try (ResultSet rs = ps.executeQuery()) {
                    return rows(rs);
                }
            }
        });
    }

    static boolean loginSafe(Connection db, String email, String password) throws SQLException {
        String sql = "SELECT account_id FROM accounts WHERE lower(email) = lower(?)"
                   + " AND password_hash = crypt(?, password_hash)";
        return readOnly(db, () -> {
            try (PreparedStatement ps = db.prepareStatement(sql)) {
                ps.setString(1, email);
                ps.setString(2, password);
                try (ResultSet rs = ps.executeQuery()) {
                    return rs.next();
                }
            }
        });
    }

    // ------------------------------------------------------------------------------------------------
    // Printing and helpers
    // ------------------------------------------------------------------------------------------------
    static void compareSearch(Connection db, String label, String input) {
        System.out.println();
        System.out.println("  " + label + ":  " + input);
        System.out.println("    VULNERABLE -> " + describe(() -> searchUnsafe(db, input)));
        System.out.println("    SAFE       -> " + describe(() -> searchSafe(db, input)));
    }

    static void compareLogin(Connection db, String label, String email, String password) {
        System.out.println();
        System.out.println("  " + label + ":  email = " + email + "   password = " + password);
        System.out.println("    VULNERABLE -> " + describe(() -> loginUnsafe(db, email, password) ? "SIGNED IN" : "refused"));
        System.out.println("    SAFE       -> " + describe(() -> loginSafe(db, email, password) ? "SIGNED IN" : "refused"));
    }

    static String describe(Query<?> q) {
        try {
            Object r = q.run();
            if (r instanceof List<?> list) {
                if (list.isEmpty()) {
                    return "0 rows";
                }
                StringBuilder sb = new StringBuilder(list.size() + " row(s)");
                list.stream().limit(5).forEach(x -> sb.append("\n                    ").append(x));
                if (list.size() > 5) {
                    sb.append("\n                    ... ").append(list.size() - 5).append(" more");
                }
                return sb.toString();
            }
            return String.valueOf(r);
        } catch (SQLException e) {
            return "database error: " + e.getMessage().lines().findFirst().orElse("");
        }
    }

    static List<String> rows(ResultSet rs) throws SQLException {
        List<String> out = new java.util.ArrayList<>();
        if (rs == null) {
            return out;
        }
        while (rs.next()) {
            out.add(rs.getString(1) + " | " + rs.getString(2));
        }
        return out;
    }

    /** Runs the work in a read-only transaction and always rolls it back: the demo never changes data. */
    static <T> T readOnly(Connection db, Query<T> work) throws SQLException {
        try (Statement st = db.createStatement()) {
            st.execute("SET TRANSACTION READ ONLY");
        }
        try {
            return work.run();
        } finally {
            db.rollback();
        }
    }

    interface Query<T> {
        T run() throws SQLException;
    }

    static void title(String t) {
        System.out.println();
        System.out.println("=== " + t + " ===");
    }

    static String env(String name, String fallback) {
        String v = System.getenv(name);
        return v == null || v.isBlank() ? fallback : v;
    }
}
