package com.wallet.gpayminor.dto;

public class UserRegisterDTO {
    private String name;
    private String username;
    private String password; // ✅ must be provided
    private String role;     // or use Enum if preferred

    // getters and setters
}
