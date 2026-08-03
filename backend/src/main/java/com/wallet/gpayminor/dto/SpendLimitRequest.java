package com.wallet.gpayminor.dto;

public class SpendLimitRequest {

    private String childUsername;
    private Double limitAmount;     // ✅ Double wrapper - can be null
    private Double dailyLimit;      // ✅ Double wrapper - can be null
    private Double weeklyLimit;     // ✅ Double wrapper - can be null

    // Default constructor
    public SpendLimitRequest() {
    }

    // Constructor with all fields
    public SpendLimitRequest(String childUsername, Double limitAmount, Double dailyLimit, Double weeklyLimit) {
        this.childUsername = childUsername;
        this.limitAmount = limitAmount;
        this.dailyLimit = dailyLimit;
        this.weeklyLimit = weeklyLimit;
    }

    // ✅ Constructor for single limit (backward compatibility)
    public SpendLimitRequest(String childUsername, Double limitAmount) {
        this.childUsername = childUsername;
        this.limitAmount = limitAmount;
    }

    // Getters and Setters
    public String getChildUsername() {
        return childUsername;
    }

    public void setChildUsername(String childUsername) {
        this.childUsername = childUsername;
    }

    public Double getLimitAmount() {
        return limitAmount;
    }

    public void setLimitAmount(Double limitAmount) {
        this.limitAmount = limitAmount;
    }

    public Double getDailyLimit() {
        return dailyLimit;
    }

    public void setDailyLimit(Double dailyLimit) {
        this.dailyLimit = dailyLimit;
    }

    public Double getWeeklyLimit() {
        return weeklyLimit;
    }

    public void setWeeklyLimit(Double weeklyLimit) {
        this.weeklyLimit = weeklyLimit;
    }

    // ✅ Utility methods for safe checking
    public boolean hasLimitAmount() {
        return limitAmount != null && limitAmount > 0;
    }

    public boolean hasDailyLimit() {
        return dailyLimit != null && dailyLimit > 0;
    }

    public boolean hasWeeklyLimit() {
        return weeklyLimit != null && weeklyLimit > 0;
    }

    @Override
    public String toString() {
        return "SpendLimitRequest{" +
                "childUsername='" + childUsername + '\'' +
                ", limitAmount=" + limitAmount +
                ", dailyLimit=" + dailyLimit +
                ", weeklyLimit=" + weeklyLimit +
                '}';
    }
}
