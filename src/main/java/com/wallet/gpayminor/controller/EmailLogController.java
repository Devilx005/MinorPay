package com.wallet.gpayminor.controller;

import com.wallet.gpayminor.model.EmailLog;
import com.wallet.gpayminor.repository.EmailLogRepository;
import lombok.RequiredArgsConstructor;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.*;

import java.util.List;
import java.util.Map;

@RestController
@RequestMapping("/api/admin/email-logs")
@RequiredArgsConstructor
public class EmailLogController {

    private final EmailLogRepository emailLogRepository;

    /**
     * ✅ GET /api/admin/email-logs
     * Admin-only endpoint to view all email logs
     */
    @GetMapping
    @PreAuthorize("hasRole('ADMIN')")
    public ResponseEntity<List<EmailLog>> getAllLogs() {
        try {
            List<EmailLog> logs = emailLogRepository.findAll();
            return ResponseEntity.ok(logs);
        } catch (Exception e) {
            return ResponseEntity.status(500).body(null);
        }
    }

    /**
     * ✅ GET /api/admin/email-logs/recent
     * Admin-only endpoint to view recent email logs (last 10)
     */
    @GetMapping("/recent")
    @PreAuthorize("hasRole('ADMIN')")
    public ResponseEntity<List<EmailLog>> getRecentLogs() {
        try {
            List<EmailLog> recentLogs = emailLogRepository.findTop10ByOrderByIdDesc();
            return ResponseEntity.ok(recentLogs);
        } catch (Exception e) {
            return ResponseEntity.status(500).body(null);
        }
    }

    /**
     * ✅ GET /api/admin/email-logs/failed
     * Admin-only endpoint to view failed email attempts
     */
    @GetMapping("/failed")
    @PreAuthorize("hasRole('ADMIN')")
    public ResponseEntity<List<EmailLog>> getFailedLogs() {
        try {
            List<EmailLog> failedLogs = emailLogRepository.findBySuccessOrderBySentAtDesc(false);
            return ResponseEntity.ok(failedLogs);
        } catch (Exception e) {
            return ResponseEntity.status(500).body(null);
        }
    }

    /**
     * ✅ GET /api/admin/email-logs/successful
     * Admin-only endpoint to view successful email attempts
     */
    @GetMapping("/successful")
    @PreAuthorize("hasRole('ADMIN')")
    public ResponseEntity<List<EmailLog>> getSuccessfulLogs() {
        try {
            List<EmailLog> successfulLogs = emailLogRepository.findBySuccessOrderBySentAtDesc(true);
            return ResponseEntity.ok(successfulLogs);
        } catch (Exception e) {
            return ResponseEntity.status(500).body(null);
        }
    }

    /**
     * ✅ GET /api/admin/email-logs/stats
     * Admin-only endpoint to get email statistics
     */
    @GetMapping("/stats")
    @PreAuthorize("hasRole('ADMIN')")
    public ResponseEntity<Map<String, Object>> getEmailStats() {
        try {
            long totalEmails = emailLogRepository.count();
            long successfulEmails = emailLogRepository.countBySuccess(true);
            long failedEmails = emailLogRepository.countBySuccess(false);

            double successRate = totalEmails > 0 ?
                    Math.round((double) successfulEmails / totalEmails * 100 * 100.0) / 100.0 : 0.0;

            Map<String, Object> stats = Map.of(
                    "totalEmails", totalEmails,
                    "successfulEmails", successfulEmails,
                    "failedEmails", failedEmails,
                    "successRate", successRate + "%"
            );

            return ResponseEntity.ok(stats);
        } catch (Exception e) {
            return ResponseEntity.status(500).body(
                    Map.of("error", "Failed to retrieve email statistics")
            );
        }
    }

    /**
     * ✅ GET /api/admin/email-logs/{id}
     * Admin-only endpoint to view specific email log by ID
     */
    @GetMapping("/{id}")
    @PreAuthorize("hasRole('ADMIN')")
    public ResponseEntity<EmailLog> getLogById(@PathVariable Long id) {
        try {
            return emailLogRepository.findById(id)
                    .map(ResponseEntity::ok)
                    .orElse(ResponseEntity.notFound().build());
        } catch (Exception e) {
            return ResponseEntity.status(500).body(null);
        }
    }

    /**
     * ✅ DELETE /api/admin/email-logs/{id}
     * Admin-only endpoint to delete specific email log
     */
    @DeleteMapping("/{id}")
    @PreAuthorize("hasRole('ADMIN')")
    public ResponseEntity<Map<String, String>> deleteLogById(@PathVariable Long id) {
        try {
            if (emailLogRepository.existsById(id)) {
                emailLogRepository.deleteById(id);
                return ResponseEntity.ok(Map.of("message", "Email log deleted successfully"));
            } else {
                return ResponseEntity.notFound().build();
            }
        } catch (Exception e) {
            return ResponseEntity.status(500).body(
                    Map.of("error", "Failed to delete email log")
            );
        }
    }

    /**
     * ✅ DELETE /api/admin/email-logs/cleanup
     * Admin-only endpoint to cleanup old successful email logs (keep failed ones)
     */
    @DeleteMapping("/cleanup")
    @PreAuthorize("hasRole('ADMIN')")
    public ResponseEntity<Map<String, Object>> cleanupOldLogs() {
        try {
            List<EmailLog> successfulLogs = emailLogRepository.findBySuccessOrderBySentAtDesc(true);

            // Keep only last 50 successful logs, delete older ones
            if (successfulLogs.size() > 50) {
                List<EmailLog> logsToDelete = successfulLogs.subList(50, successfulLogs.size());
                emailLogRepository.deleteAll(logsToDelete);

                return ResponseEntity.ok(Map.of(
                        "message", "Cleanup completed",
                        "deletedLogs", logsToDelete.size(),
                        "remainingSuccessfulLogs", 50
                ));
            } else {
                return ResponseEntity.ok(Map.of(
                        "message", "No cleanup needed",
                        "totalSuccessfulLogs", successfulLogs.size()
                ));
            }
        } catch (Exception e) {
            return ResponseEntity.status(500).body(
                    Map.of("error", "Failed to cleanup email logs")
            );
        }
    }
}
