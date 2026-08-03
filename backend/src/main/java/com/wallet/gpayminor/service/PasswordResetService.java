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

    @Autowired private PasswordResetTokenRepository tokenRepo;
    @Autowired private UserRepository userRepo;
    @Autowired private EmailService emailService;
    @Autowired private PasswordEncoder passwordEncoder;

    @Value("${frontend.reset-link:http://localhost:3000/reset-password?token=}")
    private String resetLinkBase;

    @Transactional
    public String createPasswordResetToken(User user) {
        cleanupTokensForUser(user);

        PasswordResetToken token = new PasswordResetToken();
        token.setUser(user);
        token.setToken(UUID.randomUUID().toString());
        token.setExpiryDate(LocalDateTime.now().plusMinutes(15));

        return tokenRepo.save(token).getToken();
    }

    // SECURITY FIX: this method previously created a token directly without
    // calling cleanupTokensForUser() first, unlike createPasswordResetToken().
    // Depending on which path a caller used, a user could end up with
    // multiple simultaneously-valid reset tokens, undermining the
    // "max 3 active tokens" rate limit enforced elsewhere. Now this just
    // delegates to the single token-creation path so there's one source of
    // truth.
    @Transactional
    public void sendResetEmail(String email) {
        User user = userRepo.findByEmail(email)
                .orElseThrow(() -> new IllegalArgumentException("Email not found"));

        String token = createPasswordResetToken(user);
        String link = resetLinkBase + token;
        emailService.sendEmail(email, "Password Reset", "Click to reset: <a href='" + link + "'>Reset Password</a>");
    }

    @Transactional
    public void resetPassword(String token, String newPassword) {
        PasswordResetToken resetToken = tokenRepo.findByToken(token)
                .orElseThrow(() -> new IllegalArgumentException("Invalid token"));

        if (resetToken.getExpiryDate().isBefore(LocalDateTime.now())) {
            tokenRepo.delete(resetToken);
            throw new IllegalArgumentException("Token expired");
        }

        User user = resetToken.getUser();
        user.setPassword(passwordEncoder.encode(newPassword));
        user.setFailedLoginAttempts(0);
        user.setAccountLocked(false);
        user.setLockTime(null);

        userRepo.save(user);
        tokenRepo.delete(resetToken);
    }

    public boolean isTokenValid(String token) {
        Optional<PasswordResetToken> tokenOpt = tokenRepo.findByToken(token);
        if (tokenOpt.isEmpty()) return false;

        PasswordResetToken resetToken = tokenOpt.get();
        boolean isValid = resetToken.getExpiryDate().isAfter(LocalDateTime.now());
        if (!isValid) {
            tokenRepo.delete(resetToken);
        }
        return isValid;
    }

    public User getUserFromToken(String token) {
        PasswordResetToken resetToken = tokenRepo.findByToken(token)
                .orElseThrow(() -> new IllegalArgumentException("Invalid token"));

        if (resetToken.getExpiryDate().isBefore(LocalDateTime.now())) {
            tokenRepo.delete(resetToken);
            throw new IllegalArgumentException("Token expired");
        }
        return resetToken.getUser();
    }

    @Transactional
    public void deleteToken(String token) {
        tokenRepo.findByToken(token).ifPresent(tokenRepo::delete);
    }

    public long getTokenRemainingMinutes(String token) {
        PasswordResetToken resetToken = tokenRepo.findByToken(token).orElse(null);
        if (resetToken == null) return 0;

        LocalDateTime expiry = resetToken.getExpiryDate();
        if (expiry.isBefore(LocalDateTime.now())) return 0;

        return java.time.Duration.between(LocalDateTime.now(), expiry).toMinutes();
    }

    @Transactional
    private void cleanupTokensForUser(User user) {
        tokenRepo.findAll().stream()
                .filter(token -> token.getUser().getId().equals(user.getId()))
                .forEach(tokenRepo::delete);
    }

    @Transactional
    public void cleanupExpiredTokens() {
        LocalDateTime now = LocalDateTime.now();
        tokenRepo.findAll().stream()
                .filter(token -> token.getExpiryDate().isBefore(now))
                .forEach(tokenRepo::delete);
    }

    public long countActiveTokensForUser(User user) {
        LocalDateTime now = LocalDateTime.now();
        return tokenRepo.findAll().stream()
                .filter(token -> token.getUser().getId().equals(user.getId()))
                .filter(token -> token.getExpiryDate().isAfter(now))
                .count();
    }

    public boolean hasExceededResetLimit(User user) {
        return countActiveTokensForUser(user) >= 3;
    }
}