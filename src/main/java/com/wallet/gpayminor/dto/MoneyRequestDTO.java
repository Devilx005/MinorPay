package com.wallet.gpayminor.dto;

public class MoneyRequestDTO {
    private Long id;
    private Long childId;
    private Long parentId;
    private Double amount;

    // Constructors
    public MoneyRequestDTO() {
    }

    public MoneyRequestDTO(Long childId, Long parentId, Double amount) {
        this.childId = childId;
        this.parentId = parentId;
        this.amount = amount;
    }

    // Getters and Setters
    public Long getChildId() {
        return childId;
    }

    public void setChildId(Long childId) {
        this.childId = childId;
    }

    public Long getParentId() {
        return parentId;
    }

    public void setParentId(Long parentId) {
        this.parentId = parentId;
    }

    public Double getAmount() {
        return amount;
    }

    public void setAmount(Double amount) {
        this.amount = amount;
    }
}
