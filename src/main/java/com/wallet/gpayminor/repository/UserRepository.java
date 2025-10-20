package com.wallet.gpayminor.repository;

import com.wallet.gpayminor.model.User;
import org.springframework.data.jpa.repository.JpaRepository;
import com.wallet.gpayminor.model.Role;

import java.util.List;
import java.util.Optional;

public interface UserRepository extends JpaRepository<User, Long> {
    List<User> findByRole(Role role);
    List<User> findByParent(User parent);
    Optional<User> findByEmail(String email);



    // ✅ Add this:
    Optional<User> findByUsername(String username);


}
