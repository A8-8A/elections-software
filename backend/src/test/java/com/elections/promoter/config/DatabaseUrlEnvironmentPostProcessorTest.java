package com.elections.promoter.config;

import org.junit.jupiter.api.Test;

import java.util.Map;

import static org.assertj.core.api.Assertions.assertThat;

class DatabaseUrlEnvironmentPostProcessorTest {

    @Test
    void convertsNeonConnectionString() {
        Map<String, Object> p = DatabaseUrlEnvironmentPostProcessor.convert(
                "postgresql://neondb_owner:p%40ss@ep-cool-1.eu-central-1.aws.neon.tech/neondb?sslmode=require&channel_binding=require");
        assertThat(p.get("spring.datasource.url"))
                .isEqualTo("jdbc:postgresql://ep-cool-1.eu-central-1.aws.neon.tech/neondb?sslmode=require");
        assertThat(p.get("spring.datasource.username")).isEqualTo("neondb_owner");
        assertThat(p.get("spring.datasource.password")).isEqualTo("p@ss");
    }

    @Test
    void keepsPortAndIgnoresJdbcUrls() {
        assertThat(DatabaseUrlEnvironmentPostProcessor.convert("postgres://u:p@localhost:5433/db").get("spring.datasource.url"))
                .isEqualTo("jdbc:postgresql://localhost:5433/db");
        assertThat(DatabaseUrlEnvironmentPostProcessor.convert("jdbc:postgresql://localhost/db")).isEmpty();
        assertThat(DatabaseUrlEnvironmentPostProcessor.convert(null)).isEmpty();
    }
}
