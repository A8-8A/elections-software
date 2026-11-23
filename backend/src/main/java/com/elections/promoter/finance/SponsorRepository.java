package com.elections.promoter.finance;

import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;

import java.util.List;
import java.util.Optional;

public interface SponsorRepository extends JpaRepository<Sponsor, Long> {

    List<Sponsor> findAllByOrderByLastNameAscFirstNameAsc();

    Optional<Sponsor> findByPhoneNormalized(String phoneNormalized);

    @Query("select s from Sponsor s where lower(s.email) = lower(:email)")
    Optional<Sponsor> findByEmailIgnoreCase(String email);
}
