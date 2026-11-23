package com.elections.promoter.account;

/** APPROVED promoters can sign in; REJECTED ones were revoked by an admin (and can be restored). */
public enum PromoterStatus {
    APPROVED,
    REJECTED
}
