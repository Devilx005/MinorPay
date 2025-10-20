package com.wallet.gpayminor.dto;

import jakarta.validation.constraints.NotBlank;
import lombok.Data;

public class LinkChildRequest {

    @NotBlank
    private String childUsername;

    // Getters and setters
    public String getChildUsername() {
        return childUsername;
    }

    public void setChildUsername(String childUsername) {
        this.childUsername = childUsername;
    }
}
