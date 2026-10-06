package com.elections.promoter.voter;

import java.util.Locale;

public enum YearOfStudy {
    UNKNOWN("Unknown"),
    FIRST("First"),
    SECOND("Second"),
    THIRD("Third"),
    FOURTH("Fourth"),
    FIFTH("Fifth");

    private final String label;

    YearOfStudy(String label) {
        this.label = label;
    }

    public String getLabel() {
        return label;
    }

    /** Lenient parser for spreadsheet imports: accepts "2", "2nd", "second", "Year 2", ... */
    public static YearOfStudy parse(String raw) {
        if (raw == null) {
            return UNKNOWN;
        }
        String s = raw.trim().toLowerCase(Locale.ROOT);
        if (s.isEmpty()) {
            return UNKNOWN;
        }
        for (YearOfStudy y : values()) {
            if (y.name().equalsIgnoreCase(s) || y.label.equalsIgnoreCase(s)) {
                return y;
            }
        }
        String digits = s.replaceAll("\\D", "");
        if (digits.length() == 1) {
            int n = digits.charAt(0) - '0';
            if (n >= 1 && n <= 5) {
                return values()[n];
            }
        }
        for (YearOfStudy y : values()) {
            if (y != UNKNOWN && s.contains(y.name().toLowerCase(Locale.ROOT))) {
                return y;
            }
        }
        return UNKNOWN;
    }
}
