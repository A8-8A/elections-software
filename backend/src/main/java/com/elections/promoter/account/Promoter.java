package com.elections.promoter.account;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.EnumType;
import jakarta.persistence.Enumerated;
import jakarta.persistence.FetchType;
import jakarta.persistence.Id;
import jakarta.persistence.JoinColumn;
import jakarta.persistence.ManyToOne;
import jakarta.persistence.MapsId;
import jakarta.persistence.OneToOne;
import jakarta.persistence.Table;

import java.time.Instant;

/** PROMOTER subclass: shares its key with ACCOUNT and is reviewed by exactly one ADMIN. */
@Entity
@Table(name = "promoters")
public class Promoter {

    @Id
    @Column(name = "account_id")
    private Long id;

    @MapsId
    @OneToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "account_id")
    private Account account;

    @Column(nullable = false)
    private String firstName;

    @Column(nullable = false)
    private String lastName;

    @Column(nullable = false)
    private String phone;

    /** Canonical form of {@link #phone} (see PhoneNormalizer); unique among active promoters. */
    @Column(nullable = false)
    private String phoneNormalized;

    @Enumerated(EnumType.STRING)
    @Column(nullable = false)
    private PromoterStatus status = PromoterStatus.APPROVED;

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "reviewed_by", nullable = false)
    private Admin reviewedBy;

    private Instant reviewedAt;

    protected Promoter() {}

    public Promoter(Account account, String firstName, String lastName, String phone, String phoneNormalized,
                    Admin reviewedBy) {
        this.account = account;
        this.firstName = firstName;
        this.lastName = lastName;
        this.phone = phone;
        this.phoneNormalized = phoneNormalized;
        this.reviewedBy = reviewedBy;
        this.reviewedAt = Instant.now();
    }

    public String getFullName() {
        return firstName + " " + lastName;
    }

    /** Revoke or restore: the acting admin becomes the reviewer. */
    public void review(PromoterStatus status, Admin by) {
        this.status = status;
        this.reviewedBy = by;
        this.reviewedAt = Instant.now();
    }

    public Long getId() { return id; }
    public Account getAccount() { return account; }
    public String getEmail() { return account.getEmail(); }
    public String getFirstName() { return firstName; }
    public String getLastName() { return lastName; }
    public String getPhone() { return phone; }
    public String getPhoneNormalized() { return phoneNormalized; }
    public PromoterStatus getStatus() { return status; }
    public boolean isActive() { return status == PromoterStatus.APPROVED; }
    public Admin getReviewedBy() { return reviewedBy; }
    public Instant getReviewedAt() { return reviewedAt; }
}
