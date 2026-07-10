package com.shlok.wellnest.repository;

import com.shlok.wellnest.model.Redemption;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;
import java.util.Optional;

public interface RedemptionRepository extends JpaRepository<Redemption, Long> {
    Optional<Redemption> findByIdempotencyKey(String idempotencyKey);
    List<Redemption> findByUser_Id(Long userId);
}
