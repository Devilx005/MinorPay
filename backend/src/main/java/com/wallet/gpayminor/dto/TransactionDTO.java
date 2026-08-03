package com.wallet.gpayminor.dto;

import java.time.LocalDateTime;

public class TransactionDTO {
    private Long id;
    private String senderUsername;
    private String receiverUsername;
    private double amount;
    private LocalDateTime timestamp;
    private String description;
    private String type;      // original CREDIT/DEBIT enum from entity
    private String direction; // CREDIT or DEBIT relative to the requesting user
    private String formattedDescription; // ✅ human-friendly professional string

    public TransactionDTO(Long id,
                          String senderUsername,
                          String receiverUsername,
                          double amount,
                          LocalDateTime timestamp,
                          String description,
                          String type,
                          String direction,
                          String formattedDescription) {
        this.id = id;
        this.senderUsername = senderUsername;
        this.receiverUsername = receiverUsername;
        this.amount = amount;
        this.timestamp = timestamp;
        this.description = description;
        this.type = type;
        this.direction = direction;
        this.formattedDescription = formattedDescription;
    }

    // Getters
    public Long getId() { return id; }
    public String getSenderUsername() { return senderUsername; }
    public String getReceiverUsername() { return receiverUsername; }
    public double getAmount() { return amount; }
    public LocalDateTime getTimestamp() { return timestamp; }
    public String getDescription() { return description; }
    public String getType() { return type; }
    public String getDirection() { return direction; }
    public String getFormattedDescription() { return formattedDescription; }
}
