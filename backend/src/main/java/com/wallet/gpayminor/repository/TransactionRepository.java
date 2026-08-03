package com.wallet.gpayminor.repository;

import com.wallet.gpayminor.model.Transaction;
import com.wallet.gpayminor.model.TransactionType;
import com.wallet.gpayminor.model.User;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.time.LocalDateTime;
import java.util.List;

public interface TransactionRepository extends JpaRepository<Transaction, Long> {

    // ✅ Existing methods - All transactions (sender or receiver)
    @Query("SELECT DISTINCT t FROM Transaction t WHERE t.sender = :user OR t.receiver = :user ORDER BY t.timestamp DESC")
    List<Transaction> findDistinctByUser(@Param("user") User user);

    // ✅ Existing - With pagination
    @Query("SELECT DISTINCT t FROM Transaction t WHERE t.sender = :user OR t.receiver = :user ORDER BY t.timestamp DESC")
    Page<Transaction> findDistinctByUser(@Param("user") User user, Pageable pageable);

    // ✅ Existing - Filter by date range
    @Query("SELECT DISTINCT t FROM Transaction t " +
            "WHERE (t.sender = :user OR t.receiver = :user) " +
            "AND t.timestamp BETWEEN :start AND :end " +
            "ORDER BY t.timestamp DESC")
    List<Transaction> findByUserAndTimestampBetween(@Param("user") User user,
                                                    @Param("start") LocalDateTime start,
                                                    @Param("end") LocalDateTime end);

    // ✅ Existing - Filter by minimum amount
    @Query("SELECT DISTINCT t FROM Transaction t " +
            "WHERE (t.sender = :user OR t.receiver = :user) " +
            "AND t.amount >= :minAmount " +
            "ORDER BY t.timestamp DESC")
    List<Transaction> findByUserAndAmountGreaterThanEqual(@Param("user") User user,
                                                          @Param("minAmount") Double minAmount);

    // ✅ NEW: Basic finder methods for ₹1000 initialization
    @Query("SELECT t FROM Transaction t WHERE t.receiver = :receiver ORDER BY t.timestamp DESC")
    List<Transaction> findByReceiver(@Param("receiver") User receiver);

    @Query("SELECT t FROM Transaction t WHERE t.sender = :sender ORDER BY t.timestamp DESC")
    List<Transaction> findBySender(@Param("sender") User sender);

    @Query("SELECT t FROM Transaction t WHERE t.receiver = :receiver AND t.type = :type ORDER BY t.timestamp DESC")
    List<Transaction> findByReceiverAndType(@Param("receiver") User receiver, @Param("type") TransactionType type);

    @Query("SELECT t FROM Transaction t WHERE t.sender = :sender AND t.type = :type ORDER BY t.timestamp DESC")
    List<Transaction> findBySenderAndType(@Param("sender") User sender, @Param("type") TransactionType type);

    // ✅ FIX: Added missing method used by AuthController.getParentAnalytics()
    @Query("SELECT DISTINCT t FROM Transaction t WHERE t.sender IN :users OR t.receiver IN :users ORDER BY t.timestamp DESC")
    List<Transaction> findByUserIn(@Param("users") List<User> users);
}