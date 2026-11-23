package com.elections.promoter.equipment;

import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;

import java.time.Instant;
import java.util.List;

public interface AllocationRepository extends JpaRepository<EquipmentAllocation, Long> {

    @Query("select a from EquipmentAllocation a join fetch a.equipment join fetch a.promoter p "
            + "order by a.checkoutAt desc, a.id desc")
    List<EquipmentAllocation> findAllDetailed();

    /** Items with the promoter now or booked for them later (not yet returned). */
    @Query("select a from EquipmentAllocation a join fetch a.equipment "
            + "where a.promoter.id = :promoterId and a.returnedAt is null order by a.checkoutAt asc")
    List<EquipmentAllocation> findOpenForPromoter(Long promoterId);

    /** Bookings of the item whose period overlaps [from, to). Mirrors the database exclusion constraint. */
    @Query("select count(a) > 0 from EquipmentAllocation a where a.equipment.id = :equipmentId "
            + "and a.checkoutAt < :to and coalesce(a.returnedAt, a.expectedReturnAt) > :from")
    boolean overlaps(Long equipmentId, Instant from, Instant to);

    boolean existsByEquipmentId(Long equipmentId);
}
