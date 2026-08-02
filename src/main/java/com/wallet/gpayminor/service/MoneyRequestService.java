package com.wallet.gpayminor.service;

import com.wallet.gpayminor.model.MoneyRequest;
import com.wallet.gpayminor.model.RequestStatus;
import com.wallet.gpayminor.model.Role;
import com.wallet.gpayminor.model.User;
import com.wallet.gpayminor.repository.MoneyRequestRepository;
import com.wallet.gpayminor.repository.UserRepository;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.stereotype.Service;

import java.math.BigDecimal;
import java.time.LocalDateTime;
import java.util.List;

@Service
public class MoneyRequestService {

    @Autowired
    private MoneyRequestRepository moneyRequestRepository;

    @Autowired
    private UserRepository userRepository;

    @Autowired
    private NotificationService notificationService;

    /**
     * ✅ Create a new money request (Child → Parent).
     */
    public MoneyRequest createRequest(Long childId, Long parentId, double amount) {
        User child = userRepository.findById(childId)
                .orElseThrow(() -> new IllegalArgumentException("Child not found"));
        User parent = userRepository.findById(parentId)
                .orElseThrow(() -> new IllegalArgumentException("Parent not found"));

        // ✅ FIXED: User.getRole() returns the Role enum, not a String.
        // The previous code compared it against Role.CHILD.name() (a String),
        // which meant .equals() was always false and every legitimate
        // request was rejected. Compare enum-to-enum instead.
        if (child.getRole() != Role.CHILD) {
            throw new IllegalArgumentException("Provided childId does not belong to a CHILD user.");
        }
        if (parent.getRole() != Role.PARENT) {
            throw new IllegalArgumentException("Provided parentId does not belong to a PARENT user.");
        }

        MoneyRequest request = new MoneyRequest();
        request.setChild(child);
        request.setParent(parent);
        request.setAmount(amount);  // ✅ KEEP AS DOUBLE - matches MoneyRequest entity
        request.setStatus(RequestStatus.PENDING);
        request.setCreatedAt(LocalDateTime.now());

        MoneyRequest savedRequest = moneyRequestRepository.save(request);

        // ✅ Notify parent about new request
        String message = "📩 New money request of ₹" + amount + " from " + child.getName();
        notificationService.sendNotification(parent.getId(), message);

        return savedRequest;
    }

    public List<MoneyRequest> getRequestsByParentId(Long parentId) {
        return moneyRequestRepository.findByParentId(parentId);
    }

    public List<MoneyRequest> getRequestsByChildId(Long childId) {
        return moneyRequestRepository.findByChildId(childId);
    }

    public List<MoneyRequest> getRequestsByParentAndStatus(Long parentId, RequestStatus status) {
        return moneyRequestRepository.findByParentIdAndStatus(parentId, status);
    }

    public List<MoneyRequest> getRequestsByChildAndStatus(Long childId, RequestStatus status) {
        return moneyRequestRepository.findByChildIdAndStatus(childId, status);
    }

    /**
     * ✅ Approve/Reject a request and update balances if approved.
     */
    public MoneyRequest updateStatus(Long requestId, RequestStatus newStatus) {
        MoneyRequest request = moneyRequestRepository.findById(requestId)
                .orElseThrow(() -> new IllegalArgumentException("Money request not found."));

        if (request.getStatus() != RequestStatus.PENDING) {
            throw new IllegalStateException("This request has already been processed.");
        }

        User parent = request.getParent();
        User child = request.getChild();
        double amount = request.getAmount();  // ✅ KEEP AS DOUBLE

        // If approved → transfer balance
        if (newStatus == RequestStatus.APPROVED) {
            // ✅ Convert to BigDecimal for User balance operations
            BigDecimal amountBD = BigDecimal.valueOf(amount);
            BigDecimal parentBalance = parent.getBalance();
            BigDecimal childBalance = child.getBalance();

            // Check parent balance using BigDecimal comparison
            if (parentBalance.compareTo(amountBD) < 0) {
                throw new IllegalArgumentException("Parent does not have enough balance.");
            }

            // Update balances using BigDecimal arithmetic
            parent.setBalance(parentBalance.subtract(amountBD));
            child.setBalance(childBalance.add(amountBD));

            userRepository.save(parent);
            userRepository.save(child);

            // ✅ Notifications
            notificationService.sendNotification(child.getId(),
                    "✅ Your request of ₹" + amount + " was approved!");
            notificationService.sendNotification(parent.getId(),
                    "💸 You approved ₹" + amount + " for " + child.getName());
        }

        // If rejected → only notifications
        else if (newStatus == RequestStatus.REJECTED) {
            notificationService.sendNotification(child.getId(),
                    "❌ Your request of ₹" + amount + " was rejected.");
            notificationService.sendNotification(parent.getId(),
                    "🚫 You rejected a request of ₹" + amount + " from " + child.getName());
        }

        // Save updated request
        request.setStatus(newStatus);
        return moneyRequestRepository.save(request);
    }
}