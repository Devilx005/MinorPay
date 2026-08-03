// src/main/java/com/wallet/gpayminor/model/NotificationPriority.java
package com.wallet.gpayminor.model;

public enum NotificationPriority {
    HIGH("High", "#dc3545", 3),      // Red - Urgent spending alerts
    MEDIUM("Medium", "#ffc107", 2),  // Yellow - Regular notifications
    LOW("Low", "#6c757d", 1);        // Gray - Info notifications

    private final String displayName;
    private final String color;
    private final int sortOrder;

    NotificationPriority(String displayName, String color, int sortOrder) {
        this.displayName = displayName;
        this.color = color;
        this.sortOrder = sortOrder;
    }

    public String getDisplayName() {
        return displayName;
    }

    public String getColor() {
        return color;
    }

    public int getSortOrder() {
        return sortOrder;
    }
}
