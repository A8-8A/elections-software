package com.elections.promoter.auth;

import com.elections.promoter.admin.Admin;
import com.elections.promoter.admin.AdminRepository;
import com.elections.promoter.auth.AuthDtos.RegisterRequest;
import com.elections.promoter.common.ApiException;
import com.elections.promoter.common.PhoneNormalizer;
import com.elections.promoter.security.AuthPrincipal;
import com.elections.promoter.security.Role;
import com.elections.promoter.user.User;
import com.elections.promoter.user.UserRepository;
import com.elections.promoter.user.UserStatus;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.http.HttpStatus;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.nio.charset.StandardCharsets;
import java.time.Instant;
import java.util.Locale;

@Service
public class AuthService {

    private final UserRepository users;
    private final AdminRepository admins;
    private final PasswordEncoder encoder;
    private final PhoneNormalizer phones;
    /** Compared against when the account does not exist, so response time doesn't reveal registered emails. */
    private final String dummyHash;

    public AuthService(UserRepository users, AdminRepository admins, PasswordEncoder encoder, PhoneNormalizer phones) {
        this.users = users;
        this.admins = admins;
        this.encoder = encoder;
        this.phones = phones;
        this.dummyHash = encoder.encode("dummy-password-for-timing");
    }

    /** Open sign-up: the account is active immediately and the caller is signed in. */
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
        if (users.findByEmailIgnoreCase(email).isPresent() || admins.findByEmailIgnoreCase(email).isPresent()
                || users.existsByPhoneNormalized(phoneNormalized)) {
            throw accountExists();
        }
        User user = new User();
        user.setFirstName(req.firstName().trim());
        user.setLastName(req.lastName().trim());
        user.setEmail(email);
        user.setPhone(PhoneNormalizer.toAsciiDigits(req.phone()));
        user.setPhoneNormalized(phoneNormalized);
        user.setPasswordHash(encoder.encode(req.password()));
        user.setStatus(UserStatus.APPROVED);
        user.setReviewedAt(Instant.now());
        try {
            users.saveAndFlush(user);
        } catch (DataIntegrityViolationException e) {
            // Two sign-ups with the same email or phone at the same moment: a unique index rejects the second.
            throw accountExists();
        }
        return new AuthPrincipal(user.getId(), Role.PROMOTER, user.getEmail(), user.getFullName());
    }

    @Transactional
    public AuthPrincipal loginPromoter(String email, String password) {
        User user = users.findByEmailIgnoreCase(email.trim()).orElse(null);
        if (user == null) {
            matches(password, dummyHash);
            throw invalidCredentials();
        }
        if (!matches(password, user.getPasswordHash())) {
            throw invalidCredentials();
        }
        if (needsRehash(user.getPasswordHash())) {
            user.setPasswordHash(encoder.encode(password));
        }
        if (user.getStatus() == UserStatus.REJECTED) {
            throw new ApiException(HttpStatus.FORBIDDEN, "REJECTED",
                    "Your account has been disabled by an admin. Contact the campaign team if this is a mistake.");
        }
        return new AuthPrincipal(user.getId(), Role.PROMOTER, user.getEmail(), user.getFullName());
    }

    @Transactional
    public AuthPrincipal loginAdmin(String email, String password) {
        Admin admin = admins.findByEmailIgnoreCase(email.trim()).orElse(null);
        if (admin == null) {
            matches(password, dummyHash);
            throw invalidCredentials();
        }
        if (!matches(password, admin.getPasswordHash())) {
            throw invalidCredentials();
        }
        if (needsRehash(admin.getPasswordHash())) {
            admin.setPasswordHash(encoder.encode(password));
        }
        return new AuthPrincipal(admin.getId(), Role.ADMIN, admin.getEmail(),
                admin.getDisplayName() != null ? admin.getDisplayName() : "Admin");
    }

    /** bcrypt only uses the first 72 bytes; longer inputs are rejected by the encoder, so treat them as wrong. */
    private boolean matches(String password, String hash) {
        if (password.getBytes(StandardCharsets.UTF_8).length > 72) {
            return false;
        }
        return encoder.matches(password, hash);
    }

    /**
     * Hashes made with a higher bcrypt cost than {@link com.elections.promoter.security.SecurityConfig#BCRYPT_COST}
     * (e.g. admins created with gen_salt('bf', 12)) are re-hashed after a successful login so logins stay fast.
     */
    private static boolean needsRehash(String hash) {
        return hash != null && hash.length() > 7 && hash.startsWith("$2")
                && Integer.parseInt(hash.substring(4, 6)) > com.elections.promoter.security.SecurityConfig.BCRYPT_COST;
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
