package com.wallet.gpayminor.dto;

public class SpendRequest {
    private double amount;
    private String description; // e.g. "Bought ice cream"

    public double getAmount() {
        return amount;
    }

    public void setAmount(double amount) {
        this.amount = amount;
    }

    public String getDescription() {
        return description;
    }

    public void setDescription(String description) {
        this.description = description;
    }
}
