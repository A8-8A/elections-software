package com.elections.promoter.voter;

import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;

import java.util.List;

public interface VoterRepository extends JpaRepository<Voter, Long> {

    @Query("select v from Voter v join fetch v.promoter p join fetch p.account order by v.createdAt asc, v.id asc")
    List<Voter> findAllWithPromoterOrdered();

    List<Voter> findTop20ByPromoterIdOrderByCreatedAtDesc(Long promoterId);

    long countByPromoterId(Long promoterId);

    boolean existsByPhoneNormalized(String phoneNormalized);
}
