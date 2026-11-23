package com.elections.promoter.equipment;

import com.elections.promoter.finance.Sponsor;
import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.EnumType;
import jakarta.persistence.Enumerated;
import jakarta.persistence.FetchType;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.JoinColumn;
import jakarta.persistence.ManyToOne;
import jakarta.persistence.Table;

import java.time.Instant;

/** EQUIPMENT: an item the campaign owns, borrowed (possibly from a sponsor) or rented. */
@Entity
@Table(name = "equipment")
public class Equipment {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    @Column(name = "equipment_id")
    private Long id;

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "lent_by_sponsor_id")
    private Sponsor lentBy;

    @Column(nullable = false)
    private String name;

    @Column(nullable = false)
    private String category;

    @Enumerated(EnumType.STRING)
    @Column(name = "condition", nullable = false)
    private Condition condition = Condition.GOOD;

    @Enumerated(EnumType.STRING)
    @Column(nullable = false)
    private OwnershipType ownershipType;

    @Column(nullable = false, updatable = false)
    private Instant createdAt = Instant.now();

    public void update(String name, String category, Condition condition, OwnershipType ownershipType, Sponsor lentBy) {
        this.name = name;
        this.category = category;
        this.condition = condition;
        this.ownershipType = ownershipType;
        this.lentBy = ownershipType == OwnershipType.BORROWED ? lentBy : null;
    }

    public Long getId() { return id; }
    public Sponsor getLentBy() { return lentBy; }
    public String getName() { return name; }
    public String getCategory() { return category; }
    public Condition getCondition() { return condition; }
    public OwnershipType getOwnershipType() { return ownershipType; }
    public Instant getCreatedAt() { return createdAt; }
}
