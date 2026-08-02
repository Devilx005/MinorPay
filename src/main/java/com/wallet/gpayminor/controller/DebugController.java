package com.wallet.gpayminor.controller;

import com.wallet.gpayminor.model.User;
import com.wallet.gpayminor.model.Role;
import com.wallet.gpayminor.repository.UserRepository;
import org.springframework.context.annotation.Profile;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.web.bind.annotation.*;

import java.util.List;

@RestController
@RequestMapping("/api/debug")
// ✅ FIXED: this entire controller previously had NO auth checks, meaning
// anyone (including unauthenticated requests) could list all users or
// create a test account. Restricting the controller to dev/test profiles
// AND requiring ADMIN auth on the sensitive endpoints closes both holes.
@Profile({"dev", "test"})
public class DebugController {

    private final UserRepository userRepository;
    private final PasswordEncoder passwordEncoder;

    public DebugController(UserRepository userRepository, PasswordEncoder passwordEncoder) {
        this.userRepository = userRepository;
        this.passwordEncoder = passwordEncoder;
    }

    // 🧪 View all users — ADMIN only now (was previously wide open)
    @PreAuthorize("hasRole('ADMIN')")
    @GetMapping("/users")
    public List<User> getAllUsers() {
        return userRepository.findAll();
    }

    // ➕ Create a test user — ADMIN only now (was previously wide open)
    @PreAuthorize("hasRole('ADMIN')")
    @PostMapping("/create-test-user")
    public String createTestUser() {
        if (userRepository.findByUsername("testuser").isPresent()) {
            return "User 'testuser' already exists.";
        }

        User user = new User();
        user.setName("Test User");
        user.setUsername("testuser");
        user.setPassword(passwordEncoder.encode("testpass"));
        user.setRole(Role.PARENT);
        user.setEmail("testuser@example.com");

        userRepository.save(user);
        return "✅ User 'testuser' created with password 'testpass'";
    }

    // ✅ Open access endpoint - harmless, just a liveness check, left public
    @GetMapping("/open")
    public ResponseEntity<String> openAccess() {
        return ResponseEntity.ok("✅ Open endpoint: No auth required.");
    }

    // ✅ Requires authentication
    @GetMapping("/auth")
    public ResponseEntity<String> authenticatedAccess() {
        return ResponseEntity.ok("✅ You are authenticated.");
    }

    // ✅ Requires role: PARENT
    @PreAuthorize("hasRole('PARENT')")
    @GetMapping("/parent")
    public ResponseEntity<String> parentOnlyAccess() {
        return ResponseEntity.ok("✅ You are a PARENT.");
    }

    // ✅ Requires role: ADMIN
    @PreAuthorize("hasRole('ADMIN')")
    @GetMapping("/admin")
    public ResponseEntity<String> adminOnlyAccess() {
        return ResponseEntity.ok("✅ You are an ADMIN.");
    }

    // ✅ Requires role: CHILD
    @PreAuthorize("hasRole('CHILD')")
    @GetMapping("/child")
    public ResponseEntity<String> childOnlyAccess() {
        return ResponseEntity.ok("✅ You are a CHILD.");
    }
}