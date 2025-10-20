package com.wallet.gpayminor.repository;

import com.wallet.gpayminor.model.SpendApproval;
import com.wallet.gpayminor.model.User;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;

import java.util.List;

@Repository
public interface SpendApprovalRepository extends JpaRepository<SpendApproval, Long> {

    List<SpendApproval> findByParent(User parent);



    List<SpendApproval> findByChild(User child);
}
