package com.elections.promoter.auth;

import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;

import java.util.Optional;

public interface VerificationTokenRepository extends JpaRepository<VerificationToken, Long> {

    Optional<VerificationToken> findByTokenHash(String tokenHash);

    @Modifying
    @Query("delete from VerificationToken t where t.user.id = :userId")
    void deleteAllForUser(Long userId);
}
