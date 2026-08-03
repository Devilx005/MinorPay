package com.wallet.gpayminor.security;

import io.jsonwebtoken.*;
import io.jsonwebtoken.security.Keys;
import jakarta.annotation.PostConstruct;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;

import java.nio.charset.StandardCharsets;
import java.security.Key;
import java.time.Instant;
import java.util.Date;

@Service
public class JwtService {

    private static final Logger logger = LoggerFactory.getLogger(JwtService.class);

    @Value("${app.security.jwt.secret-key}")
    private String SECRET_KEY;

    @Value("${app.security.jwt.access-token-expiration:900000}") // 15 minutes default
    private long ACCESS_TOKEN_EXPIRATION;

    @Value("${app.security.jwt.refresh-token-expiration:604800000}") // 7 days default
    private long REFRESH_TOKEN_EXPIRATION;

    private Key signingKey;

    @PostConstruct
    void init() {
        // SECURITY FIX: removed the hardcoded fallback secret that previously
        // lived in @Value(...:"my-very-secret-key-...") — a default secret
        // baked into source means anyone who reads the code (or the public
        // GitHub repo) can forge valid tokens if the real property is ever
        // unset. This now fails fast instead if the property is missing.
        if (SECRET_KEY == null || SECRET_KEY.length() < 32) {
            throw new IllegalStateException(
                    "app.security.jwt.secret-key must be set and at least 32 characters long");
        }
        signingKey = Keys.hmacShaKeyFor(SECRET_KEY.getBytes(StandardCharsets.UTF_8));
        logger.info("JwtService initialized (access token expiry: {}ms)", ACCESS_TOKEN_EXPIRATION);
    }

    private Key getSigningKey() {
        return signingKey;
    }

    public long getAccessTokenExpiry() {
        return ACCESS_TOKEN_EXPIRATION / 1000;
    }

    public long getRefreshTokenExpiry() {
        return REFRESH_TOKEN_EXPIRATION / 1000;
    }

    public String generateAccessToken(String username, String role) {
        Instant now = Instant.now();
        return Jwts.builder()
                .subject(username)
                .claim("role", role)
                .issuedAt(Date.from(now))
                .expiration(Date.from(now.plusMillis(ACCESS_TOKEN_EXPIRATION)))
                .signWith(getSigningKey())
                .compact();
    }

    public String generateRefreshToken(String username) {
        Instant now = Instant.now();
        return Jwts.builder()
                .subject(username)
                .issuedAt(Date.from(now))
                .expiration(Date.from(now.plusMillis(REFRESH_TOKEN_EXPIRATION)))
                .signWith(getSigningKey())
                .compact();
    }

    public String extractUsername(String token) {
        try {
            return Jwts.parser()
                    .verifyWith((javax.crypto.SecretKey) getSigningKey())
                    .build()
                    .parseSignedClaims(token)
                    .getPayload()
                    .getSubject();
        } catch (JwtException | IllegalArgumentException e) {
            logger.debug("Failed to extract username from token: {}", e.getMessage());
            return null;
        }
    }

    public String extractRole(String token) {
        try {
            Claims claims = Jwts.parser()
                    .verifyWith((javax.crypto.SecretKey) getSigningKey())
                    .build()
                    .parseSignedClaims(token)
                    .getPayload();
            return claims.get("role", String.class);
        } catch (ExpiredJwtException e) {
            // Still useful to know the role of an expired token in some flows,
            // but this is never logged with full claim contents anymore.
            return e.getClaims().get("role", String.class);
        } catch (JwtException | IllegalArgumentException e) {
            logger.debug("Failed to extract role from token: {}", e.getMessage());
            return null;
        }
    }

    public boolean isTokenValid(String token) {
        try {
            Claims claims = Jwts.parser()
                    .verifyWith((javax.crypto.SecretKey) getSigningKey())
                    .build()
                    .parseSignedClaims(token)
                    .getPayload();
            return claims.getExpiration().after(new Date());
        } catch (JwtException | IllegalArgumentException e) {
            logger.debug("Token validation failed: {}", e.getMessage());
            return false;
        }
    }

    public boolean isTokenValid(String token, String username) {
        String extractedUsername = extractUsername(token);
        return extractedUsername != null &&
                extractedUsername.equals(username) &&
                isTokenValid(token);
    }

    public Date extractExpiration(String token) {
        try {
            return Jwts.parser()
                    .verifyWith((javax.crypto.SecretKey) getSigningKey())
                    .build()
                    .parseSignedClaims(token)
                    .getPayload()
                    .getExpiration();
        } catch (JwtException e) {
            return null;
        }
    }

    public boolean isTokenExpired(String token) {
        Date expiration = extractExpiration(token);
        return expiration != null && expiration.before(new Date());
    }

    public long getTimeUntilExpiry(String token) {
        Date expiration = extractExpiration(token);
        if (expiration == null) return 0;
        long now = System.currentTimeMillis();
        return Math.max(0, (expiration.getTime() - now) / 1000);
    }

    public boolean willExpireWithin(String token, long minutes) {
        return getTimeUntilExpiry(token) < (minutes * 60);
    }
}