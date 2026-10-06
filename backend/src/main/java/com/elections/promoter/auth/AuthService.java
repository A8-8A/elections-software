package com.elections.promoter.auth;

import com.elections.promoter.admin.Admin;
import com.elections.promoter.admin.AdminRepository;
import com.elections.promoter.auth.AuthDtos.RegisterRequest;
import com.elections.promoter.common.ApiException;
import com.elections.promoter.common.PhoneNormalizer;
import com.elections.promoter.config.AppProperties;
import com.elections.promoter.mail.MailService;
import com.elections.promoter.security.AuthPrincipal;
import com.elections.promoter.security.Role;
import com.elections.promoter.user.User;
import com.elections.promoter.user.UserRepository;
import com.elections.promoter.user.UserStatus;
import org.springframework.http.HttpStatus;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.security.SecureRandom;
import java.time.Duration;
import java.time.Instant;
import java.util.Base64;
import java.util.HexFormat;
import java.util.Locale;

@Service
public class AuthService {

    private static final SecureRandom RANDOM = new SecureRandom();

    private final UserRepository users;
    private final AdminRepository admins;
    private final VerificationTokenRepository tokens;
    private final PasswordEncoder encoder;
    private final MailService mail;
    private final PhoneNormalizer phones;
    private final Duration verificationTtl;
    /** Compared against when the account does not exist, so response time doesn't reveal registered emails. */
    private final String dummyHash;

    public AuthService(UserRepository users, AdminRepository admins, VerificationTokenRepository tokens,
                       PasswordEncoder encoder, MailService mail, PhoneNormalizer phones, AppProperties props) {
        this.users = users;
        this.admins = admins;
        this.tokens = tokens;
        this.encoder = encoder;
        this.mail = mail;
        this.phones = phones;
        this.verificationTtl = Duration.ofHours(props.verification().ttlHours());
        this.dummyHash = encoder.encode("dummy-password-for-timing");
    }

    @Transactional
    public void register(RegisterRequest req) {
        String email = req.email().trim().toLowerCase(Locale.ROOT);
        if (!phones.isValid(req.phone())) {
            throw ApiException.badRequest("Enter a valid phone number");
        }
        if (users.findByEmailIgnoreCase(email).isPresent() || admins.findByEmailIgnoreCase(email).isPresent()) {
            throw new ApiException(HttpStatus.CONFLICT, "EMAIL_TAKEN", "An account with this email already exists");
        }
        User user = new User();
        user.setFirstName(req.firstName().trim());
        user.setLastName(req.lastName().trim());
        user.setEmail(email);
        user.setPhone(req.phone().trim());
        user.setPasswordHash(encoder.encode(req.password()));
        users.save(user);
        sendVerification(user);
    }

    @Transactional
    public void verifyEmail(String rawToken) {
        VerificationToken token = tokens.findByTokenHash(sha256(rawToken))
                .orElseThrow(() -> ApiException.badRequest("This verification link is invalid"));
        User user = token.getUser();
        if (user.isEmailVerified()) {
            return;
        }
        if (token.getUsedAt() != null || token.getExpiresAt().isBefore(Instant.now())) {
            throw new ApiException(HttpStatus.GONE, "TOKEN_EXPIRED",
                    "This verification link has expired. Request a new one from the sign-in page.");
        }
        token.setUsedAt(Instant.now());
        user.setEmailVerified(true);
        user.setVerifiedAt(Instant.now());
    }

    @Transactional
    public void resendVerification(String email) {
        users.findByEmailIgnoreCase(email.trim())
                .filter(u -> !u.isEmailVerified())
                .ifPresent(this::sendVerification);
    }

    @Transactional(readOnly = true)
    public AuthPrincipal loginPromoter(String email, String password) {
        User user = users.findByEmailIgnoreCase(email.trim()).orElse(null);
        if (user == null) {
            encoder.matches(password, dummyHash);
            throw invalidCredentials();
        }
        if (!encoder.matches(password, user.getPasswordHash())) {
            throw invalidCredentials();
        }
        if (!user.isEmailVerified()) {
            throw new ApiException(HttpStatus.FORBIDDEN, "EMAIL_NOT_VERIFIED",
                    "Please verify your email first. Check your inbox for the verification link.");
        }
        if (user.getStatus() == UserStatus.PENDING) {
            throw new ApiException(HttpStatus.FORBIDDEN, "PENDING_APPROVAL",
                    "Your account is waiting for admin approval. You'll get an email once you're approved.");
        }
        if (user.getStatus() == UserStatus.REJECTED) {
            throw new ApiException(HttpStatus.FORBIDDEN, "REJECTED", "Your account does not have access.");
        }
        return new AuthPrincipal(user.getId(), Role.PROMOTER, user.getEmail(), user.getFullName());
    }

    @Transactional(readOnly = true)
    public AuthPrincipal loginAdmin(String email, String password) {
        Admin admin = admins.findByEmailIgnoreCase(email.trim()).orElse(null);
        if (admin == null) {
            encoder.matches(password, dummyHash);
            throw invalidCredentials();
        }
        if (!encoder.matches(password, admin.getPasswordHash())) {
            throw invalidCredentials();
        }
        return new AuthPrincipal(admin.getId(), Role.ADMIN, admin.getEmail(),
                admin.getDisplayName() != null ? admin.getDisplayName() : "Admin");
    }

    private void sendVerification(User user) {
        tokens.deleteAllForUser(user.getId());
        byte[] bytes = new byte[32];
        RANDOM.nextBytes(bytes);
        String raw = Base64.getUrlEncoder().withoutPadding().encodeToString(bytes);
        tokens.save(new VerificationToken(user, sha256(raw), Instant.now().plus(verificationTtl)));
        mail.sendVerification(user.getEmail(), user.getFirstName(), raw);
    }

    private static ApiException invalidCredentials() {
        return new ApiException(HttpStatus.UNAUTHORIZED, "INVALID_CREDENTIALS", "Incorrect email or password");
    }

    static String sha256(String value) {
        try {
            byte[] hash = MessageDigest.getInstance("SHA-256").digest(value.getBytes(StandardCharsets.UTF_8));
            return HexFormat.of().formatHex(hash);
        } catch (NoSuchAlgorithmException e) {
            throw new IllegalStateException(e);
        }
    }
}
