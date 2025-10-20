// src/main/java/com/wallet/gpayminor/model/NotificationType.java
package com.wallet.gpayminor.model;

public enum NotificationType {
    CHILD_SPEND("💰", "Child Spending", "#ff6b6b"),
    MONEY_REQUEST("💸", "Money Request", "#ffc107"),
    APPROVAL_APPROVED("✅", "Request Approved", "#28a745"),
    APPROVAL_REJECTED("❌", "Request Rejected", "#dc3545"),
    BALANCE_LOW("⚠️", "Low Balance", "#fd7e14"),
    PARENT_LINKED("🔗", "Parent Linked", "#6f42c1"),
    MONEY_RECEIVED("💵", "Money Received", "#20c997"),
    WELCOME("🎉", "Welcome", "#17a2b8"),
    SYSTEM("🔔", "System Alert", "#6c757d");

    private final String icon;
    private final String displayName;
    private final String color;

    NotificationType(String icon, String displayName, String color) {
        this.icon = icon;
        this.displayName = displayName;
        this.color = color;
    }

    public String getIcon() {
        return icon;
    }

    public String getDisplayName() {
        return displayName;
    }

    public String getColor() {
        return color;
    }
}
