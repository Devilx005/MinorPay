package com.wallet.gpayminor.controller;

import com.wallet.gpayminor.model.Notification;
import com.wallet.gpayminor.model.User;
import com.wallet.gpayminor.service.NotificationService;
import com.wallet.gpayminor.service.UserService;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.Authentication;
import org.springframework.web.bind.annotation.*;

import java.util.List;
import java.util.Optional;

@RestController
@RequestMapping("/api/notifications")
public class NotificationController {

    @Autowired
    private NotificationService notificationService;

    @Autowired
    private UserService userService;

    // ✅ FIXED: Proper Optional<User> handling
    @GetMapping("/child")
    public ResponseEntity<List<Notification>> getChildNotifications(Authentication authentication) {
        try {
            String username = authentication.getName();
            System.out.println("🔍 Getting notifications for username: " + username);

            Optional<User> userOpt = userService.findByUsername(username);

            if (userOpt.isEmpty()) {
                System.out.println("❌ User not found: " + username);
                return ResponseEntity.notFound().build();
            }

            // ✅ FIXED: Extract User from Optional
            User user = userOpt.get();
            System.out.println("✅ User found: " + user.getName() + " (ID: " + user.getId() + ")");

            List<Notification> notifications = notificationService.getAllNotifications(user.getId());
            System.out.println("📱 Found " + notifications.size() + " notifications");

            return ResponseEntity.ok(notifications);

        } catch (Exception e) {
            System.err.println("❌ Error getting child notifications: " + e.getMessage());
            e.printStackTrace();
            return ResponseEntity.status(HttpStatus.INTERNAL_SERVER_ERROR).build();
        }
    }

    // Send notification manually (for testing/admin use)
    @PostMapping("/send")
    public ResponseEntity<String> sendNotification(
            @RequestParam Long userId,
            @RequestParam String message) {
        try {
            notificationService.sendNotification(userId, message);
            return ResponseEntity.ok("Notification sent successfully to user ID: " + userId);
        } catch (Exception e) {
            return ResponseEntity.status(HttpStatus.INTERNAL_SERVER_ERROR)
                    .body("Failed to send notification: " + e.getMessage());
        }
    }

    // ✅ Mark all notifications as read
    @PostMapping("/mark-all-read/{userId}")
    public ResponseEntity<String> markAllAsRead(@PathVariable Long userId) {
        try {
            notificationService.markAllAsRead(userId);
            return ResponseEntity.ok("All notifications marked as read for user ID: " + userId);
        } catch (Exception e) {
            return ResponseEntity.status(HttpStatus.INTERNAL_SERVER_ERROR)
                    .body("Failed to mark notifications as read: " + e.getMessage());
        }
    }

    // ✅ Mark a single notification as read
    @PostMapping("/mark-read/{notificationId}")
    public ResponseEntity<String> markAsRead(@PathVariable Long notificationId) {
        try {
            notificationService.markAsRead(notificationId);
            return ResponseEntity.ok("Notification marked as read: " + notificationId);
        } catch (Exception e) {
            return ResponseEntity.status(HttpStatus.INTERNAL_SERVER_ERROR)
                    .body("Failed to mark notification as read: " + e.getMessage());
        }
    }

    // Fetch all notifications (read + unread) for a user
    @GetMapping("/{userId}")
    public ResponseEntity<List<Notification>> getAllNotifications(@PathVariable Long userId) {
        try {
            List<Notification> notifications = notificationService.getAllNotifications(userId);
            return ResponseEntity.ok(notifications);
        } catch (Exception e) {
            return ResponseEntity.status(HttpStatus.INTERNAL_SERVER_ERROR).build();
        }
    }

    // Fetch only unread notifications for a user
    @GetMapping("/{userId}/unread")
    public ResponseEntity<List<Notification>> getUnreadNotifications(@PathVariable Long userId) {
        try {
            List<Notification> notifications = notificationService.getUnreadNotifications(userId);
            return ResponseEntity.ok(notifications);
        } catch (Exception e) {
            return ResponseEntity.status(HttpStatus.INTERNAL_SERVER_ERROR).build();
        }
    }
}
