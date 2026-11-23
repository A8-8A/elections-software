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

/** EXPENSE: money spent, recorded by an admin, optionally for one piece of equipment. */
@Entity
@Table(name = "expenses")
public class Expense {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    @Column(name = "expense_id")
    private Long id;

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "recorded_by", nullable = false)
    private Admin recordedBy;

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "equipment_id")
    private Equipment equipment;

    @Column(nullable = false)
    private String description;

    @Column(nullable = false)
    private BigDecimal amount;

    @Enumerated(EnumType.STRING)
    @Column(nullable = false)
    private Currency currency;

    @Column(nullable = false)
    private LocalDate spentOn;

    @Enumerated(EnumType.STRING)
    @Column(nullable = false)
    private ExpenseCategory category;

    @Column(nullable = false, updatable = false)
    private Instant createdAt = Instant.now();

    protected Expense() {}

    public Expense(Admin recordedBy, Equipment equipment, String description, BigDecimal amount, Currency currency,
                   LocalDate spentOn, ExpenseCategory category) {
        this.recordedBy = recordedBy;
        this.equipment = equipment;
        this.description = description;
        this.amount = amount;
        this.currency = currency;
        this.spentOn = spentOn;
        this.category = category;
    }

    public Long getId() { return id; }
    public Admin getRecordedBy() { return recordedBy; }
    public Equipment getEquipment() { return equipment; }
    public String getDescription() { return description; }
    public BigDecimal getAmount() { return amount; }
    public Currency getCurrency() { return currency; }
    public LocalDate getSpentOn() { return spentOn; }
    public ExpenseCategory getCategory() { return category; }
    public Instant getCreatedAt() { return createdAt; }
}
