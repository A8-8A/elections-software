package com.elections.promoter.config;

import org.springframework.boot.context.properties.ConfigurationProperties;

import java.util.List;

@ConfigurationProperties(prefix = "app")
public record AppProperties(
        List<String> corsAllowedOrigins,
        Jwt jwt,
        Cookie cookie,
        Phone phone
) {
    public record Jwt(String secret, long ttlHours) {}

    public record Cookie(boolean secure) {}

    public record Phone(String defaultCountryCode) {}
}
