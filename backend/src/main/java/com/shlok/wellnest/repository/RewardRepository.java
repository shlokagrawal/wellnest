package com.shlok.wellnest.repository;

import com.shlok.wellnest.model.Reward;
import com.shlok.wellnest.model.RewardStatus;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;

public interface RewardRepository extends JpaRepository<Reward, Long> {
    List<Reward> findByEmployer_IdAndStatus(Long employerId, RewardStatus status);
}
