package com.wallet.gpayminor.controller;

import com.wallet.gpayminor.dto.MoneyRequestDTO;
import com.wallet.gpayminor.model.MoneyRequest;
import com.wallet.gpayminor.model.RequestStatus;
import com.wallet.gpayminor.service.MoneyRequestService;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

import java.util.List;

@RestController
@RequestMapping("/api/money-request")
public class MoneyRequestController {

    @Autowired
    private MoneyRequestService moneyRequestService;

    // ✅ Child creates request
    @PostMapping("/request")
    public ResponseEntity<MoneyRequest> createRequest(@RequestBody MoneyRequestDTO requestDTO) {
        MoneyRequest createdRequest = moneyRequestService.createRequest(
                requestDTO.getChildId(),
                requestDTO.getParentId(),
                requestDTO.getAmount()
        );
        return ResponseEntity.ok(createdRequest);
    }

    // ✅ Get requests by parent
    @GetMapping("/parent/{parentId}")
    public ResponseEntity<List<MoneyRequest>> getRequestsByParent(@PathVariable Long parentId) {
        return ResponseEntity.ok(moneyRequestService.getRequestsByParentId(parentId));
    }

    // ✅ Get requests by child
    @GetMapping("/child/{childId}")
    public ResponseEntity<List<MoneyRequest>> getRequestsByChild(@PathVariable Long childId) {
        return ResponseEntity.ok(moneyRequestService.getRequestsByChildId(childId));
    }

    // ✅ Filter by parent + status
    @GetMapping("/parent/{parentId}/filter")
    public ResponseEntity<List<MoneyRequest>> filterRequestsByParentAndStatus(
            @PathVariable Long parentId,
            @RequestParam RequestStatus status
    ) {
        return ResponseEntity.ok(moneyRequestService.getRequestsByParentAndStatus(parentId, status));
    }

    // ✅ Filter by child + status
    @GetMapping("/child/{childId}/filter")
    public ResponseEntity<List<MoneyRequest>> filterRequestsByChildAndStatus(
            @PathVariable Long childId,
            @RequestParam RequestStatus status
    ) {
        return ResponseEntity.ok(moneyRequestService.getRequestsByChildAndStatus(childId, status));
    }

    // ✅ Parent approves/rejects request
    @PatchMapping("/{id}/status")
    public ResponseEntity<MoneyRequest> updateStatus(
            @PathVariable Long id,
            @RequestParam RequestStatus status
    ) {
        MoneyRequest updatedRequest = moneyRequestService.updateStatus(id, status);
        return ResponseEntity.ok(updatedRequest);
    }
}
