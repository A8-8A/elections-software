package com.elections.promoter.finance;

import com.elections.promoter.account.Admin;
import com.elections.promoter.equipment.Equipment;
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

import java.math.BigDecimal;
import java.time.Instant;
import java.time.LocalDate;

/** SPONSORSHIP: money a sponsor gave, recorded by an admin, optionally earmarked for one piece of equipment. */
@Entity
@Table(name = "sponsorships")
public class Sponsorship {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    @Column(name = "sponsorship_id")
    private Long id;

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "sponsor_id", nullable = false)
    private Sponsor sponsor;

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "recorded_by", nullable = false)
    private Admin recordedBy;

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "equipment_id")
    private Equipment equipment;

    @Column(nullable = false)
    private BigDecimal amount;

    @Enumerated(EnumType.STRING)
    @Column(nullable = false)
    private Currency currency;

    @Column(nullable = false)
    private LocalDate receivedOn;

    private String note;

    @Column(nullable = false, updatable = false)
    private Instant createdAt = Instant.now();

    protected Sponsorship() {}

    public Sponsorship(Sponsor sponsor, Admin recordedBy, Equipment equipment, BigDecimal amount, Currency currency,
                       LocalDate receivedOn, String note) {
        this.sponsor = sponsor;
        this.recordedBy = recordedBy;
        this.equipment = equipment;
        this.amount = amount;
        this.currency = currency;
        this.receivedOn = receivedOn;
        this.note = note;
    }

    public Long getId() { return id; }
    public Sponsor getSponsor() { return sponsor; }
    public Admin getRecordedBy() { return recordedBy; }
    public Equipment getEquipment() { return equipment; }
    public BigDecimal getAmount() { return amount; }
    public Currency getCurrency() { return currency; }
    public LocalDate getReceivedOn() { return receivedOn; }
    public String getNote() { return note; }
    public Instant getCreatedAt() { return createdAt; }
}
