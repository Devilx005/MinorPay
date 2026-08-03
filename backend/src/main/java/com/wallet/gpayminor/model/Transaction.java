package com.wallet.gpayminor.model;

import jakarta.persistence.*;
import java.time.LocalDateTime;


@Entity
@Table(name = "transactions") // optional, to avoid SQL reserved word conflicts
public class Transaction {


    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @ManyToOne
    private User sender;

    @ManyToOne
    private User receiver;

    private double amount;

    private LocalDateTime timestamp;

    private String description;

    @Enumerated(EnumType.STRING)
    private TransactionType type; // ✅ CREDIT or DEBIT

    // Constructors
    public Transaction() {}

    public Transaction(User sender, User receiver, double amount, String description, TransactionType type) {
        this.sender = sender;
        this.receiver = receiver;
        this.amount = amount;
        this.timestamp = LocalDateTime.now();
        this.description = description;
        this.type = type;
    }

    // Getters and Setters
    public Long getId() { return id; }
    public User getSender() { return sender; }
    public User getReceiver() { return receiver; }
    public double getAmount() { return amount; }
    public LocalDateTime getTimestamp() { return timestamp; }
    public String getDescription() { return description; }
    public TransactionType getType() { return type; }

    public void setSender(User sender) { this.sender = sender; }
    public void setReceiver(User receiver) { this.receiver = receiver; }
    public void setAmount(double amount) { this.amount = amount; }
    public void setTimestamp(LocalDateTime timestamp) { this.timestamp = timestamp; }
    public void setDescription(String description) { this.description = description; }
    public void setType(TransactionType type) { this.type = type; }
}
