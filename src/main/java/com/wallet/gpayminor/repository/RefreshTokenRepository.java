package com.wallet.gpayminor.repository;

import com.wallet.gpayminor.model.RefreshToken;
import com.wallet.gpayminor.model.User;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.stereotype.Repository;
import org.springframework.transaction.annotation.Transactional;

import java.time.Instant;
import java.util.Optional;

@Repository
public interface RefreshTokenRepository extends JpaRepository<RefreshToken, Long> {

    Optional<RefreshToken> findByToken(String token);

    @Modifying
    @Transactional
    int deleteByUser(User user);

    @Modifying
    @Transactional
    void deleteByUserUsername(String username);

    // ✅ NEW: Delete expired tokens
    @Modifying
    @Transactional
    void deleteByExpiryDateBefore(Instant dateTime);

    // ✅ ALTERNATIVE: If the above doesn't work, use custom query
    @Modifying
    @Transactional
    @Query("DELETE FROM RefreshToken rt WHERE rt.expiryDate < :dateTime")
    void deleteExpiredTokens(@Param("dateTime") Instant dateTime);

    // ✅ Needed so we can force delete to hit DB before insert in service
    @Override
    void flush();
}
