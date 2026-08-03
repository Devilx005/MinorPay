package com.wallet.gpayminor.repository;

import com.wallet.gpayminor.model.LinkRequest;
import com.wallet.gpayminor.model.User;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;

public interface LinkRequestRepository extends JpaRepository<LinkRequest, Long> {
    List<LinkRequest> findByParent(User parent);
    List<LinkRequest> findByChild(User child);
}
