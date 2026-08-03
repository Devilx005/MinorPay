package com.wallet.gpayminor.controller;

import com.wallet.gpayminor.dto.LinkChildRequest;
import com.wallet.gpayminor.dto.RegisterChildRequest;
import com.wallet.gpayminor.dto.SpendLimitRequest;
import com.wallet.gpayminor.dto.TransactionDTO;
import com.wallet.gpayminor.dto.TransferRequest;
import com.wallet.gpayminor.model.*;
import com.wallet.gpayminor.repository.*;
import com.wallet.gpayminor.service.NotificationService;
import com.wallet.gpayminor.service.RefreshTokenService;
import com.wallet.gpayminor.service.TransactionService;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.Authentication;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.web.bind.annotation.*;

import jakarta.transaction.Transactional;
import java.math.BigDecimal;
import java.time.LocalDateTime;
import java.util.*;

@CrossOrigin(origins = "http://localhost:3000", allowCredentials = "true")
@RestController
@RequestMapping("/api/parent")
public class ParentController {

    @Autowired private UserRepository userRepository;
    @Autowired private PasswordEncoder passwordEncoder;
    @Autowired private SpendApprovalRepository approvalRepo;
    @Autowired private LinkRequestRepository linkRequestRepository;
    @Autowired private TransactionRepository transactionRepository;
    @Autowired private RefreshTokenService refreshTokenService;
    @Autowired private TransactionService transactionService;
    @Autowired private NotificationService notificationService;

    // ✅ 1. Get parent profile
    @PreAuthorize("hasRole('PARENT')")
    @GetMapping("/profile")
    public ResponseEntity<?> getProfile(Authentication auth) {
        return userRepository.findByUsername(auth.getName())
                .<ResponseEntity<?>>map(ResponseEntity::ok)
                .orElseGet(() -> ResponseEntity.status(404).body("User not found"));
    }

    // ✅ 2. Parent logout
    @PreAuthorize("hasRole('PARENT')")
    @PostMapping("/logout")
    public ResponseEntity<?> logoutParent(Authentication authentication) {
        String username = authentication.getName();
        refreshTokenService.deleteByUsername(username);
        return ResponseEntity.ok("Parent logged out successfully");
    }

    // ✅ 3. Get linked children
    @PreAuthorize("hasRole('PARENT')")
    @GetMapping("/children")
    public ResponseEntity<?> getChildren(Authentication auth) {
        return userRepository.findByUsername(auth.getName())
                .map(parent -> {
                    List<User> children = userRepository.findByParent(parent);
                    return ResponseEntity.ok(children.isEmpty() ? "No children linked" : children);
                })
                .orElse(ResponseEntity.status(404).body("Parent not found"));
    }

    // ✅ 4. Enhanced child registration with notifications
    @PreAuthorize("hasRole('PARENT')")
    @PostMapping("/register-child")
    public ResponseEntity<?> registerChild(@RequestBody RegisterChildRequest req, Authentication auth) {
        try {
            if (userRepository.findByUsername(req.getUsername()).isPresent())
                return ResponseEntity.badRequest().body("Username already exists");
            if (userRepository.findByEmail(req.getEmail()).isPresent())
                return ResponseEntity.badRequest().body("Email already exists");

            User parent = userRepository.findByUsername(auth.getName())
                    .orElseThrow(() -> new RuntimeException("Parent not found"));

            User child = new User();
            child.setName(req.getName());
            child.setUsername(req.getUsername());
            child.setEmail(req.getEmail());
            child.setPassword(passwordEncoder.encode(req.getPassword()));
            child.setRole(Role.CHILD);
            child.setParent(parent);
            child.setBalance(BigDecimal.ZERO);

            userRepository.save(child);

            notificationService.sendWelcomeNotification(child);
            notificationService.sendNotification(parent.getId(),
                    String.format("✅ New child account created: %s (%s)", child.getName(), child.getUsername()));

            return ResponseEntity.ok("Child registered successfully");
        } catch (Exception e) {
            e.printStackTrace();
            return ResponseEntity.status(500).body("Error registering child");
        }
    }

    // ✅ 5. Enhanced child linking with notifications
    @PreAuthorize("hasRole('PARENT')")
    @PostMapping("/link-child")
    public ResponseEntity<?> linkChild(@RequestBody LinkChildRequest req, Authentication auth) {
        try {
            User parent = userRepository.findByUsername(auth.getName())
                    .orElseThrow(() -> new RuntimeException("Parent not found"));
            User child = userRepository.findByUsername(req.getChildUsername())
                    .orElseThrow(() -> new RuntimeException("Child not found"));

            if (!child.getRole().equals(Role.CHILD))
                return ResponseEntity.badRequest().body("Target is not a CHILD");

            if (child.getParent() != null && child.getParent().getId().equals(parent.getId()))
                return ResponseEntity.ok("Child already linked");

            child.setParent(parent);
            userRepository.save(child);

            notificationService.sendParentLinkedNotification(child, parent);
            notificationService.sendNotification(parent.getId(),
                    String.format("✅ Successfully linked with %s (%s)", child.getName(), child.getUsername()));

            return ResponseEntity.ok("Child linked successfully");

        } catch (Exception e) {
            e.printStackTrace();
            return ResponseEntity.status(500).body("Error linking child");
        }
    }

    // ✅ 6. Enhanced money transfer
    @PreAuthorize("hasRole('PARENT')")
    @PostMapping("/transfer")
    public ResponseEntity<?> transfer(@RequestBody TransferRequest req, Authentication auth) {
        try {
            User parent = userRepository.findByUsername(auth.getName())
                    .orElseThrow(() -> new RuntimeException("Parent not found"));
            User child = userRepository.findByUsername(req.getChildUsername())
                    .orElseThrow(() -> new RuntimeException("Child not found"));

            if (!Objects.equals(child.getParent().getId(), parent.getId()))
                return ResponseEntity.status(403).body("Child not linked to parent");

            double amountDouble;
            BigDecimal transferAmount;

            Object amount = req.getAmount();
            if (amount instanceof BigDecimal) {
                transferAmount = (BigDecimal) amount;
                amountDouble = transferAmount.doubleValue();
            } else if (amount instanceof Double) {
                amountDouble = (Double) amount;
                transferAmount = BigDecimal.valueOf(amountDouble);
            } else if (amount instanceof Number) {
                amountDouble = ((Number) amount).doubleValue();
                transferAmount = BigDecimal.valueOf(amountDouble);
            } else {
                return ResponseEntity.badRequest().body("Invalid amount type");
            }

            if (parent.getBalance().compareTo(transferAmount) < 0)
                return ResponseEntity.badRequest().body("Insufficient balance");

            parent.setBalance(parent.getBalance().subtract(transferAmount));
            child.setBalance(child.getBalance().add(transferAmount));

            userRepository.save(parent);
            userRepository.save(child);

            Transaction txn = new Transaction();
            txn.setSender(parent);
            txn.setReceiver(child);
            txn.setAmount(amountDouble);
            txn.setDescription("Parent to Child transfer");
            txn.setTimestamp(LocalDateTime.now());
            txn.setType(TransactionType.DEBIT);
            transactionRepository.save(txn);

            notificationService.sendMoneyReceivedAlert(child, amountDouble, parent);

            return ResponseEntity.ok("Transfer successful");
        } catch (Exception e) {
            e.printStackTrace();
            return ResponseEntity.status(500).body("Transfer failed");
        }
    }

    // ✅ 7. Set single spending limit with notifications
    @PreAuthorize("hasRole('PARENT')")
    @PostMapping("/set-spending-limit")
    public ResponseEntity<?> setSpendingLimit(@RequestBody SpendLimitRequest req, Authentication auth) {
        try {
            User parent = userRepository.findByUsername(auth.getName())
                    .orElseThrow(() -> new RuntimeException("Parent not found"));
            User child = userRepository.findByUsername(req.getChildUsername())
                    .orElseThrow(() -> new RuntimeException("Child not found"));

            if (!Objects.equals(child.getParent().getId(), parent.getId()))
                return ResponseEntity.status(403).body("Child not linked to parent");

            if (req.getLimitAmount() != null) {
                child.setSpendingLimit(BigDecimal.valueOf(req.getLimitAmount()));
                userRepository.save(child);

                notificationService.sendNotification(child.getId(),
                        String.format("💰 Your spending limit has been set to ₹%.2f by %s",
                                req.getLimitAmount(), parent.getName()));

                return ResponseEntity.ok("Spending limit set successfully");
            } else {
                return ResponseEntity.badRequest().body("Limit amount is required");
            }

        } catch (Exception e) {
            e.printStackTrace();
            return ResponseEntity.status(500).body("Failed to set spending limit: " + e.getMessage());
        }
    }

    // ✅ 8. Set daily/weekly limits with enhanced notifications
    @PreAuthorize("hasRole('PARENT')")
    @PostMapping("/set-limit")
    public ResponseEntity<?> setLimits(@RequestBody SpendLimitRequest req, Authentication auth) {
        try {
            User parent = userRepository.findByUsername(auth.getName())
                    .orElseThrow(() -> new RuntimeException("Parent not found"));
            User child = userRepository.findByUsername(req.getChildUsername())
                    .orElseThrow(() -> new RuntimeException("Child not found"));

            if (!Objects.equals(child.getParent().getId(), parent.getId()))
                return ResponseEntity.status(403).body("Child not linked to parent");

            boolean limitsUpdated = false;
            StringBuilder messageBuilder = new StringBuilder();
            messageBuilder.append("📊 Your spending limits updated by ").append(parent.getName()).append(":");

            if (req.getDailyLimit() != null) {
                child.setDailyLimit(BigDecimal.valueOf(req.getDailyLimit()));
                messageBuilder.append("\n• Daily: ₹").append(String.format("%.2f", req.getDailyLimit()));
                limitsUpdated = true;
            }

            if (req.getWeeklyLimit() != null) {
                child.setWeeklyLimit(BigDecimal.valueOf(req.getWeeklyLimit()));
                messageBuilder.append("\n• Weekly: ₹").append(String.format("%.2f", req.getWeeklyLimit()));
                limitsUpdated = true;
            }

            if (!limitsUpdated) {
                return ResponseEntity.badRequest().body("At least one limit (daily or weekly) must be provided");
            }

            userRepository.save(child);
            notificationService.sendNotification(child.getId(), messageBuilder.toString());

            return ResponseEntity.ok("Limits updated successfully");
        } catch (Exception e) {
            e.printStackTrace();
            return ResponseEntity.status(500).body("Failed to update limits");
        }
    }

    // ✅ 9. Get approval requests
    @PreAuthorize("hasRole('PARENT')")
    @GetMapping("/approval-requests")
    public ResponseEntity<?> getApprovalRequests(Authentication auth) {
        try {
            User parent = userRepository.findByUsername(auth.getName())
                    .orElseThrow(() -> new RuntimeException("Parent not found"));
            List<SpendApproval> approvals = approvalRepo.findByParent(parent);
            return ResponseEntity.ok(approvals.isEmpty() ? "No pending approvals" : approvals);
        } catch (Exception e) {
            e.printStackTrace();
            return ResponseEntity.status(500).body("Error fetching approvals");
        }
    }

    // ✅ 10. Enhanced spending approval
    @PreAuthorize("hasRole('PARENT')")
    @PostMapping("/approve-request/{id}")
    @Transactional
    public ResponseEntity<?> approve(@PathVariable Long id, Authentication auth) {
        return approvalRepo.findById(id)
                .map(req -> {
                    if (req.isApproved()) {
                        return ResponseEntity.badRequest().body("Already approved");
                    }

                    User child = req.getChild();
                    User parent = req.getParent();
                    double amount = req.getAmount();

                    BigDecimal amountBD = BigDecimal.valueOf(amount);
                    if (child.getBalance().compareTo(amountBD) < 0) {
                        return ResponseEntity.badRequest().body("Child has insufficient balance");
                    }

                    child.setBalance(child.getBalance().subtract(amountBD));
                    userRepository.save(child);

                    req.setApproved(true);
                    req.setApprovalDate(LocalDateTime.now());
                    approvalRepo.save(req);

                    Transaction txn = new Transaction();
                    txn.setSender(child);
                    txn.setReceiver(null);
                    txn.setAmount(amount);
                    txn.setDescription("Spend request approved by " + parent.getName());
                    txn.setTimestamp(LocalDateTime.now());
                    txn.setType(TransactionType.DEBIT);
                    transactionRepository.save(txn);

                    notificationService.sendApprovalResult(child, parent, amount, true);

                    return ResponseEntity.ok(req);
                })
                .orElse(ResponseEntity.status(404).body("Request not found"));
    }

    // ✅ 11. Enhanced spending rejection with notifications
    @PreAuthorize("hasRole('PARENT')")
    @PostMapping("/reject-request/{id}")
    @Transactional
    public ResponseEntity<?> reject(@PathVariable Long id, Authentication auth) {
        return approvalRepo.findById(id)
                .map(req -> {
                    if (req.isApproved()) {
                        return ResponseEntity.badRequest().body("Already processed");
                    }

                    User child = req.getChild();
                    User parent = req.getParent();
                    double amount = req.getAmount();

                    approvalRepo.delete(req);
                    notificationService.sendApprovalResult(child, parent, amount, false);

                    return ResponseEntity.ok("Request rejected");
                })
                .orElse(ResponseEntity.status(404).body("Request not found"));
    }

    // ✅ 12. Get parent-child link requests
    @PreAuthorize("hasRole('PARENT')")
    @GetMapping("/link-requests")
    public ResponseEntity<?> viewLinkRequests(Authentication auth) {
        try {
            User parent = userRepository.findByUsername(auth.getName())
                    .orElseThrow(() -> new RuntimeException("Parent not found"));
            List<LinkRequest> requests = linkRequestRepository.findByParent(parent);
            return ResponseEntity.ok(requests.isEmpty() ? "No pending requests" : requests);
        } catch (Exception e) {
            e.printStackTrace();
            return ResponseEntity.status(500).body("Error fetching link requests");
        }
    }

    // ✅ 13. Enhanced link request approval with notifications
    @PreAuthorize("hasRole('PARENT')")
    @PostMapping("/approve-link-request/{id}")
    public ResponseEntity<?> approveLinkRequest(@PathVariable Long id) {
        return linkRequestRepository.findById(id)
                .map(req -> {
                    req.setApproved(true);
                    linkRequestRepository.save(req);

                    User child = req.getChild();
                    User parent = req.getParent();
                    child.setParent(parent);
                    userRepository.save(child);

                    notificationService.sendParentLinkedNotification(child, parent);

                    return ResponseEntity.ok("Link approved successfully");
                })
                .orElse(ResponseEntity.status(404).body("Request not found"));
    }

    // ✅ 14. Toggle child spending notifications
    @PreAuthorize("hasRole('PARENT')")
    @PutMapping("/toggle-notify/{childUsername}")
    public ResponseEntity<?> toggleNotify(@PathVariable String childUsername, Authentication auth) {
        try {
            User parent = userRepository.findByUsername(auth.getName())
                    .orElseThrow(() -> new RuntimeException("Parent not found"));
            User child = userRepository.findByUsername(childUsername)
                    .orElseThrow(() -> new RuntimeException("Child not found"));

            if (!Objects.equals(child.getParent().getId(), parent.getId()))
                return ResponseEntity.status(403).body("Child not linked to parent");

            boolean newNotifyStatus = !child.isNotifyOnSpend();
            child.setNotifyOnSpend(newNotifyStatus);
            userRepository.save(child);

            String statusMessage = newNotifyStatus ? "enabled" : "disabled";
            notificationService.sendNotification(child.getId(),
                    String.format("📧 Spending notifications %s by %s", statusMessage, parent.getName()));

            return ResponseEntity.ok(Map.of(
                    "message", "Notification settings updated",
                    "notifyOnSpend", newNotifyStatus,
                    "childName", child.getName()
            ));
        } catch (Exception e) {
            e.printStackTrace();
            return ResponseEntity.status(500).body("Toggle failed");
        }
    }

    // ✅ 15. Get child notifications overview
    @PreAuthorize("hasRole('PARENT')")
    @GetMapping("/child-notifications")
    public ResponseEntity<?> getChildNotifications(Authentication auth) {
        try {
            User parent = userRepository.findByUsername(auth.getName())
                    .orElseThrow(() -> new RuntimeException("Parent not found"));

            List<User> children = userRepository.findByParent(parent);
            List<Map<String, Object>> result = new ArrayList<>();

            for (User child : children) {
                Map<String, Object> entry = new HashMap<>();
                entry.put("childId", child.getId());
                entry.put("childUsername", child.getUsername());
                entry.put("childName", child.getName());
                entry.put("childBalance", child.getBalance().doubleValue());
                entry.put("notifyOnSpend", child.isNotifyOnSpend());

                Map<String, Object> limits = new HashMap<>();
                limits.put("spendingLimit", child.getSpendingLimit() != null ? child.getSpendingLimit().doubleValue() : null);
                limits.put("dailyLimit", child.getDailyLimit() != null ? child.getDailyLimit().doubleValue() : null);
                limits.put("weeklyLimit", child.getWeeklyLimit() != null ? child.getWeeklyLimit().doubleValue() : null);
                entry.put("limits", limits);

                List<TransactionDTO> transactions = transactionService.getTransactionsForChild(child.getId());
                entry.put("recentTransactions", transactions.stream()
                        .sorted((a, b) -> b.getTimestamp().compareTo(a.getTimestamp()))
                        .limit(5)
                        .toList());

                result.add(entry);
            }

            return ResponseEntity.ok(result);
        } catch (Exception e) {
            e.printStackTrace();
            return ResponseEntity.status(500).body("Error fetching child notifications");
        }
    }

    // ✅ 16. Get specific child transactions
    @PreAuthorize("hasRole('PARENT')")
    @GetMapping("/child-transactions/{childUsername}")
    public ResponseEntity<?> getChildTransactions(@PathVariable String childUsername, Authentication auth) {
        try {
            User parent = userRepository.findByUsername(auth.getName())
                    .orElseThrow(() -> new RuntimeException("Parent not found"));

            User child = userRepository.findByUsername(childUsername)
                    .orElseThrow(() -> new RuntimeException("Child not found"));

            if (!Objects.equals(child.getParent().getId(), parent.getId())) {
                return ResponseEntity.status(403).body("Child not linked to this parent");
            }

            List<TransactionDTO> transactions = transactionService.getTransactionsForChild(child.getId());

            return ResponseEntity.ok(Map.of(
                    "childName", child.getName(),
                    "childBalance", child.getBalance().doubleValue(),
                    "transactions", transactions
            ));
        } catch (Exception e) {
            e.printStackTrace();
            return ResponseEntity.status(500).body("Error fetching transactions");
        }
    }

    // ✅ 17. Get parent's own transactions
    @PreAuthorize("hasRole('PARENT')")
    @GetMapping("/my-transactions")
    public ResponseEntity<?> getMyTransactions(Authentication auth) {
        try {
            User parent = userRepository.findByUsername(auth.getName())
                    .orElseThrow(() -> new RuntimeException("Parent not found"));

            List<TransactionDTO> transactions = transactionService.getTransactionsForUser(parent.getId());

            return ResponseEntity.ok(Map.of(
                    "parentName", parent.getName(),
                    "parentBalance", parent.getBalance().doubleValue(),
                    "transactions", transactions.stream()
                            .sorted((a, b) -> b.getTimestamp().compareTo(a.getTimestamp()))
                            .toList()
            ));
        } catch (Exception e) {
            e.printStackTrace();
            return ResponseEntity.status(500).body("Error fetching parent transactions");
        }
    }

    // ✅ 18. Get parent balance
    @PreAuthorize("hasRole('PARENT')")
    @GetMapping("/balance")
    public ResponseEntity<?> getParentBalance(Authentication authentication) {
        try {
            String username = authentication.getName();
            Optional<User> parentOpt = userRepository.findByUsername(username);
            if (parentOpt.isEmpty()) {
                return ResponseEntity.status(404).body("Parent not found");
            }

            User parent = parentOpt.get();
            return ResponseEntity.ok(Map.of(
                    "balance", parent.getBalance().doubleValue(),
                    "name", parent.getName(),
                    "username", parent.getUsername()
            ));
        } catch (Exception e) {
            return ResponseEntity.status(500).body("Failed to fetch balance");
        }
    }

    // ✅ 19. Initialize parent account
    @PreAuthorize("hasRole('PARENT')")
    @PostMapping("/initialize-account")
    public ResponseEntity<?> initializeAccount(Authentication auth) {
        try {
            User parent = userRepository.findByUsername(auth.getName())
                    .orElseThrow(() -> new RuntimeException("Parent not found"));

            if (parent.getBalance().compareTo(BigDecimal.ZERO) > 0) {
                return ResponseEntity.ok(Map.of(
                        "message", "Account already initialized",
                        "currentBalance", parent.getBalance().doubleValue(),
                        "isNewAccount", false
                ));
            }

            List<Transaction> receivedTransactions = transactionRepository.findByReceiver(parent);
            List<Transaction> sentTransactions = transactionRepository.findBySender(parent);

            if (!receivedTransactions.isEmpty() || !sentTransactions.isEmpty()) {
                return ResponseEntity.ok(Map.of(
                        "message", "Account already has transaction history",
                        "currentBalance", parent.getBalance().doubleValue(),
                        "isNewAccount", false
                ));
            }

            BigDecimal initialAmount = BigDecimal.valueOf(1000.0);
            parent.setBalance(parent.getBalance().add(initialAmount));
            userRepository.save(parent);

            Transaction txn = new Transaction();
            txn.setSender(null);
            txn.setReceiver(parent);
            txn.setAmount(1000.0);
            txn.setDescription("Initial account balance");
            txn.setTimestamp(LocalDateTime.now());
            txn.setType(TransactionType.CREDIT);
            transactionRepository.save(txn);

            notificationService.sendNotification(parent.getId(),
                    "💰 Your GPay Minor account has been set up with ₹1000. Start managing your family's finances!");

            return ResponseEntity.ok(Map.of(
                    "message", "Account initialized successfully",
                    "initialBalance", 1000.0,
                    "currentBalance", parent.getBalance().doubleValue(),
                    "isNewAccount", true
            ));

        } catch (Exception e) {
            e.printStackTrace();
            return ResponseEntity.status(500).body("Failed to initialize account: " + e.getMessage());
        }
    }

    // ✅ 20. Check initial setup
    @PreAuthorize("hasRole('PARENT')")
    @PostMapping("/check-initial-setup")
    public ResponseEntity<?> checkInitialSetup(Authentication auth) {
        try {
            User parent = userRepository.findByUsername(auth.getName())
                    .orElseThrow(() -> new RuntimeException("Parent not found"));

            List<Transaction> receivedTransactions = transactionRepository.findByReceiver(parent);
            List<Transaction> sentTransactions = transactionRepository.findBySender(parent);

            boolean needsSetup = receivedTransactions.isEmpty() && sentTransactions.isEmpty() &&
                    parent.getBalance().compareTo(BigDecimal.ZERO) == 0;

            if (needsSetup) {
                BigDecimal initialAmount = BigDecimal.valueOf(1000.0);
                parent.setBalance(parent.getBalance().add(initialAmount));
                userRepository.save(parent);

                Transaction txn = new Transaction();
                txn.setSender(null);
                txn.setReceiver(parent);
                txn.setAmount(1000.0);
                txn.setDescription("Initial account setup");
                txn.setTimestamp(LocalDateTime.now());
                txn.setType(TransactionType.CREDIT);
                transactionRepository.save(txn);

                notificationService.sendNotification(parent.getId(),
                        "🎉 Your GPay Minor account is ready! ₹1000 has been added to your balance to get started.");

                return ResponseEntity.ok(Map.of(
                        "message", "Account setup completed",
                        "initialAmount", 1000.0,
                        "currentBalance", parent.getBalance().doubleValue(),
                        "wasNewAccount", true
                ));
            }

            return ResponseEntity.ok(Map.of(
                    "message", "Account already active",
                    "currentBalance", parent.getBalance().doubleValue(),
                    "wasNewAccount", false
            ));

        } catch (Exception e) {
            e.printStackTrace();
            return ResponseEntity.status(500).body("Failed to check account setup");
        }
    }

    // ✅ 21. Parent notification endpoints
    @PreAuthorize("hasRole('PARENT')")
    @GetMapping("/notifications")
    public ResponseEntity<?> getNotifications(Authentication authentication) {
        try {
            String username = authentication.getName();
            Optional<User> parentOpt = userRepository.findByUsername(username);
            if (parentOpt.isEmpty()) return ResponseEntity.status(404).body("Parent not found");

            User parent = parentOpt.get();
            List<Notification> notifications = notificationService.getAllNotifications(parent.getId());

            return ResponseEntity.ok(notifications);
        } catch (Exception e) {
            return ResponseEntity.status(500).body("Failed to fetch notifications");
        }
    }

    // ✅ 22. COMPLETELY FIXED: GET /notifications/{parentId} - USE REAL DATABASE NOTIFICATIONS
    @PreAuthorize("hasRole('PARENT')")
    @GetMapping("/notifications/{parentId}")
    public ResponseEntity<?> getParentNotificationsByIdFromController(@PathVariable Long parentId, Authentication auth) {
        try {
            String username = auth.getName();
            Optional<User> parentOpt = userRepository.findByUsername(username);
            if (parentOpt.isEmpty()) {
                return ResponseEntity.status(404).body("Parent not found");
            }

            User parent = parentOpt.get();

            // ✅ FIXED: Use real database notifications from NotificationService
            List<Notification> notifications = notificationService.getAllNotifications(parent.getId());

            // ✅ If no notifications exist, create some real ones that will be saved to database
            if (notifications.isEmpty()) {
                System.out.println("🔔 Creating initial parent notifications...");

                // Create real notifications that will be saved to database
                notificationService.sendNotification(parent.getId(), "🎉 Welcome to GPay Minor Parent Dashboard! Your account is ready.");

                List<User> children = userRepository.findByParent(parent);
                int childrenCount = children.size();

                if (childrenCount == 0) {
                    notificationService.sendNotification(parent.getId(), "🔗 No children linked yet. Use the 'Link Child Account' section.");
                } else {
                    notificationService.sendNotification(parent.getId(),
                            String.format("👶 You have %d child%s linked and ready to manage.",
                                    childrenCount, childrenCount > 1 ? "ren" : ""));
                }

                notificationService.sendNotification(parent.getId(), "✅ All systems operational. Your family's finances are secure.");

                // Get the newly created notifications from database
                notifications = notificationService.getAllNotifications(parent.getId());
            }

            System.out.println("✅ Parent notifications fetched: " + notifications.size() + " items from database");
            return ResponseEntity.ok(notifications);

        } catch (Exception e) {
            e.printStackTrace();
            return ResponseEntity.status(500).body("Failed to fetch parent notifications: " + e.getMessage());
        }
    }

    @PreAuthorize("hasRole('PARENT')")
    @GetMapping("/notifications/unread-count")
    public ResponseEntity<?> getUnreadCount(Authentication authentication) {
        try {
            String username = authentication.getName();
            Optional<User> parentOpt = userRepository.findByUsername(username);
            if (parentOpt.isEmpty()) return ResponseEntity.status(404).body("Parent not found");

            User parent = parentOpt.get();
            long unreadCount = notificationService.getUnreadCount(parent.getId());

            return ResponseEntity.ok(Map.of("unreadCount", unreadCount));
        } catch (Exception e) {
            return ResponseEntity.status(500).body("Failed to get unread count");
        }
    }

    @PreAuthorize("hasRole('PARENT')")
    @GetMapping("/notifications/recent")
    public ResponseEntity<?> getRecentNotifications(Authentication authentication) {
        try {
            String username = authentication.getName();
            Optional<User> parentOpt = userRepository.findByUsername(username);
            if (parentOpt.isEmpty()) return ResponseEntity.status(404).body("Parent not found");

            User parent = parentOpt.get();
            List<Notification> recent = notificationService.getRecentNotifications(parent.getId(), 5);

            return ResponseEntity.ok(recent);
        } catch (Exception e) {
            return ResponseEntity.status(500).body("Failed to fetch recent notifications");
        }
    }

    @PreAuthorize("hasRole('PARENT')")
    @PostMapping("/notifications/{notificationId}/read")
    public ResponseEntity<?> markNotificationAsRead(@PathVariable Long notificationId, Authentication authentication) {
        try {
            String username = authentication.getName();
            Optional<User> parentOpt = userRepository.findByUsername(username);
            if (parentOpt.isEmpty()) return ResponseEntity.status(404).body("Parent not found");

            User parent = parentOpt.get();
            notificationService.markAsRead(notificationId, parent.getId());

            return ResponseEntity.ok(Map.of("message", "Notification marked as read"));
        } catch (Exception e) {
            return ResponseEntity.status(500).body("Failed to mark notification as read");
        }
    }

    @PreAuthorize("hasRole('PARENT')")
    @PostMapping("/notifications/mark-all-read")
    public ResponseEntity<?> markAllNotificationsAsRead(Authentication authentication) {
        try {
            String username = authentication.getName();
            Optional<User> parentOpt = userRepository.findByUsername(username);
            if (parentOpt.isEmpty()) return ResponseEntity.status(404).body("Parent not found");

            User parent = parentOpt.get();
            notificationService.markAllAsRead(parent.getId());

            return ResponseEntity.ok(Map.of("message", "All notifications marked as read"));
        } catch (Exception e) {
            return ResponseEntity.status(500).body("Failed to mark all notifications as read");
        }
    }
}
