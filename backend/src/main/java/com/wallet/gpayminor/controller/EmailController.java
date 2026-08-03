package com.wallet.gpayminor.controller;

import com.wallet.gpayminor.dto.EmailRequest;
import com.wallet.gpayminor.model.EmailLog;
import com.wallet.gpayminor.repository.EmailLogRepository;
import com.wallet.gpayminor.service.EmailService;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.*;

import java.util.List;
import java.util.Map;

@RestController
@RequestMapping("/api/email")
public class EmailController {

    @Autowired
    private EmailService emailService;

    @Autowired
    private EmailLogRepository emailLogRepository;

    // ✅ Secure email sending endpoint with error handling
    @PreAuthorize("hasRole('ADMIN')")
    @PostMapping("/send")
    public ResponseEntity<String> sendEmail(@RequestBody EmailRequest request) {
        try {
            emailService.sendEmail(request.getTo(), request.getSubject(), request.getBody());
            return ResponseEntity.ok("✅ Email sent successfully to " + request.getTo());
        } catch (Exception e) {
            return ResponseEntity.status(500).body("❌ Failed to send email: " + e.getMessage());
        }
    }

    // ✅ View recent email logs (Admin only)
    @PreAuthorize("hasRole('ADMIN')")
    @GetMapping("/logs")
    public ResponseEntity<List<EmailLog>> getEmailLogs() {
        try {
            List<EmailLog> logs = emailLogRepository.findTop10ByOrderByIdDesc();
            return ResponseEntity.ok(logs);
        } catch (Exception e) {
            return ResponseEntity.status(500).body(null);
        }
    }

    // ✅ Email system statistics (Admin only)
    @PreAuthorize("hasRole('ADMIN')")
    @GetMapping("/stats")
    public ResponseEntity<Map<String, Object>> getEmailStats() {
        try {
            long totalEmails = emailLogRepository.count();
            long successfulEmails = emailLogRepository.countBySuccess(true);
            long failedEmails = emailLogRepository.countBySuccess(false);

            Map<String, Object> stats = Map.of(
                    "totalEmails", totalEmails,
                    "successfulEmails", successfulEmails,
                    "failedEmails", failedEmails,
                    "successRate", totalEmails > 0 ? Math.round((double) successfulEmails / totalEmails * 100 * 100.0) / 100.0 : 0.0
            );

            return ResponseEntity.ok(stats);
        } catch (Exception e) {
            return ResponseEntity.status(500).body(Map.of("error", "Failed to get email statistics"));
        }
    }

    // ✅ View failed emails for debugging (Admin only)
    @PreAuthorize("hasRole('ADMIN')")
    @GetMapping("/failed")
    public ResponseEntity<List<EmailLog>> getFailedEmails() {
        try {
            List<EmailLog> failedEmails = emailLogRepository.findBySuccessOrderBySentAtDesc(false);
            return ResponseEntity.ok(failedEmails);
        } catch (Exception e) {
            return ResponseEntity.status(500).body(null);
        }
    }

    // ✅ Get all email logs with pagination support
    @PreAuthorize("hasRole('ADMIN')")
    @GetMapping("/logs/all")
    public ResponseEntity<List<EmailLog>> getAllEmailLogs() {
        try {
            List<EmailLog> allLogs = emailLogRepository.findAll();
            return ResponseEntity.ok(allLogs);
        } catch (Exception e) {
            return ResponseEntity.status(500).body(null);
        }
    }

    // ✅ Health check for email system
    @PreAuthorize("hasRole('ADMIN')")
    @GetMapping("/health")
    public ResponseEntity<Map<String, Object>> getEmailSystemHealth() {
        try {
            List<EmailLog> recentLogs = emailLogRepository.findTop10ByOrderByIdDesc();
            long recentFailures = recentLogs.stream().mapToLong(log -> log.isSuccess() ? 0 : 1).sum();

            String status = recentFailures > 5 ? "UNHEALTHY" : recentFailures > 2 ? "WARNING" : "HEALTHY";

            Map<String, Object> health = Map.of(
                    "status", status,
                    "recentEmails", recentLogs.size(),
                    "recentFailures", recentFailures,
                    "message", getHealthMessage(status)
            );

            return ResponseEntity.ok(health);
        } catch (Exception e) {
            return ResponseEntity.status(500).body(Map.of(
                    "status", "ERROR",
                    "message", "Failed to check email system health"
            ));
        }
    }

    // ✅ Helper method for health status messages
    private String getHealthMessage(String status) {
        return switch (status) {
            case "HEALTHY" -> "Email system is operating normally";
            case "WARNING" -> "Email system has some recent failures";
            case "UNHEALTHY" -> "Email system has many recent failures - needs attention";
            default -> "Unknown status";
        };
    }
}
