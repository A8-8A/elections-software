package com.elections.promoter.admin;

import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;

import java.util.Optional;

public interface AdminRepository extends JpaRepository<Admin, Long> {

    @Query("select a from Admin a where lower(a.email) = lower(:email)")
    Optional<Admin> findByEmailIgnoreCase(String email);
}
