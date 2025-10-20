package com.wallet.gpayminor.service;

import com.wallet.gpayminor.model.Role;
import com.wallet.gpayminor.model.User;
import com.wallet.gpayminor.repository.UserRepository;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.stereotype.Service;

import java.util.List;
import java.util.Optional;

@Service
public class UserService {

    private final UserRepository userRepository;

    @Autowired
    public UserService(UserRepository userRepository) {
        this.userRepository = userRepository;
    }

    // Get all users
    public List<User> getAllUsers() {
        return userRepository.findAll();
    }

    // Get user by ID
    public Optional<User> getUserById(Long id) {
        return userRepository.findById(id);
    }

    // ✅ ADD THIS METHOD
    public Optional<User> findByUsername(String username) {
        return userRepository.findByUsername(username);
    }

    // Create a new user
    public User createUser(User user) {
        return userRepository.save(user);
    }

    // Delete user
    public void deleteUser(Long id) {
        userRepository.deleteById(id);
    }

    // Get users by role (accepts String input but converts to Enum safely)
    public List<User> getUsersByRole(String role) {
        try {
            Role enumRole = Role.valueOf(role.toUpperCase()); // case-insensitive support
            return userRepository.findByRole(enumRole);
        } catch (IllegalArgumentException e) {
            throw new RuntimeException("Invalid role: " + role);
        }
    }
}
