package com.wallet.gpayminor.repository;

import com.wallet.gpayminor.model.Notification;
import com.wallet.gpayminor.model.NotificationType;
import com.wallet.gpayminor.model.NotificationPriority;
import com.wallet.gpayminor.model.User;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.stereotype.Repository;
import org.springframework.transaction.annotation.Transactional;

import java.time.LocalDateTime;
import java.util.List;

@Repository
public interface NotificationRepository extends JpaRepository<Notification, Long> {

    // ✅ Basic methods with consistent field names
    List<Notification> findByUser_IdAndIsReadFalse(Long userId);

    @Modifying
    @Transactional
    @Query("UPDATE Notification n SET n.isRead = true WHERE n.user.id = :userId AND n.isRead = false")
    void markAllAsRead(Long userId);

    List<Notification> findByUser_IdOrderByCreatedAtDesc(Long userId);

    // ✅ Enhanced methods using User entity
    List<Notification> findByUserOrderByCreatedAtDesc(User user);

    @Query("SELECT n FROM Notification n WHERE n.user = :user AND n.isRead = false " +
            "ORDER BY n.priority DESC, n.createdAt DESC")
    List<Notification> findUnreadNotificationsSorted(@Param("user") User user);

    long countByUserAndIsReadFalse(User user);
    long countByUser_IdAndIsReadFalse(Long userId);

    List<Notification> findByUserAndTypeOrderByCreatedAtDesc(User user, NotificationType type);
    List<Notification> findByUserAndPriorityOrderByCreatedAtDesc(User user, NotificationPriority priority);

    @Query("SELECT n FROM Notification n WHERE n.user = :user AND n.createdAt >= :since " +
            "ORDER BY n.createdAt DESC")
    List<Notification> findRecentNotifications(@Param("user") User user, @Param("since") LocalDateTime since);

    // ✅ FIXED: Removed problematic DATE() and CURRENT_DATE - use parameter-based approach
    @Query("SELECT n FROM Notification n WHERE n.user = :user AND n.createdAt >= :startOfDay AND n.createdAt < :endOfDay " +
            "ORDER BY n.createdAt DESC")
    List<Notification> findTodaysNotifications(@Param("user") User user,
                                               @Param("startOfDay") LocalDateTime startOfDay,
                                               @Param("endOfDay") LocalDateTime endOfDay);

    // ✅ FIXED: Use Spring Data JPA method naming instead of custom LIMIT queries
    List<Notification> findTop5ByUserOrderByCreatedAtDesc(User user);
    List<Notification> findTop10ByUserOrderByCreatedAtDesc(User user);

    // ✅ Mark as read methods
    @Modifying
    @Transactional
    @Query("UPDATE Notification n SET n.isRead = true WHERE n.id = :id AND n.user = :user")
    int markAsRead(@Param("id") Long id, @Param("user") User user);

    @Modifying
    @Transactional
    @Query("UPDATE Notification n SET n.isRead = true WHERE n.id = :id AND n.user.id = :userId")
    int markAsReadByUserId(@Param("id") Long id, @Param("userId") Long userId);

    @Modifying
    @Transactional
    @Query("UPDATE Notification n SET n.isRead = true WHERE n.user = :user AND n.isRead = false")
    int markAllAsReadForUser(@Param("user") User user);

    @Modifying
    @Transactional
    @Query("UPDATE Notification n SET n.isRead = true WHERE n.user = :user AND n.type = :type AND n.isRead = false")
    int markTypeAsRead(@Param("user") User user, @Param("type") NotificationType type);

    // ✅ Cleanup and utility methods
    @Modifying
    @Transactional
    @Query("DELETE FROM Notification n WHERE n.user = :user AND n.isRead = true AND n.createdAt < :before")
    int deleteOldReadNotifications(@Param("user") User user, @Param("before") LocalDateTime before);

    @Modifying
    @Transactional
    void deleteByUser(User user);

    @Query("SELECT n FROM Notification n WHERE n.user = :user AND n.actionUrl IS NOT NULL " +
            "ORDER BY n.createdAt DESC")
    List<Notification> findInteractiveNotifications(@Param("user") User user);

    // ✅ Statistics queries
    @Query("SELECT COUNT(n) FROM Notification n WHERE n.createdAt >= :since")
    long countNotificationsSince(@Param("since") LocalDateTime since);

    @Query("SELECT n.type, COUNT(n) FROM Notification n WHERE n.createdAt >= :since GROUP BY n.type")
    List<Object[]> getNotificationStatsByType(@Param("since") LocalDateTime since);

    // ✅ Search functionality
    @Query("SELECT n FROM Notification n WHERE n.user = :user AND " +
            "(LOWER(n.title) LIKE LOWER(CONCAT('%', :search, '%')) OR " +
            "LOWER(n.message) LIKE LOWER(CONCAT('%', :search, '%'))) " +
            "ORDER BY n.createdAt DESC")
    List<Notification> searchNotifications(@Param("user") User user, @Param("search") String search);
}
