package com.wallet.gpayminor.dto;

import com.wallet.gpayminor.model.User;

public class UserResponse {
    private Long id;
    private String username;
    private String name;
    private String role;

    public UserResponse(User user) {
        this.id = user.getId();
        this.username = user.getUsername();
        this.name = user.getName();
        this.role = user.getRole().name();
    }

    // Getters
    public Long getId() { return id; }
    public String getUsername() { return username; }
    public String getName() { return name; }
    public String getRole() { return role; }
}
