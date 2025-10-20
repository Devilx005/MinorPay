package com.wallet.gpayminor.controller;

import com.wallet.gpayminor.dto.SpendRequest;
import com.wallet.gpayminor.dto.TransactionDTO;
import com.wallet.gpayminor.model.*;
import com.wallet.gpayminor.repository.*;
import com.wallet.gpayminor.service.EmailService;
import com.wallet.gpayminor.service.NotificationService;
import com.wallet.gpayminor.service.TransactionService;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.Authentication;
import org.springframework.transaction.annotation.Transactional;  // ✅ ADD THIS IMPORT
import org.springframework.web.bind.annotation.*;

import java.math.BigDecimal;  // ✅ ESSENTIAL: Added import
import java.time.LocalDate;
import java.time.temporal.WeekFields;
import java.util.*;

@RestController
@RequestMapping("/api/child")
public class ChildController {

    @Autowired private UserRepository userRepository;
    @Autowired private SpendApprovalRepository approvalRepo;
    @Autowired private TransactionRepository transactionRepository;
    @Autowired private LinkRequestRepository linkRequestRepository;
    @Autowired private EmailService emailService;
    @Autowired private NotificationService notificationService;
    @Autowired private RefreshTokenRepository refreshTokenRepository;
    @Autowired private TransactionService transactionService;

    // ✅ 1. Get child profile
    @PreAuthorize("hasRole('CHILD')")
    @GetMapping("/profile")
    public ResponseEntity<?> getProfile(Authentication authentication) {
        String username = authentication.getName();
        Optional<User> userOptional = userRepository.findByUsername(username);

        return userOptional
                .<ResponseEntity<?>>map(ResponseEntity::ok)
                .orElseGet(() -> ResponseEntity.status(404).body("Child not found"));
    }

    // ✅ 2. Enhanced spend money with safe operations and rich notifications - ESSENTIAL FIXES
    @PreAuthorize("hasRole('CHILD')")
    @PostMapping("/spend")
    @Transactional  // ✅ ADD TRANSACTION SUPPORT
    public ResponseEntity<?> spendMoney(@RequestBody SpendRequest request, Authentication authentication) {
        String username = authentication.getName();
        Optional<User> childOpt = userRepository.findByUsername(username);
        if (childOpt.isEmpty()) return ResponseEntity.status(404).body("Child not found");

        User child = childOpt.get();
        double amount = request.getAmount();
        if (amount <= 0) return ResponseEntity.badRequest().body("Amount must be greater than zero.");

        // ✅ ESSENTIAL FIX: Use getBalance() instead of getBalanceValue()
        BigDecimal amountBD = BigDecimal.valueOf(amount);
        if (child.getBalance().compareTo(amountBD) < 0) {
            return ResponseEntity.badRequest().body("Insufficient balance.");
        }

        if (exceedsAnyLimit(child, amount)) {
            SpendApproval approval = new SpendApproval();
            approval.setChild(child);
            approval.setParent(child.getParent());
            approval.setAmount(amount);
            approval.setDescription(request.getDescription() != null ? request.getDescription() : "Spend request");
            approval.setApproved(false);
            approvalRepo.save(approval);

            // ✅ Send money request notification to parent
            if (child.getParent() != null) {
                notificationService.sendMoneyRequestAlert(
                        child.getParent(),
                        child,
                        amount,
                        request.getDescription()
                );
            }

            return ResponseEntity.ok("Spending exceeds limit. Approval request sent to parent.");
        }

        // ✅ ESSENTIAL FIX: Use getBalance() and BigDecimal operations
        BigDecimal oldBalance = child.getBalance();
        BigDecimal newBalance = oldBalance.subtract(amountBD);
        child.setBalance(newBalance);
        userRepository.save(child);

        Transaction txn = new Transaction();
        txn.setSender(child);
        txn.setReceiver(null);
        txn.setAmount(amount);
        txn.setDescription(request.getDescription() != null ? request.getDescription() : "Child spent money");
        txn.setTimestamp(java.time.LocalDateTime.now());
        transactionRepository.save(txn);

        // ✅ ENHANCED: Send rich notifications
        User parent = child.getParent();
        if (parent != null && child.isNotifyOnSpend()) {
            // Send email (existing code)
            String message = "Hi " + parent.getName() + ",<br>Your child <b>" + child.getName()
                    + "</b> spent ₹" + amount + ".<br>Description: " + txn.getDescription();
            emailService.sendEmail(parent.getEmail(), "Child Spend Alert", message);

            // ✅ Send in-app notification to parent
            notificationService.sendChildSpendingAlert(child, amount, request.getDescription());
        }

        // ✅ ESSENTIAL FIX: Check for low balance and notify child
        double newBalanceDouble = newBalance.doubleValue();
        double oldBalanceDouble = oldBalance.doubleValue();
        if (newBalanceDouble < 100.0 && oldBalanceDouble >= 100.0) {
            notificationService.sendLowBalanceAlert(child, newBalanceDouble, 100.0);
        }

        return ResponseEntity.ok(Map.of(
                "message", "₹" + amount + " spent successfully.",
                "newBalance", newBalanceDouble,
                "transactionId", txn.getId()
        ));
    }

    // ✅ 3. View spend approvals
    @PreAuthorize("hasRole('CHILD')")
    @GetMapping("/spend-approvals")
    public ResponseEntity<?> getSpendApprovals(Authentication authentication) {
        String username = authentication.getName();
        Optional<User> childOpt = userRepository.findByUsername(username);
        if (childOpt.isEmpty()) return ResponseEntity.status(404).body("Child not found");

        User child = childOpt.get();
        List<SpendApproval> approvals = approvalRepo.findByChild(child);

        return ResponseEntity.ok(Map.of(
                "childName", child.getName(),
                "approvals", approvals.isEmpty() ? "No pending approvals" : approvals,
                "pendingCount", approvals.stream().filter(a -> !a.isApproved()).count()
        ));
    }

    // ✅ 4. View transactions - ESSENTIAL FIX
    @PreAuthorize("hasRole('CHILD')")
    @GetMapping("/transactions")
    public ResponseEntity<?> getTransactions(Authentication authentication) {
        String username = authentication.getName();
        Optional<User> childOpt = userRepository.findByUsername(username);
        if (childOpt.isEmpty()) return ResponseEntity.status(404).body("Child not found");

        User child = childOpt.get();
        List<TransactionDTO> transactions = transactionService.getTransactionsForChild(child.getId());

        return ResponseEntity.ok(Map.of(
                "childName", child.getName(),
                "currentBalance", child.getBalance().doubleValue(),  // ✅ ESSENTIAL FIX
                "transactions", transactions,
                "totalTransactions", transactions.size()
        ));
    }

    // ✅ 5. View parent info - FIXED with @Transactional for Hibernate lazy loading
    @PreAuthorize("hasRole('CHILD')")
    @GetMapping("/parent-info")
    @Transactional  // ✅ CRITICAL: This fixes the LazyInitializationException
    public ResponseEntity<?> getParentInfo(Authentication authentication) {
        try {
            String username = authentication.getName();
            System.out.println("🔍 Getting parent info for child: " + username);

            Optional<User> childOpt = userRepository.findByUsername(username);
            if (childOpt.isEmpty()) {
                System.out.println("❌ Child not found: " + username);
                return ResponseEntity.status(404).body("Child not found");
            }

            User child = childOpt.get();
            System.out.println("✅ Child found: " + child.getUsername() + ", ID: " + child.getId());

            User parent = child.getParent();
            System.out.println("🔍 Parent check: " + (parent != null ? "Parent exists with ID: " + parent.getId() : "No parent"));

            if (parent == null) {
                System.out.println("❌ No parent linked for child: " + username);
                return ResponseEntity.ok(Map.of(
                        "message", "No parent linked.",
                        "hasParent", false
                ));
            }

            // ✅ FIXED: Access parent properties within active transaction
            System.out.println("✅ Returning parent info: " + parent.getUsername());
            return ResponseEntity.ok(Map.of(
                    "id", parent.getId(),
                    "username", parent.getUsername(),
                    "name", parent.getName(),
                    "email", parent.getEmail(),
                    "hasParent", true,
                    "notifyOnSpend", child.isNotifyOnSpend(),
                    "linkedSince", "Recently"
            ));

        } catch (Exception e) {
            System.out.println("❌ Parent info error: " + e.getMessage());
            e.printStackTrace();
            return ResponseEntity.status(500).body("Error fetching parent information: " + e.getMessage());
        }
    }

    // ✅ 6. Enhanced request to link with parent
    @PreAuthorize("hasRole('CHILD')")
    @PostMapping("/request-parent-link")
    @Transactional
    public ResponseEntity<?> requestParentLink(@RequestParam String parentUsername, Authentication auth) {
        String childUsername = auth.getName();
        Optional<User> childOpt = userRepository.findByUsername(childUsername);
        Optional<User> parentOpt = userRepository.findByUsername(parentUsername);

        if (childOpt.isEmpty() || parentOpt.isEmpty()) {
            return ResponseEntity.status(404).body("Parent or Child not found.");
        }

        User child = childOpt.get();
        User parent = parentOpt.get();

        if (!parent.getRole().equals(Role.PARENT)) {
            return ResponseEntity.badRequest().body("Specified user is not a parent.");
        }

        // Check if child already has a parent
        if (child.getParent() != null) {
            return ResponseEntity.badRequest().body("You are already linked to a parent.");
        }

        boolean alreadyRequested = linkRequestRepository.findByChild(child).stream()
                .anyMatch(r -> r.getParent().getId().equals(parent.getId()) && !r.isApproved());

        if (alreadyRequested) {
            return ResponseEntity.badRequest().body("Already requested or pending approval.");
        }

        LinkRequest request = new LinkRequest();
        request.setChild(child);
        request.setParent(parent);
        linkRequestRepository.save(request);

        // ✅ Send notification to parent about link request
        notificationService.sendNotification(parent.getId(),
                String.format("🔗 Link request from %s (%s). Please review and approve.",
                        child.getName(), child.getUsername()));

        return ResponseEntity.ok(Map.of(
                "message", "Link request sent to parent.",
                "parentName", parent.getName(),
                "requestId", request.getId()
        ));
    }

    // ✅ 7. Enhanced get child balance - ESSENTIAL FIX
    @PreAuthorize("hasRole('CHILD')")
    @GetMapping("/balance")
    public ResponseEntity<?> getChildBalance(Authentication authentication) {
        String username = authentication.getName();
        Optional<User> childOpt = userRepository.findByUsername(username);
        if (childOpt.isEmpty()) {
            return ResponseEntity.status(404).body("Child not found");
        }

        User child = childOpt.get();
        double balanceDouble = child.getBalance().doubleValue();  // ✅ ESSENTIAL FIX
        return ResponseEntity.ok(Map.of(
                "balance", balanceDouble,
                "name", child.getName(),
                "username", child.getUsername(),
                "hasLowBalance", balanceDouble < 100.0
        ));
    }

    // ✅ 8. Enhanced logout child
    @PreAuthorize("hasRole('CHILD')")
    @PostMapping("/logout")
    public ResponseEntity<?> logout(Authentication authentication) {
        String username = authentication.getName();
        refreshTokenRepository.deleteByUserUsername(username);
        return ResponseEntity.ok(Map.of(
                "message", "Logged out successfully",
                "username", username,
                "timestamp", java.time.LocalDateTime.now()
        ));
    }

    // ✅ 9. Get child notifications
    @PreAuthorize("hasRole('CHILD')")
    @GetMapping("/notifications")
    @Transactional  // ✅ ADD TRANSACTION SUPPORT
    public ResponseEntity<?> getNotifications(Authentication authentication) {
        try {
            String username = authentication.getName();
            Optional<User> childOpt = userRepository.findByUsername(username);
            if (childOpt.isEmpty()) return ResponseEntity.status(404).body("Child not found");

            User child = childOpt.get();
            List<Notification> notifications = notificationService.getAllNotifications(child.getId());

            return ResponseEntity.ok(Map.of(
                    "childName", child.getName(),
                    "notifications", notifications,
                    "totalNotifications", notifications.size(),
                    "unreadCount", notifications.stream().filter(n -> !n.isRead()).count()
            ));
        } catch (Exception e) {
            System.out.println("❌ Notifications error: " + e.getMessage());
            e.printStackTrace();
            return ResponseEntity.status(500).body("Failed to fetch notifications: " + e.getMessage());
        }
    }

    // ✅ 10. Get unread notification count (for bell badge)
    @PreAuthorize("hasRole('CHILD')")
    @GetMapping("/notifications/unread-count")
    @Transactional  // ✅ ADD TRANSACTION SUPPORT
    public ResponseEntity<?> getUnreadCount(Authentication authentication) {
        try {
            String username = authentication.getName();
            Optional<User> childOpt = userRepository.findByUsername(username);
            if (childOpt.isEmpty()) return ResponseEntity.status(404).body("Child not found");

            User child = childOpt.get();
            long unreadCount = notificationService.getUnreadCount(child.getId());

            return ResponseEntity.ok(Map.of(
                    "unreadCount", unreadCount,
                    "hasUnread", unreadCount > 0,
                    "username", child.getUsername()
            ));
        } catch (Exception e) {
            System.out.println("❌ Unread count error: " + e.getMessage());
            e.printStackTrace();
            return ResponseEntity.status(500).body("Failed to get unread count: " + e.getMessage());
        }
    }

    // ✅ 11. Get recent notifications (for dropdown)
    @PreAuthorize("hasRole('CHILD')")
    @GetMapping("/notifications/recent")
    @Transactional  // ✅ ADD TRANSACTION SUPPORT
    public ResponseEntity<?> getRecentNotifications(Authentication authentication) {
        try {
            String username = authentication.getName();
            Optional<User> childOpt = userRepository.findByUsername(username);
            if (childOpt.isEmpty()) return ResponseEntity.status(404).body("Child not found");

            User child = childOpt.get();
            List<Notification> recent = notificationService.getRecentNotifications(child.getId(), 5);

            return ResponseEntity.ok(Map.of(
                    "recentNotifications", recent,
                    "childName", child.getName(),
                    "hasNotifications", !recent.isEmpty()
            ));
        } catch (Exception e) {
            System.out.println("❌ Recent notifications error: " + e.getMessage());
            e.printStackTrace();
            return ResponseEntity.status(500).body("Failed to fetch recent notifications: " + e.getMessage());
        }
    }

    // ✅ 12. Mark notification as read
    @PreAuthorize("hasRole('CHILD')")
    @PostMapping("/notifications/{notificationId}/read")
    @Transactional  // ✅ ADD TRANSACTION SUPPORT
    public ResponseEntity<?> markNotificationAsRead(@PathVariable Long notificationId, Authentication authentication) {
        try {
            String username = authentication.getName();
            Optional<User> childOpt = userRepository.findByUsername(username);
            if (childOpt.isEmpty()) return ResponseEntity.status(404).body("Child not found");

            User child = childOpt.get();
            notificationService.markAsRead(notificationId, child.getId());

            // Get updated unread count
            long newUnreadCount = notificationService.getUnreadCount(child.getId());

            return ResponseEntity.ok(Map.of(
                    "message", "Notification marked as read",
                    "notificationId", notificationId,
                    "newUnreadCount", newUnreadCount
            ));
        } catch (Exception e) {
            System.out.println("❌ Mark notification error: " + e.getMessage());
            e.printStackTrace();
            return ResponseEntity.status(500).body("Failed to mark notification as read: " + e.getMessage());
        }
    }

    // ✅ 13. Mark all notifications as read
    @PreAuthorize("hasRole('CHILD')")
    @PostMapping("/notifications/mark-all-read")
    @Transactional  // ✅ ADD TRANSACTION SUPPORT
    public ResponseEntity<?> markAllNotificationsAsRead(Authentication authentication) {
        try {
            String username = authentication.getName();
            Optional<User> childOpt = userRepository.findByUsername(username);
            if (childOpt.isEmpty()) return ResponseEntity.status(404).body("Child not found");

            User child = childOpt.get();
            notificationService.markAllAsRead(child.getId());

            return ResponseEntity.ok(Map.of(
                    "message", "All notifications marked as read",
                    "childName", child.getName(),
                    "newUnreadCount", 0
            ));
        } catch (Exception e) {
            System.out.println("❌ Mark all notifications error: " + e.getMessage());
            e.printStackTrace();
            return ResponseEntity.status(500).body("Failed to mark all notifications as read: " + e.getMessage());
        }
    }

    // ✅ 14. NEW: Get child spending summary - ESSENTIAL FIXES
    @PreAuthorize("hasRole('CHILD')")
    @GetMapping("/spending-summary")
    @Transactional  // ✅ ADD TRANSACTION SUPPORT
    public ResponseEntity<?> getSpendingSummary(Authentication authentication) {
        try {
            String username = authentication.getName();
            Optional<User> childOpt = userRepository.findByUsername(username);
            if (childOpt.isEmpty()) return ResponseEntity.status(404).body("Child not found");

            User child = childOpt.get();
            double dailySpent = dailyTotal(child);
            double weeklySpent = weeklyTotal(child);

            Map<String, Object> summary = new HashMap<>();
            summary.put("childName", child.getName());
            summary.put("currentBalance", child.getBalance().doubleValue());  // ✅ ESSENTIAL FIX

            summary.put("dailySpent", dailySpent);
            summary.put("weeklySpent", weeklySpent);

            // ✅ ESSENTIAL FIX: Limits info with proper null checking
            Map<String, Object> limits = new HashMap<>();
            limits.put("spendingLimit", child.getSpendingLimit() != null ? child.getSpendingLimit().doubleValue() : null);
            limits.put("dailyLimit", child.getDailyLimit() != null ? child.getDailyLimit().doubleValue() : null);
            limits.put("weeklyLimit", child.getWeeklyLimit() != null ? child.getWeeklyLimit().doubleValue() : null);
            summary.put("limits", limits);

            // ✅ ESSENTIAL FIX: Remaining amounts with BigDecimal operations
            Map<String, Object> remaining = new HashMap<>();
            if (child.getDailyLimit() != null) {
                double dailyLimitDouble = child.getDailyLimit().doubleValue();
                remaining.put("dailyRemaining", Math.max(0, dailyLimitDouble - dailySpent));
            }
            if (child.getWeeklyLimit() != null) {
                double weeklyLimitDouble = child.getWeeklyLimit().doubleValue();
                remaining.put("weeklyRemaining", Math.max(0, weeklyLimitDouble - weeklySpent));
            }
            summary.put("remaining", remaining);

            return ResponseEntity.ok(summary);
        } catch (Exception e) {
            System.out.println("❌ Spending summary error: " + e.getMessage());
            e.printStackTrace();
            return ResponseEntity.status(500).body("Failed to fetch spending summary: " + e.getMessage());
        }
    }

    // ✅ ESSENTIAL FIX: Enhanced helper methods with safe operations
    private boolean exceedsAnyLimit(User child, double amount) {
        // ✅ ESSENTIAL FIX: Check spending limit with BigDecimal comparison
        if (child.getSpendingLimit() != null && amount > child.getSpendingLimit().doubleValue()) {
            return true;
        }

        if (child.getDailyLimit() != null && dailyTotal(child) + amount > child.getDailyLimit().doubleValue()) {
            return true;
        }

        if (child.getWeeklyLimit() != null && weeklyTotal(child) + amount > child.getWeeklyLimit().doubleValue()) {
            return true;
        }

        return false;
    }

    private double dailyTotal(User child) {
        LocalDate today = LocalDate.now();
        return transactionRepository.findDistinctByUser(child).stream()
                .filter(txn -> txn.getSender() != null && txn.getSender().equals(child))
                .filter(txn -> txn.getTimestamp().toLocalDate().isEqual(today))
                .mapToDouble(Transaction::getAmount)
                .sum();
    }

    private double weeklyTotal(User child) {
        LocalDate now = LocalDate.now();
        WeekFields wf = WeekFields.of(Locale.getDefault());
        int currentWeek = now.get(wf.weekOfWeekBasedYear());

        return transactionRepository.findDistinctByUser(child).stream()
                .filter(txn -> txn.getSender() != null && txn.getSender().equals(child))
                .filter(txn -> txn.getTimestamp().toLocalDate().get(wf.weekOfWeekBasedYear()) == currentWeek)
                .mapToDouble(Transaction::getAmount)
                .sum();
    }
}
