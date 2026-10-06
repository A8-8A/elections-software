package com.elections.promoter.voter;

import com.elections.promoter.user.User;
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

/** A person a promoter secured a vote from. */
@Entity
@Table(name = "voters")
public class Voter {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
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

    @Enumerated(EnumType.STRING)
    @Column(nullable = false)
    private Major major = Major.UNKNOWN;

    private String comment;

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "promoter_id")
    private User promoter;

    /** Free-text promoter name for imported rows that do not match an account. */
    private String promoterLabel;

    @Enumerated(EnumType.STRING)
    @Column(nullable = false)
    private VoterSource source = VoterSource.FORM;

    @Column(nullable = false)
    private Instant createdAt = Instant.now();

    public String getPromoterDisplayName() {
        if (promoter != null) {
            return promoter.getFullName();
        }
        return promoterLabel != null && !promoterLabel.isBlank() ? promoterLabel : "Imported";
    }

    public Long getId() { return id; }
    public String getFullName() { return fullName; }
    public void setFullName(String fullName) { this.fullName = fullName; }
    public String getPhone() { return phone; }
    public void setPhone(String phone) { this.phone = phone; }
    public String getPhoneNormalized() { return phoneNormalized; }
    public void setPhoneNormalized(String phoneNormalized) { this.phoneNormalized = phoneNormalized; }
    public YearOfStudy getYearOfStudy() { return yearOfStudy; }
    public void setYearOfStudy(YearOfStudy yearOfStudy) { this.yearOfStudy = yearOfStudy; }
    public Major getMajor() { return major; }
    public void setMajor(Major major) { this.major = major; }
    public String getComment() { return comment; }
    public void setComment(String comment) { this.comment = comment; }
    public User getPromoter() { return promoter; }
    public void setPromoter(User promoter) { this.promoter = promoter; }
    public String getPromoterLabel() { return promoterLabel; }
    public void setPromoterLabel(String promoterLabel) { this.promoterLabel = promoterLabel; }
    public VoterSource getSource() { return source; }
    public void setSource(VoterSource source) { this.source = source; }
    public Instant getCreatedAt() { return createdAt; }
    public void setCreatedAt(Instant createdAt) { this.createdAt = createdAt; }
}
