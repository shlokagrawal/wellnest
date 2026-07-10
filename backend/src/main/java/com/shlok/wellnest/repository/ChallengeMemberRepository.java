package com.shlok.wellnest.repository;

import com.shlok.wellnest.model.ChallengeMember;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;

public interface ChallengeMemberRepository extends JpaRepository<ChallengeMember, Long> {
    List<ChallengeMember> findByUser_Id(Long userId);
    boolean existsByChallenge_IdAndUser_Id(Long challengeId, Long userId);
}
