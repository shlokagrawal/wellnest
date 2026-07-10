package com.shlok.wellnest.repository;

import com.shlok.wellnest.model.PointsLedger;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;

public interface PointsLedgerRepository extends JpaRepository<PointsLedger, Long> {
    List<PointsLedger> findByUser_IdOrderByCreatedAtDesc(Long userId);
}
