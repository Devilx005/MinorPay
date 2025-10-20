package com.wallet.gpayminor.repository;

import com.wallet.gpayminor.model.ChildWallet;
import org.springframework.data.jpa.repository.JpaRepository;

public interface ChildWalletRepository extends JpaRepository<ChildWallet, Long> {
}