package com.wallet.gpayminor.security;

import org.springframework.stereotype.Component;

import java.time.LocalDateTime;
import java.util.concurrent.ConcurrentHashMap;

@Component
public class LoginRateLimiter {

    private static final int MAX_ATTEMPTS = 5;
    private static final int BLOCK_DURATION_MINUTES = 15;

    private final ConcurrentHashMap<String, Attempt> ipAttempts = new ConcurrentHashMap<>();

    public boolean isBlocked(String ip) {
        Attempt attempt = ipAttempts.get(ip);
        if (attempt == null) return false;

        if (attempt.attempts >= MAX_ATTEMPTS) {
            if (LocalDateTime.now().isBefore(attempt.blockedUntil)) {
                return true;
            } else {
                ipAttempts.remove(ip); // reset after block duration
            }
        }
        return false;
    }

    public void recordFailedAttempt(String ip) {
        ipAttempts.compute(ip, (key, old) -> {
            if (old == null) return new Attempt(1, null);

            int attempts = old.attempts + 1;
            LocalDateTime blockedUntil = attempts >= MAX_ATTEMPTS
                    ? LocalDateTime.now().plusMinutes(BLOCK_DURATION_MINUTES)
                    : null;
            return new Attempt(attempts, blockedUntil);
        });
    }

    public void reset(String ip) {
        ipAttempts.remove(ip);
    }

    private record Attempt(int attempts, LocalDateTime blockedUntil) {}
}
