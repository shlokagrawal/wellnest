package com.shlok.wellnest.repository;

import com.shlok.wellnest.model.Employer;
import org.springframework.data.jpa.repository.JpaRepository;

public interface EmployerRepository extends JpaRepository<Employer, Long> {
}
