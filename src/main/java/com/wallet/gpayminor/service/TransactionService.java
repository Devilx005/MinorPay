package com.wallet.gpayminor.service;

import com.wallet.gpayminor.dto.TransactionDTO;
import com.wallet.gpayminor.model.Transaction;
import com.wallet.gpayminor.model.TransactionType;
import com.wallet.gpayminor.model.User;
import com.wallet.gpayminor.repository.TransactionRepository;
import com.wallet.gpayminor.repository.UserRepository;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.data.domain.*;
import org.springframework.stereotype.Service;

import java.math.BigDecimal;  // ✅ ESSENTIAL: Added import
import java.time.LocalDateTime;
import java.util.List;

@Service
public class TransactionService {

    @Autowired
    private UserRepository userRepository;

    @Autowired
    private TransactionRepository transactionRepository;

    @Autowired
    private NotificationService notificationService;

    // ✅ Send money (parent → child or child → parent) - ESSENTIAL FIXES
    public void sendMoney(Long senderId, Long receiverId, Double amount) {
        // ✅ ESSENTIAL FIX: Convert double to BigDecimal for comparison
        BigDecimal amountBD = BigDecimal.valueOf(amount);
        if (amountBD.compareTo(BigDecimal.ZERO) <= 0) {
            throw new IllegalArgumentException("Amount must be greater than 0");
        }

        User sender = userRepository.findById(senderId)
                .orElseThrow(() -> new RuntimeException("Sender not found"));
        User receiver = userRepository.findById(receiverId)
                .orElseThrow(() -> new RuntimeException("Receiver not found"));

        // ✅ ESSENTIAL FIX: Use compareTo for BigDecimal comparison
        if (sender.getBalance().compareTo(amountBD) < 0) {
            throw new IllegalArgumentException("Insufficient balance");
        }

        // ✅ ESSENTIAL FIX: Use BigDecimal methods for arithmetic
        sender.setBalance(sender.getBalance().subtract(amountBD));
        receiver.setBalance(receiver.getBalance().add(amountBD));
        userRepository.save(sender);
        userRepository.save(receiver);

        // Save transaction (keeping original amount as Double for Transaction entity)
        Transaction transaction = new Transaction(
                sender,
                receiver,
                amount,
                "Transfer",
                TransactionType.DEBIT
        );
        transactionRepository.save(transaction);

        // Notifications
        notificationService.sendNotification(sender.getId(),
                "You sent ₹" + amount + " to " + receiver.getName());
        notificationService.sendNotification(receiver.getId(),
                "You received ₹" + amount + " from " + sender.getName());
    }

    // ✅ Convert entity → DTO relative to current user
    private TransactionDTO mapToDTO(Transaction txn, Long userId) {
        String direction;
        String formattedDescription;

        boolean isReceiver = txn.getReceiver() != null && txn.getReceiver().getId().equals(userId);
        boolean isSender = txn.getSender() != null && txn.getSender().getId().equals(userId);

        if (isReceiver) {
            direction = "CREDIT";
            formattedDescription = String.format("CREDIT ₹%.2f (received from %s)",
                    txn.getAmount(),
                    txn.getSender() != null ? txn.getSender().getUsername() : "Unknown");
        } else if (isSender) {
            direction = "DEBIT";
            formattedDescription = String.format("DEBIT ₹%.2f (sent to %s)",
                    txn.getAmount(),
                    txn.getReceiver() != null ? txn.getReceiver().getUsername() : "Unknown");
        } else {
            direction = txn.getType() != null ? txn.getType().toString() : "UNKNOWN";
            formattedDescription = String.format("%s ₹%.2f (%s)",
                    direction,
                    txn.getAmount(),
                    txn.getDescription() != null ? txn.getDescription() : "Transaction");
        }

        return new TransactionDTO(
                txn.getId(),
                txn.getSender() != null ? txn.getSender().getUsername() : null,
                txn.getReceiver() != null ? txn.getReceiver().getUsername() : null,
                txn.getAmount(),
                txn.getTimestamp(),
                txn.getDescription(),
                txn.getType() != null ? txn.getType().toString() : "UNKNOWN",
                direction,
                formattedDescription   // ✅ New professional string
        );
    }

    // ✅ Get all transactions for a user
    public List<TransactionDTO> getTransactionsForUser(Long userId) {
        User user = userRepository.findById(userId)
                .orElseThrow(() -> new RuntimeException("User not found"));

        List<Transaction> transactions = transactionRepository.findDistinctByUser(user);

        return transactions.stream()
                .map(txn -> mapToDTO(txn, userId))
                .toList();
    }

    // ✅ Get transactions for a child (child perspective)
    public List<TransactionDTO> getTransactionsForChild(Long childId) {
        User child = userRepository.findById(childId)
                .orElseThrow(() -> new RuntimeException("Child not found"));

        List<Transaction> transactions = transactionRepository.findDistinctByUser(child);

        return transactions.stream()
                .map(txn -> mapToDTO(txn, child.getId()))
                .toList();
    }

    // ✅ Filter by date range
    public List<TransactionDTO> getTransactionsByDateRange(Long userId, LocalDateTime start, LocalDateTime end) {
        User user = userRepository.findById(userId)
                .orElseThrow(() -> new RuntimeException("User not found"));

        List<Transaction> transactions =
                transactionRepository.findByUserAndTimestampBetween(user, start, end);

        return transactions.stream().map(txn -> mapToDTO(txn, userId)).toList();
    }

    // ✅ Filter by minimum amount
    public List<TransactionDTO> getTransactionsByMinAmount(Long userId, Double minAmount) {
        User user = userRepository.findById(userId)
                .orElseThrow(() -> new RuntimeException("User not found"));

        List<Transaction> transactions =
                transactionRepository.findByUserAndAmountGreaterThanEqual(user, minAmount);

        return transactions.stream().map(txn -> mapToDTO(txn, userId)).toList();
    }

    // ✅ Paginated transactions
    public Page<TransactionDTO> getPaginatedTransactions(Long userId, int page, int size) {
        User user = userRepository.findById(userId)
                .orElseThrow(() -> new RuntimeException("User not found"));

        Pageable pageable = PageRequest.of(page, size, Sort.by("timestamp").descending());
        Page<Transaction> transactionPage = transactionRepository.findDistinctByUser(user, pageable);

        return transactionPage.map(txn -> mapToDTO(txn, userId));
    }
}
