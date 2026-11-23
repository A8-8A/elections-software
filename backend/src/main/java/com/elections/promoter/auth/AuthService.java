package com.elections.promoter.auth;

import com.elections.promoter.account.Account;
import com.elections.promoter.account.AccountRepository;
import com.elections.promoter.account.Admin;
import com.elections.promoter.account.AdminRepository;
import com.elections.promoter.account.Promoter;
import com.elections.promoter.account.PromoterRepository;
import com.elections.promoter.auth.AuthDtos.RegisterRequest;
import com.elections.promoter.common.ApiException;
import com.elections.promoter.common.PhoneNormalizer;
import com.elections.promoter.security.AuthPrincipal;
import com.elections.promoter.security.Role;
import com.elections.promoter.security.SecurityConfig;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.http.HttpStatus;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.nio.charset.StandardCharsets;
import java.util.Locale;

@Service
public class AuthService {

    private final AccountRepository accounts;
    private final AdminRepository admins;
    private final PromoterRepository promoters;
    private final PasswordEncoder encoder;
    private final PhoneNormalizer phones;
    /** Compared against when the account does not exist, so response time doesn't reveal registered emails. */
    private final String dummyHash;

    public AuthService(AccountRepository accounts, AdminRepository admins, PromoterRepository promoters,
                       PasswordEncoder encoder, PhoneNormalizer phones) {
        this.accounts = accounts;
        this.admins = admins;
        this.promoters = promoters;
        this.encoder = encoder;
        this.phones = phones;
        this.dummyHash = encoder.encode("dummy-password-for-timing");
    }

    /**
     * Open sign-up: the ACCOUNT and its PROMOTER row are created together (total participation), the promoter
     * is active immediately and the caller is signed in. Every promoter is reviewed by one admin; for
     * self sign-ups that is the first admin, until another admin revokes or restores the account.
     */
    @Transactional
    public AuthPrincipal register(RegisterRequest req) {
        String email = req.email().trim().toLowerCase(Locale.ROOT);
        if (!phones.isValid(req.phone())) {
            throw ApiException.badRequest("Enter a valid phone number");
        }
        if (req.password().getBytes(StandardCharsets.UTF_8).length > 72) {
            throw ApiException.badRequest("Password is too long");
        }
        String phoneNormalized = phones.normalize(req.phone());
        // One account per person: the same email OR the same phone number (in any format) can't sign up twice.
        if (accounts.findByEmailIgnoreCase(email).isPresent() || promoters.existsByPhoneNormalized(phoneNormalized)) {
            throw accountExists();
        }
        Admin reviewer = admins.findFirstByOrderByIdAsc().orElseThrow(() -> new ApiException(
                HttpStatus.SERVICE_UNAVAILABLE, "NO_ADMIN", "Sign-up isn't open yet. Please try again later."));
        Promoter promoter;
        try {
            Account account = accounts.save(new Account(email, encoder.encode(req.password()), Role.PROMOTER));
            promoter = promoters.saveAndFlush(new Promoter(account, req.firstName().trim(), req.lastName().trim(),
                    PhoneNormalizer.toAsciiDigits(req.phone()), phoneNormalized, reviewer));
        } catch (DataIntegrityViolationException e) {
            // Two sign-ups with the same email or phone at the same moment: a unique index rejects the second.
            throw accountExists();
        }
        return new AuthPrincipal(promoter.getId(), Role.PROMOTER, email, promoter.getFullName());
    }

    /** Promoters and admins share the ACCOUNT table; each sign-in page only accepts its own account type. */
    @Transactional
    public AuthPrincipal login(String email, String password, Role expected) {
        Account account = accounts.findByEmailIgnoreCase(email.trim())
                .filter(a -> a.getType() == expected)
                .orElse(null);
        if (account == null) {
            matches(password, dummyHash);
            throw invalidCredentials();
        }
        if (!matches(password, account.getPasswordHash())) {
            throw invalidCredentials();
        }
        if (needsRehash(account.getPasswordHash())) {
            account.setPasswordHash(encoder.encode(password));
        }
        if (expected == Role.ADMIN) {
            Admin admin = admins.findById(account.getId()).orElseThrow(AuthService::invalidCredentials);
            return new AuthPrincipal(admin.getId(), Role.ADMIN, account.getEmail(), admin.getDisplayName());
        }
        Promoter promoter = promoters.findById(account.getId()).orElseThrow(AuthService::invalidCredentials);
        if (!promoter.isActive()) {
            throw new ApiException(HttpStatus.FORBIDDEN, "REJECTED",
                    "Your account has been disabled by an admin. Contact the campaign team if this is a mistake.");
        }
        return new AuthPrincipal(promoter.getId(), Role.PROMOTER, account.getEmail(), promoter.getFullName());
    }

    /** bcrypt only uses the first 72 bytes; longer inputs are rejected by the encoder, so treat them as wrong. */
    private boolean matches(String password, String hash) {
        if (password.getBytes(StandardCharsets.UTF_8).length > 72) {
            return false;
        }
        return encoder.matches(password, hash);
    }

    /**
     * Hashes made with a higher bcrypt cost than {@link SecurityConfig#BCRYPT_COST}
     * (e.g. admins created with gen_salt('bf', 12)) are re-hashed after a successful login so logins stay fast.
     */
    private static boolean needsRehash(String hash) {
        return hash != null && hash.length() > 7 && hash.startsWith("$2")
                && Integer.parseInt(hash.substring(4, 6)) > SecurityConfig.BCRYPT_COST;
    }

    /** Deliberately doesn't say whether the email or the phone matched. */
    private static ApiException accountExists() {
        return new ApiException(HttpStatus.CONFLICT, "ACCOUNT_EXISTS",
                "An account with these details (email or phone number) already exists. Try signing in instead.");
    }

    private static ApiException invalidCredentials() {
        return new ApiException(HttpStatus.UNAUTHORIZED, "INVALID_CREDENTIALS", "Incorrect email or password");
    }
}
