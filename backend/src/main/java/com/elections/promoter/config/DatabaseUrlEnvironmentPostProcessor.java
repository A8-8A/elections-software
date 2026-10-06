package com.elections.promoter.config;

import org.springframework.boot.SpringApplication;
import org.springframework.boot.env.EnvironmentPostProcessor;
import org.springframework.core.Ordered;
import org.springframework.core.env.ConfigurableEnvironment;
import org.springframework.core.env.MapPropertySource;

import java.net.URI;
import java.net.URLDecoder;
import java.nio.charset.StandardCharsets;
import java.util.Arrays;
import java.util.HashMap;
import java.util.Map;
import java.util.stream.Collectors;

/**
 * Lets DATABASE_URL be given exactly as Neon (or Render/Heroku) shows it:
 * {@code postgresql://user:password@host/db?sslmode=require}. It is converted to a JDBC URL, and the
 * username/password embedded in it are used unless DATABASE_USERNAME / DATABASE_PASSWORD are set.
 */
public class DatabaseUrlEnvironmentPostProcessor implements EnvironmentPostProcessor, Ordered {

    @Override
    public void postProcessEnvironment(ConfigurableEnvironment env, SpringApplication application) {
        String url = env.getProperty("DATABASE_URL");
        Map<String, Object> props = convert(url);
        if (props.isEmpty()) {
            return;
        }
        if (env.containsProperty("DATABASE_USERNAME")) {
            props.remove("spring.datasource.username");
        }
        if (env.containsProperty("DATABASE_PASSWORD")) {
            props.remove("spring.datasource.password");
        }
        env.getPropertySources().addFirst(new MapPropertySource("databaseUrl", props));
    }

    /** Returns the spring.datasource.* properties for a postgres:// URL, or an empty map for anything else. */
    static Map<String, Object> convert(String url) {
        Map<String, Object> props = new HashMap<>();
        if (url == null || !(url.startsWith("postgres://") || url.startsWith("postgresql://"))) {
            return props;
        }
        URI uri = URI.create(url.trim());
        StringBuilder jdbc = new StringBuilder("jdbc:postgresql://").append(uri.getHost());
        if (uri.getPort() > 0) {
            jdbc.append(':').append(uri.getPort());
        }
        jdbc.append(uri.getRawPath() == null || uri.getRawPath().isEmpty() ? "/" : uri.getRawPath());
        if (uri.getRawQuery() != null) {
            // libpq-only options such as channel_binding are not understood by the JDBC driver.
            String query = Arrays.stream(uri.getRawQuery().split("&"))
                    .filter(p -> !p.isBlank() && !p.startsWith("channel_binding="))
                    .collect(Collectors.joining("&"));
            if (!query.isEmpty()) {
                jdbc.append('?').append(query);
            }
        }
        props.put("spring.datasource.url", jdbc.toString());
        String userInfo = uri.getRawUserInfo();
        if (userInfo != null) {
            int colon = userInfo.indexOf(':');
            String user = colon >= 0 ? userInfo.substring(0, colon) : userInfo;
            props.put("spring.datasource.username", URLDecoder.decode(user, StandardCharsets.UTF_8));
            if (colon >= 0) {
                props.put("spring.datasource.password",
                        URLDecoder.decode(userInfo.substring(colon + 1), StandardCharsets.UTF_8));
            }
        }
        return props;
    }

    @Override
    public int getOrder() {
        return Ordered.LOWEST_PRECEDENCE;
    }
}
