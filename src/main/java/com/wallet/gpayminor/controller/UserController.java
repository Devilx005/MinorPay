package com.wallet.gpayminor.controller;

import com.wallet.gpayminor.dto.ProfileDto;
import com.wallet.gpayminor.dto.RegisterRequest;
import com.wallet.gpayminor.model.Role;
import com.wallet.gpayminor.model.User;
import com.wallet.gpayminor.repository.UserRepository;
import jakarta.validation.Valid;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.Authentication;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.web.bind.annotation.*;

import java.math.BigDecimal;

@RestController
@RequestMapping("/api/user")
public class UserController {

    @Autowired
    private UserRepository userRepository;

    @Autowired
    private PasswordEncoder passwordEncoder;

    // ✅ Create user - COMPLETELY FIXED
    @PostMapping("/create")
    public ResponseEntity<?> createUser(@RequestBody @Valid RegisterRequest request) {
        if (userRepository.findByUsername(request.getUsername()).isPresent()) {
            return ResponseEntity.badRequest().body("Username already exists");
        }

        User user = new User();
        user.setUsername(request.getUsername());
        user.setName(request.getName());
        user.setEmail(request.getEmail());
        user.setPassword(passwordEncoder.encode(request.getPassword()));
        user.setRole(Role.valueOf(request.getRole()));

        // ✅ SIMPLIFIED FIX: Since RegisterRequest.balance is Double, just convert it
        if (request.getBalance() != null) {
            user.setBalance(BigDecimal.valueOf(request.getBalance()));
        } else {
            user.setBalance(BigDecimal.ZERO);
        }

        return ResponseEntity.ok(userRepository.save(user));
    }

    // ✅ Fetch by ID (optional utility)
    @GetMapping("/{id}")
    public ResponseEntity<User> getUser(@PathVariable Long id) {
        return userRepository.findById(id)
                .map(ResponseEntity::ok)
                .orElse(ResponseEntity.notFound().build());
    }

    // ✅ Get profile of currently logged-in user
    @GetMapping("/profile")
    @PreAuthorize("hasAnyRole('PARENT', 'CHILD')")
    public ResponseEntity<?> getProfile(Authentication authentication) {
        String username = authentication.getName();
        User user = userRepository.findByUsername(username)
                .orElseThrow(() -> new RuntimeException("User not found"));

        ProfileDto dto = new ProfileDto(
                user.getName(),
                user.getUsername(),
                user.getEmail(),
                user.getRole(),
                user.getBalance()
        );

        return ResponseEntity.ok(dto);
    }

    // ✅ Add money to user balance (for testing/admin)
    @PostMapping("/{id}/add-balance")
    @PreAuthorize("hasRole('ADMIN')")
    public ResponseEntity<?> addBalance(@PathVariable Long id, @RequestParam String amount) {
        User user = userRepository.findById(id)
                .orElseThrow(() -> new RuntimeException("User not found"));

        try {
            BigDecimal amountToAdd = new BigDecimal(amount);
            BigDecimal newBalance = user.getBalance().add(amountToAdd);
            user.setBalance(newBalance);

            User savedUser = userRepository.save(user);
            return ResponseEntity.ok("Balance updated. New balance: ₹" + savedUser.getBalance());
        } catch (NumberFormatException e) {
            return ResponseEntity.badRequest().body("Invalid amount format");
        }
    }

    // ✅ Set user balance directly (for testing/admin)
    @PutMapping("/{id}/set-balance")
    @PreAuthorize("hasRole('ADMIN')")
    public ResponseEntity<?> setBalance(@PathVariable Long id, @RequestParam String balance) {
        User user = userRepository.findById(id)
                .orElseThrow(() -> new RuntimeException("User not found"));

        try {
            BigDecimal newBalance = new BigDecimal(balance);
            user.setBalance(newBalance);

            User savedUser = userRepository.save(user);
            return ResponseEntity.ok("Balance set to: ₹" + savedUser.getBalance());
        } catch (NumberFormatException e) {
            return ResponseEntity.badRequest().body("Invalid balance format");
        }
    }
}
