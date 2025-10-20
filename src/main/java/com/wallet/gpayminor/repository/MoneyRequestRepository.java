package com.wallet.gpayminor.repository;

import com.wallet.gpayminor.model.MoneyRequest;
import com.wallet.gpayminor.model.RequestStatus;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;

import java.util.List;
@Repository
public interface MoneyRequestRepository extends JpaRepository<MoneyRequest, Long> {

    List<MoneyRequest> findByParentId(Long parentId);
    List<MoneyRequest> findByChildId(Long childId);

    List<MoneyRequest> findByParentIdAndStatus(Long parentId, RequestStatus status);
    List<MoneyRequest> findByChildIdAndStatus(Long childId, RequestStatus status);
}
