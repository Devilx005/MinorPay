package com.wallet.gpayminor.repository;

import com.wallet.gpayminor.model.Token;
import com.wallet.gpayminor.model.User;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;
import java.util.Optional;

public interface TokenRepository extends JpaRepository<Token, Long> {
    Optional<Token> findByToken(String token);
    List<Token> findAllByUser(User user);
}
