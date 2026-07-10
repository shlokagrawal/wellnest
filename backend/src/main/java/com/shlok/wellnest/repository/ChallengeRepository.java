package com.shlok.wellnest.repository;

import com.shlok.wellnest.model.Challenge;
import com.shlok.wellnest.model.ChallengeStatus;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;

public interface ChallengeRepository extends JpaRepository<Challenge, Long> {
    List<Challenge> findByEmployer_IdAndStatus(Long employerId, ChallengeStatus status);
}
