package com.elections.promoter.common;

import com.elections.promoter.config.AppProperties;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.stereotype.Component;

/**
 * Reduces a phone number to a canonical digit string used to detect duplicates:
 * "+961 3 123 456", "00961-3-123456" and "03/123456" all become "3123456".
 */
@Component
public class PhoneNormalizer {

    private final String countryCode;

    @Autowired
    public PhoneNormalizer(AppProperties props) {
        this(props.phone() == null ? "" : props.phone().defaultCountryCode());
    }

    public PhoneNormalizer(String countryCode) {
        this.countryCode = countryCode == null ? "" : countryCode.replaceAll("\\D", "");
    }

    /**
     * Converts Arabic-Indic (٠-٩) and Persian (۰-۹) digits to ASCII, so numbers typed on an Arabic keyboard
     * are accepted, stored and compared like any other. Other characters are kept as typed.
     */
    public static String toAsciiDigits(String raw) {
        if (raw == null) {
            return null;
        }
        StringBuilder sb = new StringBuilder(raw.length());
        for (int i = 0; i < raw.length(); i++) {
            char c = raw.charAt(i);
            if (c >= '\u0660' && c <= '\u0669') {
                sb.append((char) ('0' + (c - '\u0660')));
            } else if (c >= '\u06F0' && c <= '\u06F9') {
                sb.append((char) ('0' + (c - '\u06F0')));
            } else {
                sb.append(c);
            }
        }
        return sb.toString().trim();
    }

    public String normalize(String raw) {
        if (raw == null) {
            return "";
        }
        String digits = toAsciiDigits(raw).replaceAll("\\D", "");
        if (digits.startsWith("00")) {
            digits = digits.substring(2);
        }
        if (!countryCode.isEmpty() && digits.startsWith(countryCode) && digits.length() - countryCode.length() >= 6) {
            digits = digits.substring(countryCode.length());
        }
        digits = digits.replaceFirst("^0+", "");
        return digits;
    }

    public boolean isValid(String raw) {
        if (raw == null) {
            return false;
        }
        String ascii = toAsciiDigits(raw);
        String digits = ascii.replaceAll("\\D", "");
        return digits.length() >= 6 && digits.length() <= 15 && ascii.matches("[0-9+()\\-./ ]+");
    }
}
