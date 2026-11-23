package com.elections.promoter.voter;

import java.util.Locale;

/** Major is free text. These helpers keep it tidy and group spellings that differ only in case or spacing. */
public final class Majors {

    public static final int MAX_LENGTH = 80;
    public static final String UNKNOWN_LABEL = "Unknown";

    private Majors() {}

    /** Trims and collapses spaces; empty, "unknown" and "-" become null. */
    public static String clean(String raw) {
        if (raw == null) {
            return null;
        }
        String s = raw.trim().replaceAll("\\s+", " ");
        if (s.isEmpty() || s.equalsIgnoreCase("unknown") || s.equals("-")) {
            return null;
        }
        return s.length() <= MAX_LENGTH ? s : s.substring(0, MAX_LENGTH);
    }

    /** Grouping key for statistics and filters: "Computer", " computer " and "COMPUTER" are the same major. */
    public static String key(String major) {
        String s = clean(major);
        return s == null ? "" : s.toLowerCase(Locale.ROOT);
    }
}
