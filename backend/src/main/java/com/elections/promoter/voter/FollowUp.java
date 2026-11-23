package com.elections.promoter.voter;

import com.elections.promoter.account.Account;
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

/** FOLLOW_UP: a later contact with a voter, made by a promoter (their own voters) or an admin (any voter). */
@Entity
@Table(name = "follow_ups")
public class FollowUp {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    @Column(name = "follow_up_id")
    private Long id;

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "voter_id", nullable = false)
    private Voter voter;

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "made_by", nullable = false)
    private Account madeBy;

    @Column(nullable = false)
    private Instant followUpDate = Instant.now();

    @Enumerated(EnumType.STRING)
    @Column(nullable = false)
    private ContactMethod contactMethod;

    @Enumerated(EnumType.STRING)
    @Column(nullable = false)
    private Outcome outcome;

    private String note;

    protected FollowUp() {}

    public FollowUp(Voter voter, Account madeBy, ContactMethod contactMethod, Outcome outcome, String note) {
        this.voter = voter;
        this.madeBy = madeBy;
        this.contactMethod = contactMethod;
        this.outcome = outcome;
        this.note = note;
    }

    public Long getId() { return id; }
    public Voter getVoter() { return voter; }
    public Account getMadeBy() { return madeBy; }
    public Instant getFollowUpDate() { return followUpDate; }
    public void setFollowUpDate(Instant followUpDate) { this.followUpDate = followUpDate; }
    public ContactMethod getContactMethod() { return contactMethod; }
    public Outcome getOutcome() { return outcome; }
    public String getNote() { return note; }
}
