package com.elections.promoter.voter;

import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;

import java.time.Instant;
import java.util.Collection;
import java.util.List;

public interface FollowUpRepository extends JpaRepository<FollowUp, Long> {

    /** A voter's timeline, oldest first, with the author's account (for the name shown next to each entry). */
    @Query("select f from FollowUp f join fetch f.madeBy where f.voter.id = :voterId order by f.followUpDate asc, f.id asc")
    List<FollowUp> findTimeline(Long voterId);

    /** Lightweight rows for summarizing many voters at once. */
    record Row(Long voterId, Instant date, Long id, Outcome outcome, ContactMethod method, String note) {}

    @Query("select new com.elections.promoter.voter.FollowUpRepository$Row(f.voter.id, f.followUpDate, f.id, f.outcome, f.contactMethod, f.note) "
            + "from FollowUp f")
    List<Row> findAllRows();

    @Query("select new com.elections.promoter.voter.FollowUpRepository$Row(f.voter.id, f.followUpDate, f.id, f.outcome, f.contactMethod, f.note) "
            + "from FollowUp f where f.voter.id in :voterIds")
    List<Row> findRowsForVoters(Collection<Long> voterIds);
}
