package com.elections.promoter.equipment;

import com.elections.promoter.account.Promoter;
import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.FetchType;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.JoinColumn;
import jakarta.persistence.ManyToOne;
import jakarta.persistence.Table;

import java.time.Instant;

/**
 * EQUIPMENT_ALLOCATION: an item checked out to the promoter responsible for it. Bookings of the same item can
 * never overlap (database exclusion constraint); a returned booking ends at its return time.
 */
@Entity
@Table(name = "equipment_allocations")
public class EquipmentAllocation {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    @Column(name = "allocation_id")
    private Long id;

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "equipment_id", nullable = false)
    private Equipment equipment;

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "promoter_id", nullable = false)
    private Promoter promoter;

    @Column(nullable = false)
    private Instant checkoutAt;

    @Column(nullable = false)
    private Instant expectedReturnAt;

    private Instant returnedAt;

    @Column(nullable = false, updatable = false)
    private Instant createdAt = Instant.now();

    protected EquipmentAllocation() {}

    public EquipmentAllocation(Equipment equipment, Promoter promoter, Instant checkoutAt, Instant expectedReturnAt) {
        this.equipment = equipment;
        this.promoter = promoter;
        this.checkoutAt = checkoutAt;
        this.expectedReturnAt = expectedReturnAt;
    }

    /** End of the booked period: the return time once returned, otherwise the expected return. */
    public Instant getEnd() {
        return returnedAt != null ? returnedAt : expectedReturnAt;
    }

    public boolean isOverdue(Instant now) {
        return returnedAt == null && expectedReturnAt.isBefore(now);
    }

    public Long getId() { return id; }
    public Equipment getEquipment() { return equipment; }
    public Promoter getPromoter() { return promoter; }
    public Instant getCheckoutAt() { return checkoutAt; }
    public Instant getExpectedReturnAt() { return expectedReturnAt; }
    public Instant getReturnedAt() { return returnedAt; }
    public void setReturnedAt(Instant returnedAt) { this.returnedAt = returnedAt; }
    public Instant getCreatedAt() { return createdAt; }
}
