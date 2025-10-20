package com.wallet.gpayminor.security;

import io.jsonwebtoken.*;
import io.jsonwebtoken.security.Keys;
import io.jsonwebtoken.security.MacAlgorithm;
import jakarta.annotation.PostConstruct;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;

import java.nio.charset.StandardCharsets;
import java.security.Key;
import java.time.Instant;
import java.util.Date;

@Service
public class JwtService {

    @Value("${app.security.jwt.secret-key:my-very-secret-key-for-jwt-signing-which-should-be-long-and-secure}")
    private String SECRET_KEY;

    @Value("${app.security.jwt.access-token-expiration:900000}") // 15 minutes default
    private long ACCESS_TOKEN_EXPIRATION;

    @Value("${app.security.jwt.refresh-token-expiration:604800000}") // 7 days default
    private long REFRESH_TOKEN_EXPIRATION;

    private Key signingKey;

    @PostConstruct
    void init() {
        signingKey = Keys.hmacShaKeyFor(SECRET_KEY.getBytes(StandardCharsets.UTF_8));
        System.out.println("🔑 JwtService: Initialized with secret key length: " + SECRET_KEY.length());
        System.out.println("🔑 JwtService: Access token expiration: " + ACCESS_TOKEN_EXPIRATION + "ms");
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

    public long getAccessTokenExpirationMillis() {
        return ACCESS_TOKEN_EXPIRATION;
    }

    public long getRefreshTokenExpirationMillis() {
        return REFRESH_TOKEN_EXPIRATION;
    }

    // ✅ Generate access token with debug logging
    public String generateAccessToken(String username, String role) {
        try {
            System.out.println("🏗️ JwtService: Generating access token for user: " + username + ", role: " + role);
            Instant now = Instant.now();
            String token = Jwts.builder()
                    .subject(username)
                    .claim("role", role)
                    .issuedAt(Date.from(now))
                    .expiration(Date.from(now.plusMillis(ACCESS_TOKEN_EXPIRATION)))
                    .signWith(getSigningKey())
                    .compact();
            System.out.println("✅ JwtService: Generated access token length: " + token.length());
            return token;
        } catch (Exception e) {
            System.out.println("❌ JwtService: Error generating access token: " + e.getMessage());
            e.printStackTrace();
            throw e;
        }
    }

    // ✅ Generate refresh token
    public String generateRefreshToken(String username) {
        try {
            System.out.println("🏗️ JwtService: Generating refresh token for user: " + username);
            Instant now = Instant.now();
            String token = Jwts.builder()
                    .subject(username)
                    .issuedAt(Date.from(now))
                    .expiration(Date.from(now.plusMillis(REFRESH_TOKEN_EXPIRATION)))
                    .signWith(getSigningKey())
                    .compact();
            System.out.println("✅ JwtService: Generated refresh token length: " + token.length());
            return token;
        } catch (Exception e) {
            System.out.println("❌ JwtService: Error generating refresh token: " + e.getMessage());
            e.printStackTrace();
            throw e;
        }
    }

    // ✅ Enhanced extract username with comprehensive debug logging
    public String extractUsername(String token) {
        try {
            System.out.println("🔍 JwtService: Extracting username from token (length: " + token.length() + ")");
            System.out.println("🔍 JwtService: Token preview: " + token.substring(0, Math.min(50, token.length())) + "...");

            Claims claims = Jwts.parser()
                    .verifyWith((javax.crypto.SecretKey) getSigningKey())
                    .build()
                    .parseSignedClaims(token)
                    .getPayload();

            String username = claims.getSubject();
            System.out.println("👤 JwtService: Successfully extracted username: " + username);
            System.out.println("📋 JwtService: All claims: " + claims);
            return username;

        } catch (ExpiredJwtException e) {
            System.out.println("❌ JwtService: Token expired while extracting username: " + e.getMessage());
            System.out.println("❌ JwtService: Claims from expired token: " + e.getClaims());
            return null;
        } catch (UnsupportedJwtException e) {
            System.out.println("❌ JwtService: Unsupported JWT while extracting username: " + e.getMessage());
            return null;
        } catch (MalformedJwtException e) {
            System.out.println("❌ JwtService: Malformed JWT while extracting username: " + e.getMessage());
            return null;
        } catch (io.jsonwebtoken.security.SignatureException e) {
            System.out.println("❌ JwtService: Invalid signature while extracting username: " + e.getMessage());
            return null;
        } catch (JwtException e) {
            System.out.println("❌ JwtService: JWT Exception extracting username: " + e.getMessage());
            e.printStackTrace();
            return null;
        } catch (Exception e) {
            System.out.println("❌ JwtService: Unexpected error extracting username: " + e.getMessage());
            e.printStackTrace();
            return null;
        }
    }

    // ✅ Enhanced extract role with comprehensive debug logging
    public String extractRole(String token) {
        try {
            System.out.println("🎭 JwtService: Extracting role from token...");

            Claims claims = Jwts.parser()
                    .verifyWith((javax.crypto.SecretKey) getSigningKey())
                    .build()
                    .parseSignedClaims(token)
                    .getPayload();

            System.out.println("📋 JwtService: All claims: " + claims);
            System.out.println("📋 JwtService: Available claim keys: " + claims.keySet());

            String role = claims.get("role", String.class);
            System.out.println("🎭 JwtService: Successfully extracted role: " + role);
            return role;

        } catch (ExpiredJwtException e) {
            System.out.println("❌ JwtService: Token expired while extracting role: " + e.getMessage());
            System.out.println("❌ JwtService: Claims from expired token: " + e.getClaims());
            // Return role from expired token if needed for debugging
            String role = e.getClaims().get("role", String.class);
            System.out.println("🎭 JwtService: Role from expired token: " + role);
            return null;
        } catch (UnsupportedJwtException e) {
            System.out.println("❌ JwtService: Unsupported JWT while extracting role: " + e.getMessage());
            return null;
        } catch (MalformedJwtException e) {
            System.out.println("❌ JwtService: Malformed JWT while extracting role: " + e.getMessage());
            return null;
        } catch (io.jsonwebtoken.security.SignatureException e) {
            System.out.println("❌ JwtService: Invalid signature while extracting role: " + e.getMessage());
            return null;
        } catch (JwtException e) {
            System.out.println("❌ JwtService: JWT Exception extracting role: " + e.getMessage());
            e.printStackTrace();
            return null;
        } catch (Exception e) {
            System.out.println("❌ JwtService: Unexpected error extracting role: " + e.getMessage());
            e.printStackTrace();
            return null;
        }
    }

    // ✅ Enhanced token validation with comprehensive debug logging
    public boolean isTokenValid(String token) {
        try {
            System.out.println("✅ JwtService: Validating token...");
            System.out.println("✅ JwtService: Using secret key length: " + SECRET_KEY.length());

            Claims claims = Jwts.parser()
                    .verifyWith((javax.crypto.SecretKey) getSigningKey())
                    .build()
                    .parseSignedClaims(token)
                    .getPayload();

            System.out.println("📋 JwtService: Token claims: " + claims);
            System.out.println("⏰ JwtService: Token expiration: " + claims.getExpiration());
            System.out.println("⏰ JwtService: Current time: " + new Date());
            System.out.println("🆔 JwtService: Token subject: " + claims.getSubject());
            System.out.println("🎭 JwtService: Token role: " + claims.get("role"));

            boolean isValid = claims.getExpiration().after(new Date());
            System.out.println("✅ JwtService: Token validation result: " + isValid);

            if (!isValid) {
                System.out.println("🚨 Token expired: " + claims.getExpiration());
                long timeDiff = new Date().getTime() - claims.getExpiration().getTime();
                System.out.println("🚨 Token expired " + (timeDiff / 1000) + " seconds ago");
            }

            return isValid;

        } catch (ExpiredJwtException e) {
            System.out.println("🚨 Token expired during validation: " + e.getMessage());
            System.out.println("🚨 Expired token claims: " + e.getClaims());
            return false;
        } catch (UnsupportedJwtException e) {
            System.out.println("🚨 Unsupported JWT during validation: " + e.getMessage());
            return false;
        } catch (MalformedJwtException e) {
            System.out.println("🚨 Malformed JWT during validation: " + e.getMessage());
            return false;
        } catch (io.jsonwebtoken.security.SignatureException e) {
            System.out.println("🚨 Invalid JWT signature during validation: " + e.getMessage());
            System.out.println("🚨 This usually means the secret key doesn't match");
            return false;
        } catch (JwtException e) {
            System.out.println("🚨 JWT Exception during validation: " + e.getMessage());
            e.printStackTrace();
            return false;
        } catch (IllegalArgumentException e) {
            System.out.println("🚨 JWT claims string is empty: " + e.getMessage());
            return false;
        } catch (Exception e) {
            System.out.println("🚨 Unexpected JWT validation error: " + e.getMessage());
            e.printStackTrace();
            return false;
        }
    }

    // ✅ Extract expiration date
    public Date extractExpiration(String token) {
        try {
            return Jwts.parser()
                    .verifyWith((javax.crypto.SecretKey) getSigningKey())
                    .build()
                    .parseSignedClaims(token)
                    .getPayload()
                    .getExpiration();
        } catch (JwtException e) {
            System.out.println("❌ JwtService: Error extracting expiration: " + e.getMessage());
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
        long expiryTime = expiration.getTime();

        return Math.max(0, (expiryTime - now) / 1000);
    }

    public boolean isTokenValid(String token, String username) {
        String extractedUsername = extractUsername(token);
        return extractedUsername != null &&
                extractedUsername.equals(username) &&
                isTokenValid(token);
    }

    // ✅ Generate token with custom expiration
    public String generateTokenWithExpiration(String username, String role, long expirationMillis) {
        try {
            System.out.println("🏗️ JwtService: Generating custom token for user: " + username + ", role: " + role + ", expiration: " + expirationMillis + "ms");
            Instant now = Instant.now();
            String token = Jwts.builder()
                    .subject(username)
                    .claim("role", role)
                    .issuedAt(Date.from(now))
                    .expiration(Date.from(now.plusMillis(expirationMillis)))
                    .signWith(getSigningKey())
                    .compact();
            System.out.println("✅ JwtService: Generated custom token length: " + token.length());
            return token;
        } catch (Exception e) {
            System.out.println("❌ JwtService: Error generating custom token: " + e.getMessage());
            e.printStackTrace();
            throw e;
        }
    }

    // ✅ Extract all claims from token
    public Claims extractAllClaims(String token) {
        try {
            System.out.println("📋 JwtService: Extracting all claims from token...");
            Claims claims = Jwts.parser()
                    .verifyWith((javax.crypto.SecretKey) getSigningKey())
                    .build()
                    .parseSignedClaims(token)
                    .getPayload();
            System.out.println("📋 JwtService: Successfully extracted all claims: " + claims);
            return claims;
        } catch (JwtException e) {
            System.out.println("❌ JwtService: Error extracting all claims: " + e.getMessage());
            return null;
        }
    }

    public boolean willExpireWithin(String token, long minutes) {
        long remainingSeconds = getTimeUntilExpiry(token);
        return remainingSeconds < (minutes * 60);
    }
}
