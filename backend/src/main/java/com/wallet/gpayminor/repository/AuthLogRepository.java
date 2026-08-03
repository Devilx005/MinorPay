package com.wallet.gpayminor.repository;

import com.wallet.gpayminor.model.AuthLog;
import org.springframework.data.jpa.repository.JpaRepository;

public interface AuthLogRepository extends JpaRepository<AuthLog, Long> {
}
