package com.wallet.gpayminor.model;

import com.fasterxml.jackson.annotation.JsonIgnoreProperties;
import jakarta.persistence.*;
import java.time.LocalDateTime;

@Entity
@Table(name = "notifications")
@JsonIgnoreProperties({"hibernateLazyInitializer", "handler"}) // ✅ ADDED: Prevents Hibernate proxy issues
public class Notification {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    // ✅ CHANGED: FetchType.LAZY → FetchType.EAGER (permanent fix for open-in-view=false)
    @ManyToOne(fetch = FetchType.EAGER)
    @JoinColumn(name = "user_id")
    @JsonIgnoreProperties({"notifications", "parent", "children", "password", "refreshToken", "hibernateLazyInitializer", "handler"}) // ✅ ADDED: Prevents circular references
    private User user; // Who receives the notification

    @Column(nullable = false)
    private String title; // ✅ Like "Child Spending Alert"

    @Column(length = 500)
    private String message; // ✅ Full message content

    @Enumerated(EnumType.STRING)
    @Column(nullable = false)
    private NotificationType type; // ✅ Type with icon and color

    @Column(nullable = false)
    private boolean isRead = false; // ✅ Read status

    @Column(nullable = false)
    private LocalDateTime createdAt = LocalDateTime.now(); // ✅ When created

    private String actionUrl; // ✅ Link to relevant page ("/parent/transactions")
    private String actionData; // ✅ JSON data for buttons/actions
    private String icon; // ✅ Emoji icon (💰, 🔔, ✅)
    private String color; // ✅ Notification color (#ff6b6b, #28a745)

    // ✅ Priority for sorting (HIGH, MEDIUM, LOW)
    @Enumerated(EnumType.STRING)
    private NotificationPriority priority = NotificationPriority.MEDIUM;

    // Constructors
    public Notification() {}

    public Notification(User user, String title, String message, NotificationType type) {
        this.user = user;
        this.title = title;
        this.message = message;
        this.type = type;
        this.icon = type.getIcon();
        this.color = type.getColor();
    }

    // ✅ Convenience constructor with all details
    public Notification(User user, String title, String message, NotificationType type,
                        String actionUrl, NotificationPriority priority) {
        this(user, title, message, type);
        this.actionUrl = actionUrl;
        this.priority = priority;
    }

    // Getters and Setters
    public Long getId() {
        return id;
    }

    public void setId(Long id) {
        this.id = id;
    }

    public User getUser() {
        return user;
    }

    public void setUser(User user) {
        this.user = user;
    }

    public String getTitle() {
        return title;
    }

    public void setTitle(String title) {
        this.title = title;
    }

    public String getMessage() {
        return message;
    }

    public void setMessage(String message) {
        this.message = message;
    }

    public NotificationType getType() {
        return type;
    }

    public void setType(NotificationType type) {
        this.type = type;
        if (type != null) {
            this.icon = type.getIcon();
            this.color = type.getColor();
        }
    }

    public boolean isRead() {
        return isRead;
    }

    public void setRead(boolean read) {
        isRead = read;
    }

    public LocalDateTime getCreatedAt() {
        return createdAt;
    }

    public void setCreatedAt(LocalDateTime createdAt) {
        this.createdAt = createdAt;
    }

    public String getActionUrl() {
        return actionUrl;
    }

    public void setActionUrl(String actionUrl) {
        this.actionUrl = actionUrl;
    }

    public String getActionData() {
        return actionData;
    }

    public void setActionData(String actionData) {
        this.actionData = actionData;
    }

    public String getIcon() {
        return icon;
    }

    public void setIcon(String icon) {
        this.icon = icon;
    }

    public String getColor() {
        return color;
    }

    public void setColor(String color) {
        this.color = color;
    }

    public NotificationPriority getPriority() {
        return priority;
    }

    public void setPriority(NotificationPriority priority) {
        this.priority = priority;
    }

    // ✅ Keep old method for backward compatibility
    public LocalDateTime getTimestamp() {
        return createdAt;
    }

    public void setTimestamp(LocalDateTime timestamp) {
        this.createdAt = timestamp;
    }

    // ✅ Utility method for time ago (like "2 mins ago")
    public String getTimeAgo() {
        LocalDateTime now = LocalDateTime.now();
        long minutes = java.time.Duration.between(createdAt, now).toMinutes();

        if (minutes < 1) return "Just now";
        if (minutes < 60) return minutes + " mins ago";
        if (minutes < 1440) return (minutes / 60) + " hours ago";
        return (minutes / 1440) + " days ago";
    }
}
