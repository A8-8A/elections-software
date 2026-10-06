package com.elections.promoter.security;

/** The authenticated caller, as stored in the Spring SecurityContext. */
public record AuthPrincipal(Long id, Role role, String email, String displayName) {}
