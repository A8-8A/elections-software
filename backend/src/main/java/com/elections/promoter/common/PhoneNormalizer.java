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

    public String normalize(String raw) {
        if (raw == null) {
            return "";
        }
        String digits = raw.replaceAll("\\D", "");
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
        String digits = raw == null ? "" : raw.replaceAll("\\D", "");
        return digits.length() >= 6 && digits.length() <= 15 && raw.matches("[0-9+()\\-./ ]+");
    }
}
