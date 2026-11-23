package com.elections.promoter.finance;

import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;

import java.util.List;

public interface SponsorshipRepository extends JpaRepository<Sponsorship, Long> {

    @Query("select s from Sponsorship s join fetch s.sponsor join fetch s.recordedBy left join fetch s.equipment "
            + "order by s.receivedOn desc, s.id desc")
    List<Sponsorship> findAllDetailed();

    boolean existsBySponsorId(Long sponsorId);
}
