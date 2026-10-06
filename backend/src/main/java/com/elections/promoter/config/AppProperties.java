package com.elections.promoter.config;

import org.springframework.boot.context.properties.ConfigurationProperties;

import java.util.List;

@ConfigurationProperties(prefix = "app")
public record AppProperties(
        String frontendUrl,
        List<String> corsAllowedOrigins,
        Jwt jwt,
        Cookie cookie,
        Mail mail,
        Verification verification,
        Phone phone
) {
    public record Jwt(String secret, long ttlHours) {}

    public record Cookie(boolean secure) {}

    public record Mail(String from, String fromName, String brevoApiKey, String brevoApiUrl) {}

    public record Verification(long ttlHours) {}

    public record Phone(String defaultCountryCode) {}
}
