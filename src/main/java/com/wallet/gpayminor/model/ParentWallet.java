package com.wallet.gpayminor.model;

import jakarta.persistence.*;

@Entity
public class ParentWallet {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    private double balance;

    @OneToOne
    private User user;

    // Getters and Setters
    public Long getId() { return id; }

    public double getBalance() { return balance; }
    public void setBalance(double balance) { this.balance = balance; }

    public User getUser() { return user; }
    public void setUser(User user) { this.user = user; }
}