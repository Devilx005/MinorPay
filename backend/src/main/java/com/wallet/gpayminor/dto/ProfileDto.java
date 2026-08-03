package com.wallet.gpayminor.dto;

import com.wallet.gpayminor.model.Role;

import java.math.BigDecimal;

/**
 * ProfileDto for user profile information
 * Compatible with BigDecimal balance
 */
public class ProfileDto {

    private String name;
    private String username;
    private String email;
    private Role role;
    private BigDecimal balance;

    // ✅ Constructor matching your UserController usage
    public ProfileDto(String name, String username, String email, Role role, BigDecimal balance) {
        this.name = name;
        this.username = username;
        this.email = email;
        this.role = role;
        this.balance = balance;
    }

    // ✅ Default constructor
    public ProfileDto() {
    }

    // ✅ Getters and Setters
    public String getName() {
        return name;
    }

    public void setName(String name) {
        this.name = name;
    }

    public String getUsername() {
        return username;
    }

    public void setUsername(String username) {
        this.username = username;
    }

    public String getEmail() {
        return email;
    }

    public void setEmail(String email) {
        this.email = email;
    }

    public Role getRole() {
        return role;
    }

    public void setRole(Role role) {
        this.role = role;
    }

    public BigDecimal getBalance() {
        return balance;
    }

    public void setBalance(BigDecimal balance) {
        this.balance = balance;
    }

    // ✅ Helper method for formatted balance
    public String getFormattedBalance() {
        return balance != null ? "₹" + balance.toString() : "₹0.00";
    }

    // ✅ toString method for debugging
    @Override
    public String toString() {
        return "ProfileDto{" +
                "name='" + name + '\'' +
                ", username='" + username + '\'' +
                ", email='" + email + '\'' +
                ", role=" + role +
                ", balance=" + balance +
                '}';
    }
}
