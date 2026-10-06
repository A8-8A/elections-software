package com.elections.promoter.voter;

import java.util.Locale;

public enum Major {
    UNKNOWN("Unknown"),
    CHEMICAL("Chemical"),
    INDUSTRIAL("Industrial"),
    COMPUTER("Computer"),
    ELECTRICAL("Electrical"),
    MECHATRONICS("Mechatronics"),
    PETROLEUM("Petroleum"),
    MECHANICAL("Mechanical");

    private final String label;

    Major(String label) {
        this.label = label;
    }

    public String getLabel() {
        return label;
    }

    /** Lenient parser for spreadsheet imports: accepts "computer engineering", "CCE", "mech", ... */
    public static Major parse(String raw) {
        if (raw == null) {
            return UNKNOWN;
        }
        String s = raw.trim().toLowerCase(Locale.ROOT);
        if (s.isEmpty()) {
            return UNKNOWN;
        }
        // Order matters: "mechatronics" must be checked before "mechanical"/"mech".
        if (s.contains("mechatron")) return MECHATRONICS;
        if (s.contains("petrol")) return PETROLEUM;
        if (s.contains("chem")) return CHEMICAL;
        if (s.contains("indus")) return INDUSTRIAL;
        if (s.contains("comput") || s.equals("cce") || s.equals("coe") || s.equals("ce")) return COMPUTER;
        if (s.contains("electr") || s.equals("ee")) return ELECTRICAL;
        if (s.contains("mech")) return MECHANICAL;
        return UNKNOWN;
    }
}
