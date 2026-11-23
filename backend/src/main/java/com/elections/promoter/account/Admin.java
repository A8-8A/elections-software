package com.elections.promoter.account;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.FetchType;
import jakarta.persistence.Id;
import jakarta.persistence.JoinColumn;
import jakarta.persistence.MapsId;
import jakarta.persistence.OneToOne;
import jakarta.persistence.Table;

/** ADMIN subclass: shares its key with ACCOUNT. Admins are created in the database (scripts/create-admin.sql). */
@Entity
@Table(name = "admins")
public class Admin {

    @Id
    @Column(name = "account_id")
    private Long id;

    @MapsId
    @OneToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "account_id")
    private Account account;

    private String displayName;

    protected Admin() {}

    public Long getId() { return id; }
    public Account getAccount() { return account; }
    public String getDisplayName() { return displayName != null && !displayName.isBlank() ? displayName : "Admin"; }
}
