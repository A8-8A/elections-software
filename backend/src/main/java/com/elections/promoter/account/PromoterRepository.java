package com.elections.promoter.account;

import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;

import java.util.List;
import java.util.Optional;

public interface PromoterRepository extends JpaRepository<Promoter, Long> {

    @Query("select p from Promoter p join fetch p.account where p.id = :id")
    Optional<Promoter> findWithAccount(Long id);

    @Query("select p from Promoter p join fetch p.account join fetch p.reviewedBy order by p.account.createdAt desc")
    List<Promoter> findAllWithAccount();

    boolean existsByPhoneNormalized(String phoneNormalized);
}
