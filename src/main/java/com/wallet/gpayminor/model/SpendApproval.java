package com.wallet.gpayminor.model;

import jakarta.persistence.*;
import java.time.LocalDateTime;

@Entity
public class SpendApproval {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    private double amount;

    private String description;

    private boolean approved = false;

    private LocalDateTime createdAt; // when request was created

    private LocalDateTime approvalDate; // ✅ when request was approved

    @ManyToOne
    @JoinColumn(name = "parent_id")
    private User parent;

    @ManyToOne
    @JoinColumn(name = "child_id")
    private User child;

    // Constructors
    public SpendApproval() {}

    public SpendApproval(User parent, User child, double amount) {
        this.parent = parent;
        this.child = child;
        this.amount = amount;
        this.createdAt = LocalDateTime.now();
    }

    // Getters & Setters
    public Long getId() { return id; }
    public void setId(Long id) { this.id = id; }

    public double getAmount() { return amount; }
    public void setAmount(double amount) { this.amount = amount; }

    public String getDescription() { return description; }
    public void setDescription(String description) { this.description = description; }

    public boolean isApproved() { return approved; }
    public void setApproved(boolean approved) { this.approved = approved; }

    public LocalDateTime getCreatedAt() { return createdAt; }
    public void setCreatedAt(LocalDateTime createdAt) { this.createdAt = createdAt; }

    public LocalDateTime getApprovalDate() { return approvalDate; }
    public void setApprovalDate(LocalDateTime approvalDate) { this.approvalDate = approvalDate; }

    public User getParent() { return parent; }
    public void setParent(User parent) { this.parent = parent; }

    public User getChild() { return child; }
    public void setChild(User child) { this.child = child; }
}
