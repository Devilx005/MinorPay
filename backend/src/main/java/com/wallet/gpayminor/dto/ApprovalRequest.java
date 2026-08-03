package com.wallet.gpayminor.dto;

public class ApprovalRequest {

    private String childUsername;
    private String purpose;
    private double amount;

    // Constructors
    public ApprovalRequest() {}

    public ApprovalRequest(String childUsername, String purpose, double amount) {
        this.childUsername = childUsername;
        this.purpose = purpose;
        this.amount = amount;
    }

    // Getters and Setters
    public String getChildUsername() {
        return childUsername;
    }

    public void setChildUsername(String childUsername) {
        this.childUsername = childUsername;
    }

    public String getPurpose() {
        return purpose;
    }

    public void setPurpose(String purpose) {
        this.purpose = purpose;
    }

    public double getAmount() {
        return amount;
    }

    public void setAmount(double amount) {
        this.amount = amount;
    }
}
