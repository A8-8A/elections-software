package com.elections.promoter.account;

import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;

import java.util.Optional;

public interface AdminRepository extends JpaRepository<Admin, Long> {

    @Query("select a from Admin a join fetch a.account where a.id = :id")
    Optional<Admin> findWithAccount(Long id);

    /** The admin recorded as reviewer of self sign-ups: the first admin created. */
    Optional<Admin> findFirstByOrderByIdAsc();
}
