package com.shlok.wellnest.repository;

import com.shlok.wellnest.model.PointsWallet;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.Optional;

public interface PointsWalletRepository extends JpaRepository<PointsWallet, Long> {
    Optional<PointsWallet> findByUser_Id(Long userId);
}
