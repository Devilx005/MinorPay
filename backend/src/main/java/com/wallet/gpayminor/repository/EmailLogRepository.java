package com.wallet.gpayminor.repository;

import com.wallet.gpayminor.model.EmailLog;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;

public interface EmailLogRepository extends JpaRepository<EmailLog, Long> {

    // ✅ ESSENTIAL: Find recent emails (for admin monitoring)
    List<EmailLog> findTop10ByOrderByIdDesc();

    // ✅ NEW: Find recent 5 emails (for debug endpoint)
    List<EmailLog> findTop5ByOrderByIdDesc();

    // ✅ ESSENTIAL: Find failed emails (for debugging)
    List<EmailLog> findBySuccessOrderBySentAtDesc(boolean success);

    // ✅ ESSENTIAL: Count success/failure (for basic stats)
    long countBySuccess(boolean success);
}
