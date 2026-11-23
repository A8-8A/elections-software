package com.elections.promoter.security;

import com.elections.promoter.config.AppProperties;
import io.jsonwebtoken.Claims;
import io.jsonwebtoken.JwtException;
import io.jsonwebtoken.Jwts;
import io.jsonwebtoken.security.Keys;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.stereotype.Service;

import javax.crypto.SecretKey;
import java.nio.charset.StandardCharsets;
import java.security.SecureRandom;
import java.time.Duration;
import java.time.Instant;
import java.util.Date;
import java.util.Optional;
import java.util.UUID;

@Service
public class JwtService {

    private static final Logger log = LoggerFactory.getLogger(JwtService.class);
    /** Changed in V5 (accounts were renumbered), so sessions issued before it are no longer accepted. */
    private static final String ISSUER = "promoter-platform-v2";

    private final SecretKey key;
    private final Duration ttl;

    public JwtService(AppProperties props) {
        String secret = props.jwt().secret();
        if (secret == null || secret.isBlank()) {
            // Still secure, but every restart/redeploy signs everyone out, so a fixed secret should be configured.
            log.warn("JWT_SECRET is not set: using a random secret. Users will be signed out on every restart. "
                    + "Set JWT_SECRET to 32+ random characters (e.g. `openssl rand -base64 48`).");
            byte[] random = new byte[64];
            new SecureRandom().nextBytes(random);
            this.key = Keys.hmacShaKeyFor(random);
        } else if (secret.getBytes(StandardCharsets.UTF_8).length < 32) {
            throw new IllegalStateException("JWT_SECRET is too short: it must be at least 32 characters "
                    + "(generate one with `openssl rand -base64 48`)");
        } else {
            this.key = Keys.hmacShaKeyFor(secret.getBytes(StandardCharsets.UTF_8));
        }
        this.ttl = Duration.ofHours(props.jwt().ttlHours());
    }

    public Duration getTtl() {
        return ttl;
    }

    public String issue(Role role, Long subjectId) {
        Instant now = Instant.now();
        return Jwts.builder()
                .id(UUID.randomUUID().toString())
                .issuer(ISSUER)
                .subject(String.valueOf(subjectId))
                .claim("role", role.name())
                .issuedAt(Date.from(now))
                .expiration(Date.from(now.plus(ttl)))
                .signWith(key, Jwts.SIG.HS256)
                .compact();
    }

    public record TokenData(Role role, Long subjectId) {}

    public Optional<TokenData> parse(String token) {
        try {
            Claims claims = Jwts.parser()
                    .verifyWith(key)
                    .requireIssuer(ISSUER)
                    .build()
                    .parseSignedClaims(token)
                    .getPayload();
            return Optional.of(new TokenData(Role.valueOf(claims.get("role", String.class)),
                    Long.valueOf(claims.getSubject())));
        } catch (JwtException | IllegalArgumentException e) {
            return Optional.empty();
        }
    }
}
