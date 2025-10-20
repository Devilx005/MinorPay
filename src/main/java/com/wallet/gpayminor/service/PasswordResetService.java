package com.wallet.gpayminor.service;

import com.wallet.gpayminor.model.PasswordResetToken;
import com.wallet.gpayminor.model.User;
import com.wallet.gpayminor.repository.PasswordResetTokenRepository;
import com.wallet.gpayminor.repository.UserRepository;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.LocalDateTime;
import java.util.Optional;
import java.util.UUID;

@Service
public class PasswordResetService {

    @Autowired
    private PasswordResetTokenRepository tokenRepo;

    @Autowired
    private UserRepository userRepo;

    @Autowired
    private EmailService emailService;

    @Autowired
    private PasswordEncoder passwordEncoder;

    @Value("${frontend.reset-link:http://localhost:3000/reset-password?token=}")
    private String resetLinkBase;

    // ✅ MISSING METHOD: Create password reset token (works with your minimal repository)
    // ✅ FIXED: Remove setCreatedAt line
    @Transactional
    public String createPasswordResetToken(User user) {
        // Manual cleanup: Find and delete existing tokens for this user
        cleanupTokensForUser(user);

        // Create new token
        PasswordResetToken token = new PasswordResetToken();
        token.setUser(user);
        token.setToken(UUID.randomUUID().toString());
        token.setExpiryDate(LocalDateTime.now().plusMinutes(15)); // 15 minutes expiry
        // ❌ REMOVE THIS LINE: token.setCreatedAt(LocalDateTime.now());

        PasswordResetToken savedToken = tokenRepo.save(token);

        System.out.println("🔑 Created password reset token for user: " + user.getUsername());
        return savedToken.getToken();
    }


    // ✅ Your existing method (keep as is)
    public void sendResetEmail(String email) {
        User user = userRepo.findByEmail(email)
                .orElseThrow(() -> new IllegalArgumentException("Email not found"));

        PasswordResetToken token = new PasswordResetToken();
        token.setUser(user);
        token.setToken(UUID.randomUUID().toString());
        token.setExpiryDate(LocalDateTime.now().plusMinutes(15));
        tokenRepo.save(token);

        String link = resetLinkBase + token.getToken();
        emailService.sendEmail(email, "Password Reset", "Click to reset: <a href='" + link + "'>Reset Password</a>");
    }

    // ✅ Your existing method (enhanced with better error handling)
    @Transactional
    public void resetPassword(String token, String newPassword) {
        PasswordResetToken resetToken = tokenRepo.findByToken(token)
                .orElseThrow(() -> new IllegalArgumentException("Invalid token"));

        if (resetToken.getExpiryDate().isBefore(LocalDateTime.now())) {
            // Delete expired token
            tokenRepo.delete(resetToken);
            throw new IllegalArgumentException("Token expired");
        }

        User user = resetToken.getUser();
        user.setPassword(passwordEncoder.encode(newPassword));

        // ✅ Enhanced: Reset account lock status when password is reset
        user.setFailedLoginAttempts(0);
        user.setAccountLocked(false);
        user.setLockTime(null);

        userRepo.save(user);

        // Delete used token
        tokenRepo.delete(resetToken);

        System.out.println("✅ Password reset successful for user: " + user.getUsername());
    }

    // ✅ NEW HELPER METHODS (all work with your minimal repository)

    /**
     * Check if token is valid
     */
    public boolean isTokenValid(String token) {
        try {
            Optional<PasswordResetToken> tokenOpt = tokenRepo.findByToken(token);
            if (tokenOpt.isEmpty()) {
                return false;
            }

            PasswordResetToken resetToken = tokenOpt.get();
            boolean isValid = resetToken.getExpiryDate().isAfter(LocalDateTime.now());

            // If expired, clean it up
            if (!isValid) {
                tokenRepo.delete(resetToken);
            }

            return isValid;
        } catch (Exception e) {
            System.err.println("⚠️ Error validating token: " + e.getMessage());
            return false;
        }
    }

    /**
     * Get user from reset token
     */
    public User getUserFromToken(String token) {
        PasswordResetToken resetToken = tokenRepo.findByToken(token)
                .orElseThrow(() -> new IllegalArgumentException("Invalid token"));

        if (resetToken.getExpiryDate().isBefore(LocalDateTime.now())) {
            tokenRepo.delete(resetToken);
            throw new IllegalArgumentException("Token expired");
        }

        return resetToken.getUser();
    }

    /**
     * Delete specific token
     */
    @Transactional
    public void deleteToken(String token) {
        Optional<PasswordResetToken> tokenOpt = tokenRepo.findByToken(token);
        if (tokenOpt.isPresent()) {
            tokenRepo.delete(tokenOpt.get());
            System.out.println("🗑️ Deleted password reset token");
        }
    }

    /**
     * Get remaining time for token in minutes
     */
    public long getTokenRemainingMinutes(String token) {
        try {
            PasswordResetToken resetToken = tokenRepo.findByToken(token)
                    .orElse(null);

            if (resetToken == null) {
                return 0; // Token not found
            }

            LocalDateTime now = LocalDateTime.now();
            LocalDateTime expiry = resetToken.getExpiryDate();

            if (expiry.isBefore(now)) {
                return 0; // Expired
            }

            return java.time.Duration.between(now, expiry).toMinutes();
        } catch (Exception e) {
            System.err.println("⚠️ Error calculating remaining time: " + e.getMessage());
            return 0;
        }
    }

    /**
     * Manual cleanup of tokens for a specific user
     */
    @Transactional
    private void cleanupTokensForUser(User user) {
        try {
            // Find all tokens and delete those belonging to this user
            tokenRepo.findAll().stream()
                    .filter(token -> token.getUser().getId().equals(user.getId()))
                    .forEach(tokenRepo::delete);

            System.out.println("🧹 Cleaned up existing tokens for user: " + user.getUsername());
        } catch (Exception e) {
            System.err.println("⚠️ Error during token cleanup: " + e.getMessage());
            // Don't fail the main operation if cleanup fails
        }
    }

    /**
     * Manual cleanup of all expired tokens (can be called periodically)
     */
    @Transactional
    public void cleanupExpiredTokens() {
        try {
            LocalDateTime now = LocalDateTime.now();

            // Find and delete all expired tokens
            long deletedCount = tokenRepo.findAll().stream()
                    .filter(token -> token.getExpiryDate().isBefore(now))
                    .peek(tokenRepo::delete)
                    .count();

            System.out.println("🧹 Cleaned up " + deletedCount + " expired password reset tokens");
        } catch (Exception e) {
            System.err.println("⚠️ Error during expired token cleanup: " + e.getMessage());
        }
    }

    /**
     * Count active tokens for a user (security check)
     */
    public long countActiveTokensForUser(User user) {
        try {
            LocalDateTime now = LocalDateTime.now();

            return tokenRepo.findAll().stream()
                    .filter(token -> token.getUser().getId().equals(user.getId()))
                    .filter(token -> token.getExpiryDate().isAfter(now))
                    .count();
        } catch (Exception e) {
            System.err.println("⚠️ Error counting active tokens: " + e.getMessage());
            return 0;
        }
    }

    /**
     * Check if user has too many active reset requests (rate limiting)
     */
    public boolean hasExceededResetLimit(User user) {
        long activeTokens = countActiveTokensForUser(user);
        return activeTokens >= 3; // Max 3 active reset tokens per user
    }
}
