package com.wallet.gpayminor.service;

import com.wallet.gpayminor.model.RefreshToken;
import com.wallet.gpayminor.model.User;
import com.wallet.gpayminor.repository.RefreshTokenRepository;
import com.wallet.gpayminor.repository.UserRepository;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Instant;
import java.util.Optional;
import java.util.UUID;

@Service
public class RefreshTokenService {

    @Value("${jwt.refresh.expiration.ms:604800000}") // default 7 days
    private Long refreshTokenDurationMs;

    private final RefreshTokenRepository refreshTokenRepo;
    private final UserRepository userRepo;

    public RefreshTokenService(RefreshTokenRepository repo, UserRepository userRepo) {
        this.refreshTokenRepo = repo;
        this.userRepo = userRepo;
    }

    @Transactional
    public RefreshToken createRefreshToken(User user) {
        // ✅ Delete existing token and flush to DB immediately
        refreshTokenRepo.deleteByUserUsername(user.getUsername());
        refreshTokenRepo.flush();

        RefreshToken token = new RefreshToken();
        token.setUser(user);
        token.setExpiryDate(Instant.now().plusMillis(refreshTokenDurationMs));
        token.setToken(UUID.randomUUID().toString());
        return refreshTokenRepo.save(token);
    }

    // ✅ MISSING METHOD: Verify refresh token
    public RefreshToken verifyRefreshToken(String token) {
        Optional<RefreshToken> refreshTokenOpt = refreshTokenRepo.findByToken(token);

        if (refreshTokenOpt.isEmpty()) {
            throw new RuntimeException("Refresh token not found");
        }

        RefreshToken refreshToken = refreshTokenOpt.get();

        // Check if token is expired using your existing method
        if (isTokenExpired(refreshToken)) {
            // Delete expired token
            refreshTokenRepo.delete(refreshToken);
            throw new RuntimeException("Refresh token expired");
        }

        return refreshToken;
    }

    public Optional<RefreshToken> findByToken(String token) {
        return refreshTokenRepo.findByToken(token);
    }

    public boolean isTokenExpired(RefreshToken token) {
        return token.getExpiryDate().isBefore(Instant.now());
    }

    @Transactional
    public void deleteByUser(User user) {
        refreshTokenRepo.deleteByUser(user);
    }

    // ✅ New method so controller can delete by username
    @Transactional
    public void deleteByUsername(String username) {
        refreshTokenRepo.deleteByUserUsername(username);
    }

    // ✅ ADDITIONAL HELPER METHODS (optional but useful)

    /**
     * Check if refresh token is valid without throwing exceptions
     */
    public boolean isRefreshTokenValid(String token) {
        try {
            verifyRefreshToken(token);
            return true;
        } catch (RuntimeException e) {
            return false;
        }
    }

    /**
     * Get remaining time until token expires (in seconds)
     */
    public long getTimeUntilExpiry(RefreshToken token) {
        Instant now = Instant.now();
        Instant expiry = token.getExpiryDate();

        if (expiry.isBefore(now)) {
            return 0; // Already expired
        }

        return expiry.getEpochSecond() - now.getEpochSecond();
    }

    /**
     * Refresh the refresh token (extend expiry date)
     */
    @Transactional
    public RefreshToken refreshRefreshToken(String token) {
        RefreshToken refreshToken = verifyRefreshToken(token);

        // Extend expiry date
        refreshToken.setExpiryDate(Instant.now().plusMillis(refreshTokenDurationMs));

        return refreshTokenRepo.save(refreshToken);
    }

    /**
     * Clean up expired tokens (can be called periodically)
     */
    @Transactional
    public void cleanupExpiredTokens() {
        // Find and delete all expired tokens
        refreshTokenRepo.deleteByExpiryDateBefore(Instant.now());
        System.out.println("🧹 Cleaned up expired refresh tokens");
    }

    /**
     * Get user from refresh token string
     */
    public User getUserFromRefreshToken(String token) {
        RefreshToken refreshToken = verifyRefreshToken(token);
        return refreshToken.getUser();
    }
}
