package com.shlok.wellnest.repository;

import com.shlok.wellnest.model.Activity;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;

public interface ActivityRepository extends JpaRepository<Activity, Long> {
    List<Activity> findByUser_Id(Long userId);
}
