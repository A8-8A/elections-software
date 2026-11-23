package com.elections.promoter.voter;

import com.elections.promoter.account.Promoter;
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

/** VOTER: a person who said they'll vote for the candidate. One record per phone number, brought by one promoter. */
@Entity
@Table(name = "voters")
public class Voter {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    @Column(name = "voter_id")
    private Long id;

    @Column(nullable = false)
    private String fullName;

    @Column(nullable = false)
    private String phone;

    @Column(nullable = false)
    private String phoneNormalized;

    @Enumerated(EnumType.STRING)
    @Column(nullable = false)
    private YearOfStudy yearOfStudy = YearOfStudy.UNKNOWN;

    /** Whatever the promoter typed (trimmed); null when left empty. */
    private String major;

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "promoter_id", nullable = false)
    private Promoter promoter;

    @Enumerated(EnumType.STRING)
    @Column(nullable = false)
    private VoterSource source = VoterSource.FORM;

    @Column(nullable = false)
    private Instant createdAt = Instant.now();

    public Long getId() { return id; }
    public String getFullName() { return fullName; }
    public void setFullName(String fullName) { this.fullName = fullName; }
    public String getPhone() { return phone; }
    public void setPhone(String phone) { this.phone = phone; }
    public String getPhoneNormalized() { return phoneNormalized; }
    public void setPhoneNormalized(String phoneNormalized) { this.phoneNormalized = phoneNormalized; }
    public YearOfStudy getYearOfStudy() { return yearOfStudy; }
    public void setYearOfStudy(YearOfStudy yearOfStudy) { this.yearOfStudy = yearOfStudy; }
    public String getMajor() { return major; }
    public void setMajor(String major) { this.major = Majors.clean(major); }
    public Promoter getPromoter() { return promoter; }
    public void setPromoter(Promoter promoter) { this.promoter = promoter; }
    public VoterSource getSource() { return source; }
    public void setSource(VoterSource source) { this.source = source; }
    public Instant getCreatedAt() { return createdAt; }
    public void setCreatedAt(Instant createdAt) { this.createdAt = createdAt; }
}
