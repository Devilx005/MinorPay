package com.wallet.gpayminor.service;

import com.wallet.gpayminor.model.*;
import com.wallet.gpayminor.repository.UserRepository;
import com.wallet.gpayminor.repository.NotificationRepository;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.stereotype.Service;
import jakarta.transaction.Transactional;

import java.math.BigDecimal;  // ✅ ESSENTIAL: Added import
import java.time.LocalDateTime;
import java.util.List;
import java.util.stream.Collectors;

@Service
public class NotificationService {

    @Autowired
    private UserRepository userRepository;

    @Autowired
    private NotificationRepository notificationRepository;

    // ✅ CORE NOTIFICATION METHODS

    /**
     * Send basic notification to user
     */
    public void sendNotification(Long userId, String message) {
        User user = userRepository.findById(userId)
                .orElseThrow(() -> new IllegalArgumentException("User not found with ID: " + userId));

        Notification notification = new Notification();
        notification.setUser(user);
        notification.setMessage(message);
        notification.setRead(false);
        notification.setCreatedAt(LocalDateTime.now());

        // Enhanced: Add default values for rich notifications
        notification.setTitle("Notification");
        notification.setType(NotificationType.SYSTEM);
        notification.setIcon("🔔");
        notification.setColor("#6c757d");
        notification.setPriority(NotificationPriority.MEDIUM);

        notificationRepository.save(notification);
        System.out.println("✅ Notification saved for " + user.getName() + ": " + message);
    }

    /**
     * Get all notifications for user (newest first)
     */
    public List<Notification> getAllNotifications(Long userId) {
        validateUser(userId);
        return notificationRepository.findByUser_IdOrderByCreatedAtDesc(userId);
    }

    /**
     * Get unread notifications for user
     */
    public List<Notification> getUnreadNotifications(Long userId) {
        validateUser(userId);
        return notificationRepository.findByUser_IdAndIsReadFalse(userId);
    }

    /**
     * Get unread notification count (for badge)
     */
    public long getUnreadCount(Long userId) {
        validateUser(userId);
        return notificationRepository.countByUser_IdAndIsReadFalse(userId);
    }

    /**
     * Mark all notifications as read for user
     */
    @Transactional
    public void markAllAsRead(Long userId) {
        validateUser(userId);
        notificationRepository.markAllAsRead(userId);
        System.out.println("✅ All notifications marked as read for user ID: " + userId);
    }

    /**
     * Mark single notification as read
     */
    @Transactional
    public void markAsRead(Long notificationId) {
        Notification notification = notificationRepository.findById(notificationId)
                .orElseThrow(() -> new IllegalArgumentException("Notification not found with ID: " + notificationId));

        if (!notification.isRead()) {
            notification.setRead(true);
            notificationRepository.save(notification);
            System.out.println("✅ Notification " + notificationId + " marked as read");
        }
    }

    /**
     * Mark specific notification as read by user ID (security check)
     */
    @Transactional
    public void markAsRead(Long notificationId, Long userId) {
        validateUser(userId);
        int updated = notificationRepository.markAsReadByUserId(notificationId, userId);
        if (updated > 0) {
            System.out.println("✅ Notification " + notificationId + " marked as read for user " + userId);
        }
    }

    // ✅ RICH NOTIFICATION METHODS (Like Banking/Social Media Apps)

    /**
     * 💰 CHILD SPENDING ALERT (like bank transaction notifications)
     */
    public void sendChildSpendingAlert(User child, double amount, String description) {
        User parent = child.getParent();
        if (parent == null) {
            System.out.println("⚠️ Cannot send spending alert - child has no parent: " + child.getName());
            return;
        }

        String title = "💰 Child Spending Alert";
        String message = String.format("%s spent ₹%.2f%s",
                child.getName(),
                amount,
                description != null && !description.isEmpty() ? " on " + description : "");

        createRichNotification(parent, title, message, NotificationType.CHILD_SPEND,
                "/parent/transactions", NotificationPriority.HIGH);

        System.out.println("✅ Child spending alert sent to " + parent.getName());
    }

    /**
     * 💸 MONEY REQUEST ALERT (like payment request notifications)
     */
    public void sendMoneyRequestAlert(User parent, User child, double amount, String purpose) {
        String title = "💸 Money Request";
        String message = String.format("%s requests ₹%.2f for %s",
                child.getName(),
                amount,
                purpose != null && !purpose.isEmpty() ? purpose : "general use");

        createRichNotification(parent, title, message, NotificationType.MONEY_REQUEST,
                "/parent/approvals", NotificationPriority.HIGH);

        System.out.println("✅ Money request alert sent to " + parent.getName());
    }

    /**
     * ✅ APPROVAL RESULT (like payment confirmation)
     */
    public void sendApprovalResult(User child, User parent, double amount, boolean approved) {
        String title = approved ? "✅ Request Approved!" : "❌ Request Rejected";
        String message = String.format("Your ₹%.2f request was %s by %s",
                amount,
                approved ? "approved" : "rejected",
                parent.getName());

        NotificationType type = approved ? NotificationType.APPROVAL_APPROVED : NotificationType.APPROVAL_REJECTED;
        NotificationPriority priority = approved ? NotificationPriority.MEDIUM : NotificationPriority.HIGH;

        createRichNotification(child, title, message, type, "/child/approvals", priority);

        System.out.println("✅ Approval result sent to " + child.getName() + " - " + (approved ? "APPROVED" : "REJECTED"));
    }

    /**
     * 💵 MONEY RECEIVED (like money transfer confirmation)
     */
    public void sendMoneyReceivedAlert(User child, double amount, User from) {
        String title = "💵 Money Received!";
        String message = String.format("You received ₹%.2f from %s", amount, from.getName());

        createRichNotification(child, title, message, NotificationType.MONEY_RECEIVED,
                "/child/dashboard", NotificationPriority.MEDIUM);

        System.out.println("✅ Money received alert sent to " + child.getName());
    }

    /**
     * ⚠️ LOW BALANCE ALERT (like bank low balance alerts) - ESSENTIAL FIX
     */
    public void sendLowBalanceAlert(User user, double currentBalance, double threshold) {
        String title = "⚠️ Low Balance Alert";
        String message = String.format("Your balance (₹%.2f) is below ₹%.2f. Consider adding more funds.",
                currentBalance, threshold);

        createRichNotification(user, title, message, NotificationType.BALANCE_LOW,
                "/dashboard", NotificationPriority.HIGH);

        System.out.println("✅ Low balance alert sent to " + user.getName());
    }

    /**
     * 🎉 WELCOME NOTIFICATION (like app welcome messages)
     */
    public void sendWelcomeNotification(User user) {
        String title = "🎉 Welcome to GPay Minor!";
        String message = String.format("Hi %s! Your account has been created successfully. " +
                "Start managing your family wallet today!", user.getName());

        createRichNotification(user, title, message, NotificationType.WELCOME,
                "/dashboard", NotificationPriority.LOW);

        System.out.println("✅ Welcome notification sent to " + user.getName());
    }

    /**
     * 🔗 PARENT LINKED NOTIFICATION
     */
    public void sendParentLinkedNotification(User child, User parent) {
        String title = "🔗 Parent Account Linked!";
        String message = String.format("You are now connected to %s's account. " +
                "You can start using your wallet!", parent.getName());

        createRichNotification(child, title, message, NotificationType.PARENT_LINKED,
                "/child/dashboard", NotificationPriority.MEDIUM);

        System.out.println("✅ Parent linked notification sent to " + child.getName());
    }

    /**
     * 🔐 SECURITY NOTIFICATION (like login alerts)
     */
    public void sendSecurityAlert(User user, String activity, String location) {
        String title = "🔐 Security Alert";
        String message = String.format("New %s detected from %s. If this wasn't you, please secure your account.",
                activity, location);

        createRichNotification(user, title, message, NotificationType.SYSTEM,
                "/profile/security", NotificationPriority.HIGH);

        System.out.println("✅ Security alert sent to " + user.getName());
    }

    /**
     * 💳 LIMIT UPDATE NOTIFICATION
     */
    public void sendLimitUpdateNotification(User child, String limitType, double newLimit, User updatedBy) {
        String title = "💳 Spending Limit Updated";
        String message = String.format("Your %s limit has been updated to ₹%.2f by %s",
                limitType.toLowerCase(), newLimit, updatedBy.getName());

        createRichNotification(child, title, message, NotificationType.SYSTEM,
                "/child/limits", NotificationPriority.MEDIUM);

        System.out.println("✅ Limit update notification sent to " + child.getName());
    }

    // ✅ UTILITY METHODS FOR FRONTEND

    /**
     * Get recent notifications (for dropdown) - FIXED METHOD
     */
    public List<Notification> getRecentNotifications(Long userId, int limit) {
        validateUser(userId);
        User user = userRepository.findById(userId).orElseThrow();

        if (limit <= 5) {
            return notificationRepository.findTop5ByUserOrderByCreatedAtDesc(user);
        } else {
            return notificationRepository.findTop10ByUserOrderByCreatedAtDesc(user);
        }
    }

    /**
     * Get notifications by type (like "Show all spending alerts")
     */
    public List<Notification> getNotificationsByType(Long userId, NotificationType type) {
        validateUser(userId);
        User user = userRepository.findById(userId).orElseThrow();

        try {
            return notificationRepository.findByUserAndTypeOrderByCreatedAtDesc(user, type);
        } catch (Exception e) {
            // Fallback: Filter manually if repository method doesn't exist
            return getAllNotifications(userId).stream()
                    .filter(n -> n.getType() == type)
                    .collect(Collectors.toList());
        }
    }

    /**
     * Get notifications from last N days
     */
    public List<Notification> getRecentNotificationsSince(Long userId, int days) {
        validateUser(userId);
        User user = userRepository.findById(userId).orElseThrow();
        LocalDateTime since = LocalDateTime.now().minusDays(days);

        try {
            return notificationRepository.findRecentNotifications(user, since);
        } catch (Exception e) {
            // Fallback: Filter manually
            return getAllNotifications(userId).stream()
                    .filter(n -> n.getCreatedAt().isAfter(since))
                    .collect(Collectors.toList());
        }
    }

    /**
     * Get today's notifications
     */
    public List<Notification> getTodaysNotifications(Long userId) {
        validateUser(userId);
        User user = userRepository.findById(userId).orElseThrow();

        LocalDateTime startOfDay = LocalDateTime.now().toLocalDate().atStartOfDay();
        LocalDateTime endOfDay = startOfDay.plusDays(1);

        try {
            return notificationRepository.findTodaysNotifications(user, startOfDay, endOfDay);
        } catch (Exception e) {
            // Fallback: Use recent notifications method
            return getRecentNotificationsSince(userId, 1);
        }
    }

    /**
     * Search notifications by content
     */
    public List<Notification> searchNotifications(Long userId, String query) {
        validateUser(userId);
        User user = userRepository.findById(userId).orElseThrow();

        try {
            return notificationRepository.searchNotifications(user, query);
        } catch (Exception e) {
            // Fallback: Search manually
            String lowerQuery = query.toLowerCase();
            return getAllNotifications(userId).stream()
                    .filter(n -> n.getTitle().toLowerCase().contains(lowerQuery) ||
                            n.getMessage().toLowerCase().contains(lowerQuery))
                    .collect(Collectors.toList());
        }
    }

    /**
     * Get high priority unread notifications
     */
    public List<Notification> getHighPriorityNotifications(Long userId) {
        validateUser(userId);
        return getUnreadNotifications(userId).stream()
                .filter(n -> n.getPriority() == NotificationPriority.HIGH)
                .collect(Collectors.toList());
    }

    // ✅ MAINTENANCE METHODS

    /**
     * Clean up old read notifications (call periodically)
     */
    @Transactional
    public void cleanupOldNotifications(Long userId) {
        validateUser(userId);
        User user = userRepository.findById(userId).orElseThrow();
        LocalDateTime cutoff = LocalDateTime.now().minusDays(30);

        try {
            int deleted = notificationRepository.deleteOldReadNotifications(user, cutoff);
            System.out.println("🧹 Cleaned up " + deleted + " old notifications for user " + userId);
        } catch (Exception e) {
            // Fallback: Manual cleanup
            List<Notification> oldNotifications = getAllNotifications(userId).stream()
                    .filter(n -> n.isRead() && n.getCreatedAt().isBefore(cutoff))
                    .collect(Collectors.toList());

            notificationRepository.deleteAll(oldNotifications);
            System.out.println("🧹 Manual cleanup: Removed " + oldNotifications.size() + " old notifications");
        }
    }

    /**
     * Delete all notifications for user (for account deletion)
     */
    @Transactional
    public void deleteAllUserNotifications(Long userId) {
        validateUser(userId);
        User user = userRepository.findById(userId).orElseThrow();

        try {
            notificationRepository.deleteByUser(user);
            System.out.println("🗑️ Deleted all notifications for user: " + user.getName());
        } catch (Exception e) {
            // Fallback: Delete manually
            List<Notification> userNotifications = getAllNotifications(userId);
            notificationRepository.deleteAll(userNotifications);
            System.out.println("🗑️ Manual deletion: Removed " + userNotifications.size() + " notifications");
        }
    }

    /**
     * Get notification statistics for user
     */
    public NotificationStats getNotificationStats(Long userId) {
        validateUser(userId);

        List<Notification> allNotifications = getAllNotifications(userId);
        long unreadCount = getUnreadCount(userId);
        long highPriorityCount = allNotifications.stream()
                .filter(n -> n.getPriority() == NotificationPriority.HIGH && !n.isRead())
                .count();

        return new NotificationStats(
                allNotifications.size(),
                unreadCount,
                highPriorityCount,
                getRecentNotificationsSince(userId, 7).size()
        );
    }

    // ✅ INTEGRATION METHODS (Use these in your controllers)

    /**
     * Handle child spending event - ESSENTIAL FIX
     */
    @Transactional
    public void onChildSpending(User child, double amount, String description) {
        // Send spending alert to parent
        sendChildSpendingAlert(child, amount, description);

        // ✅ ESSENTIAL FIX: Use getBalance() instead of getBalanceValue()
        BigDecimal balance = child.getBalance();
        double balanceDouble = balance.doubleValue();

        // Check for low balance and notify child
        if (balanceDouble < 100.0) {
            sendLowBalanceAlert(child, balanceDouble, 100.0);
        }

        // Send security alert if large amount
        if (amount > 1000.0) {
            User parent = child.getParent();
            if (parent != null) {
                sendSecurityAlert(parent, "Large transaction by " + child.getName(), "Child Account");
            }
        }
    }

    /**
     * Handle spending approval event
     */
    @Transactional
    public void onSpendingApproval(User child, User parent, double amount, boolean approved) {
        // Send approval result to child
        sendApprovalResult(child, parent, amount, approved);

        // If approved, send money received notification
        if (approved) {
            sendMoneyReceivedAlert(child, amount, parent);
        }
    }

    /**
     * Handle user registration event
     */
    @Transactional
    public void onUserRegistration(User user) {
        sendWelcomeNotification(user);

        // Send additional setup reminders for parents
        if (user.getRole() == Role.PARENT) {
            String setupMessage = "Complete your profile setup and add your first child to start managing family finances!";
            sendNotification(user.getId(), setupMessage);
        }
    }

    /**
     * Handle parent-child linking event
     */
    @Transactional
    public void onParentChildLink(User child, User parent) {
        // Notify child about successful linking
        sendParentLinkedNotification(child, parent);

        // Notify parent about new child
        String parentMessage = String.format("Successfully linked with %s! You can now manage their spending and send money.", child.getName());
        sendNotification(parent.getId(), parentMessage);
    }

    /**
     * Handle limit update event
     */
    @Transactional
    public void onLimitUpdate(User child, String limitType, double newLimit, User updatedBy) {
        sendLimitUpdateNotification(child, limitType, newLimit, updatedBy);
    }

    // ✅ PRIVATE HELPER METHODS

    /**
     * Create rich notification with all properties
     */
    private void createRichNotification(User user, String title, String message,
                                        NotificationType type, String actionUrl, NotificationPriority priority) {
        try {
            Notification notification = new Notification();
            notification.setUser(user);
            notification.setTitle(title);
            notification.setMessage(message);
            notification.setType(type);
            notification.setActionUrl(actionUrl);
            notification.setPriority(priority);
            notification.setIcon(getIconForType(type));
            notification.setColor(getColorForType(type));
            notification.setRead(false);
            notification.setCreatedAt(LocalDateTime.now());

            notificationRepository.save(notification);
        } catch (Exception e) {
            System.err.println("⚠️ Failed to create rich notification: " + e.getMessage());
            // Fallback: Create basic notification
            sendNotification(user.getId(), title + ": " + message);
        }
    }

    /**
     * Validate user exists
     */
    private void validateUser(Long userId) {
        if (!userRepository.existsById(userId)) {
            throw new IllegalArgumentException("User not found with ID: " + userId);
        }
    }

    /**
     * Get icon for notification type
     */
    private String getIconForType(NotificationType type) {
        try {
            return type.getIcon();
        } catch (Exception e) {
            return switch (type) {
                case CHILD_SPEND -> "💰";
                case MONEY_REQUEST -> "💸";
                case MONEY_RECEIVED -> "💵";
                case BALANCE_LOW -> "⚠️";
                case WELCOME -> "🎉";
                case PARENT_LINKED -> "🔗";
                case APPROVAL_APPROVED -> "✅";
                case APPROVAL_REJECTED -> "❌";
                default -> "🔔";
            };
        }
    }

    /**
     * Get color for notification type
     */
    private String getColorForType(NotificationType type) {
        try {
            return type.getColor();
        } catch (Exception e) {
            return switch (type) {
                case CHILD_SPEND -> "#ff6b6b";
                case MONEY_REQUEST -> "#4ecdc4";
                case MONEY_RECEIVED -> "#45b7d1";
                case BALANCE_LOW -> "#ff9f43";
                case WELCOME -> "#6c5ce7";
                case PARENT_LINKED -> "#00b894";
                case APPROVAL_APPROVED -> "#00b894";
                case APPROVAL_REJECTED -> "#e17055";
                default -> "#6c757d";
            };
        }
    }

    // ✅ NOTIFICATION STATISTICS INNER CLASS
    public static class NotificationStats {
        private final long total;
        private final long unread;
        private final long highPriority;
        private final long recentWeek;

        public NotificationStats(long total, long unread, long highPriority, long recentWeek) {
            this.total = total;
            this.unread = unread;
            this.highPriority = highPriority;
            this.recentWeek = recentWeek;
        }

        // Getters
        public long getTotal() { return total; }
        public long getUnread() { return unread; }
        public long getHighPriority() { return highPriority; }
        public long getRecentWeek() { return recentWeek; }
    }
}
