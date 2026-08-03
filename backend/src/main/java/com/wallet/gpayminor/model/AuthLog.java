package com.wallet.gpayminor.model;

import jakarta.persistence.*;
import java.time.LocalDateTime;

@Entity
public class AuthLog {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    private String username;
    private String action; // e.g., LOGIN, LOGOUT, REFRESH_TOKEN
    private String ipAddress;

    private LocalDateTime timestamp;

    public AuthLog() {}

    public AuthLog(String username, String action, String ipAddress) {
        this.username = username;
        this.action = action;
        this.ipAddress = ipAddress;
        this.timestamp = LocalDateTime.now();
    }

    // Getters and setters...
}
