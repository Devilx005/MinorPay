package com.wallet.gpayminor.controller;

import com.wallet.gpayminor.dto.TransactionDTO;
import com.wallet.gpayminor.model.Role;
import com.wallet.gpayminor.model.User;
import com.wallet.gpayminor.repository.UserRepository;
import com.wallet.gpayminor.service.TransactionService;
import com.wallet.gpayminor.service.NotificationService;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.data.domain.Page;
import org.springframework.format.annotation.DateTimeFormat;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

import java.security.Principal;
import java.time.LocalDateTime;
import java.util.List;
import java.util.Optional;

@RestController
@RequestMapping("/api/transactions")
public class TransactionController {

    @Autowired
    private TransactionService transactionService;

    @Autowired
    private UserRepository userRepository;

    @Autowired
    private NotificationService notificationService;

    // ✅ FIXED: Enhanced parent transactions endpoint with better error handling
    @GetMapping("/parent")
    public ResponseEntity<?> getParentTransactions(Principal principal) {
        try {
            System.out.println("🔄 GET /api/transactions/parent called");
            System.out.println("📝 Principal name: " + (principal != null ? principal.getName() : "null"));

            if (principal == null) {
                System.out.println("❌ Principal is null - user not authenticated");
                return ResponseEntity.status(401).body("Authentication required");
            }

            String username = principal.getName();
            System.out.println("🔍 Looking for parent with username: " + username);

            Optional<User> parentOptional = userRepository.findByUsername(username);
            if (parentOptional.isEmpty()) {
                System.out.println("❌ Parent not found with username: " + username);
                return ResponseEntity.status(404).body("Parent account not found. Username: " + username);
            }

            User parent = parentOptional.get();
            System.out.println("✅ Parent found: " + parent.getName() + " (ID: " + parent.getId() + ", Role: " + parent.getRole() + ")");

            // ✅ Verify the user is actually a parent
            if (parent.getRole() != Role.PARENT) {
                System.out.println("❌ User is not a parent. Role: " + parent.getRole());
                return ResponseEntity.status(403).body("Access denied: User is not a parent. Current role: " + parent.getRole());
            }

            System.out.println("🔄 Fetching transactions for parent ID: " + parent.getId());
            List<TransactionDTO> transactions = transactionService.getTransactionsForUser(parent.getId());
            System.out.println("✅ Found " + transactions.size() + " transactions for parent");

            // ✅ Log sample transaction data (first 2 transactions)
            if (!transactions.isEmpty()) {
                System.out.println("📊 Sample transactions:");
                for (int i = 0; i < Math.min(transactions.size(), 2); i++) {
                    TransactionDTO tx = transactions.get(i);
                    System.out.println("  - Transaction " + (i+1) + ": ID=" + tx.getId() +
                            ", Amount=" + tx.getAmount() +
                            ", Description=" + tx.getDescription() +
                            ", Timestamp=" + tx.getTimestamp());
                }
            }

            return ResponseEntity.ok(transactions);

        } catch (Exception e) {
            System.out.println("❌ Exception in getParentTransactions:");
            System.out.println("   Exception type: " + e.getClass().getSimpleName());
            System.out.println("   Exception message: " + e.getMessage());
            e.printStackTrace();

            // ✅ Return more specific error information
            return ResponseEntity.status(500).body(
                    "Failed to fetch parent transactions: " + e.getClass().getSimpleName() + " - " + e.getMessage()
            );
        }
    }

    // ✅ ENHANCED: Basic transfer endpoint with notifications
    @PostMapping("/send")
    public ResponseEntity<String> sendMoney(@RequestBody com.wallet.gpayminor.model.TransactionRequest request) {
        try {
            transactionService.sendMoney(request.getSenderId(), request.getReceiverId(), request.getAmount());

            // 🔔 Notify sender
            notificationService.sendNotification(
                    request.getSenderId(),
                    "💸 You sent ₹" + request.getAmount() + " to user ID " + request.getReceiverId()
            );

            // 🔔 Notify receiver
            notificationService.sendNotification(
                    request.getReceiverId(),
                    "💰 You received ₹" + request.getAmount() + " from user ID " + request.getSenderId()
            );

            // ✅ If sender is CHILD → notify their parent as well
            User sender = userRepository.findById(request.getSenderId())
                    .orElseThrow(() -> new RuntimeException("Sender not found"));

            if (sender.getRole() == Role.CHILD && sender.getParent() != null) {
                notificationService.sendNotification(
                        sender.getParent().getId(),
                        "👦 Your child " + sender.getName() + " spent ₹" + request.getAmount()
                                + " (sent to user ID " + request.getReceiverId() + ")"
                );
            }

            return ResponseEntity.ok("Transaction successful");
        } catch (Exception e) {
            return ResponseEntity.status(500).body("Transaction failed: " + e.getMessage());
        }
    }

    // ✅ Get logged-in child's transactions (child's dashboard)
    @GetMapping("/child")
    public ResponseEntity<?> getLoggedInChildTransactions(Principal principal) {
        try {
            System.out.println("🔄 GET /api/transactions/child called");

            if (principal == null) {
                return ResponseEntity.status(401).body("Authentication required");
            }

            User child = userRepository.findByUsername(principal.getName())
                    .orElseThrow(() -> new RuntimeException("Child not found"));

            if (child.getRole() != Role.CHILD) {
                return ResponseEntity.status(403).body("Access denied: User is not a child");
            }

            List<TransactionDTO> transactions = transactionService.getTransactionsForChild(child.getId());
            return ResponseEntity.ok(transactions);

        } catch (Exception e) {
            System.out.println("❌ Exception in getLoggedInChildTransactions: " + e.getMessage());
            return ResponseEntity.status(500).body("Failed to fetch child transactions: " + e.getMessage());
        }
    }

    // ✅ Parent requesting a specific child's transactions
    @GetMapping("/parent/transactions/{childId}")
    public ResponseEntity<?> getChildTransactionsForParent(
            @PathVariable Long childId,
            Principal principal
    ) {
        try {
            if (principal == null) {
                return ResponseEntity.status(401).body("Authentication required");
            }

            User requester = userRepository.findByUsername(principal.getName())
                    .orElseThrow(() -> new RuntimeException("User not found"));

            // If requester is parent → allow any childId they own
            if (requester.getRole() == Role.PARENT) {
                List<TransactionDTO> transactions = transactionService.getTransactionsForChild(childId);
                return ResponseEntity.ok(transactions);
            }

            // If requester is child → only allow their own childId
            if (requester.getRole() == Role.CHILD) {
                if (!requester.getId().equals(childId)) {
                    return ResponseEntity.status(403).body("Access denied: You can only view your own transactions");
                }
                List<TransactionDTO> transactions = transactionService.getTransactionsForChild(childId);
                return ResponseEntity.ok(transactions);
            }

            return ResponseEntity.status(403).body("Access denied");

        } catch (Exception e) {
            System.out.println("❌ Exception in getChildTransactionsForParent: " + e.getMessage());
            return ResponseEntity.status(500).body("Failed to fetch child transactions: " + e.getMessage());
        }
    }

    // ✅ Generic: get all transactions for a user
    @GetMapping("/user/{userId}")
    public ResponseEntity<?> getTransactions(@PathVariable Long userId) {
        try {
            List<TransactionDTO> transactions = transactionService.getTransactionsForUser(userId);
            return ResponseEntity.ok(transactions);
        } catch (Exception e) {
            return ResponseEntity.status(500).body("Failed to fetch transactions: " + e.getMessage());
        }
    }

    // ✅ Filter by date range
    @GetMapping("/user/{userId}/date-range")
    public ResponseEntity<?> filterByDateRange(
            @PathVariable Long userId,
            @RequestParam @DateTimeFormat(iso = DateTimeFormat.ISO.DATE_TIME) LocalDateTime start,
            @RequestParam @DateTimeFormat(iso = DateTimeFormat.ISO.DATE_TIME) LocalDateTime end
    ) {
        try {
            List<TransactionDTO> transactions = transactionService.getTransactionsByDateRange(userId, start, end);
            return ResponseEntity.ok(transactions);
        } catch (Exception e) {
            return ResponseEntity.status(500).body("Failed to filter transactions: " + e.getMessage());
        }
    }

    // ✅ Filter by min amount
    @GetMapping("/user/{userId}/min-amount")
    public ResponseEntity<?> filterByAmount(
            @PathVariable Long userId,
            @RequestParam Double min
    ) {
        try {
            List<TransactionDTO> transactions = transactionService.getTransactionsByMinAmount(userId, min);
            return ResponseEntity.ok(transactions);
        } catch (Exception e) {
            return ResponseEntity.status(500).body("Failed to filter transactions: " + e.getMessage());
        }
    }

    // ✅ Paginated
    @GetMapping("/user/{userId}/page")
    public ResponseEntity<?> getPaginated(
            @PathVariable Long userId,
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "10") int size
    ) {
        try {
            Page<TransactionDTO> transactions = transactionService.getPaginatedTransactions(userId, page, size);
            return ResponseEntity.ok(transactions);
        } catch (Exception e) {
            return ResponseEntity.status(500).body("Failed to fetch paginated transactions: " + e.getMessage());
        }
    }
}
