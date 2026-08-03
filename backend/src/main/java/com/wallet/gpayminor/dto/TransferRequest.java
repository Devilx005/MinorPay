package com.wallet.gpayminor.dto;

import jakarta.validation.constraints.*;
import lombok.Data;
import lombok.NoArgsConstructor;
import lombok.AllArgsConstructor;

import java.math.BigDecimal;

/**
 * Enhanced TransferRequest for parent-to-child transfers with comprehensive validation
 */
@Data
@NoArgsConstructor
@AllArgsConstructor
public class TransferRequest {

    @NotBlank(message = "Child username is required")
    @Size(min = 3, max = 50, message = "Username must be between 3 and 50 characters")
    @Pattern(regexp = "^[a-zA-Z0-9_]+$", message = "Username can only contain letters, numbers, and underscores")
    private String childUsername;

    @NotNull(message = "Transfer amount is required")
    @DecimalMin(value = "0.01", message = "Transfer amount must be at least ₹0.01")
    @DecimalMax(value = "50000.00", message = "Transfer amount cannot exceed ₹50,000")
    @Digits(integer = 8, fraction = 2, message = "Amount must have at most 8 digits and 2 decimal places")
    private BigDecimal amount;

    @Size(max = 255, message = "Description cannot exceed 255 characters")
    private String description;

    // Business logic methods
    public boolean requiresDescription() {
        return amount != null && amount.compareTo(new BigDecimal("500")) > 0;
    }

    public boolean isLargeTransfer() {
        return amount != null && amount.compareTo(new BigDecimal("10000")) > 0;
    }

    public String getFormattedAmount() {
        return amount != null ? "₹" + amount.toString() : "₹0.00";
    }
}
