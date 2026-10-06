package com.elections.promoter.auth;

import com.elections.promoter.auth.AuthDtos.LoginRequest;
import com.elections.promoter.auth.AuthDtos.MeResponse;
import com.elections.promoter.auth.AuthDtos.MessageResponse;
import com.elections.promoter.auth.AuthDtos.RegisterRequest;
import com.elections.promoter.auth.AuthDtos.ResendVerificationRequest;
import com.elections.promoter.auth.AuthDtos.SessionUser;
import com.elections.promoter.auth.AuthDtos.VerifyEmailRequest;
import com.elections.promoter.common.RateLimiter;
import com.elections.promoter.security.AuthCookies;
import com.elections.promoter.security.AuthPrincipal;
import com.elections.promoter.security.JwtService;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import jakarta.validation.Valid;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RestController;

import java.time.Duration;
import java.util.Locale;

@RestController
public class AuthController {

    private final AuthService authService;
    private final JwtService jwtService;
    private final AuthCookies cookies;
    private final RateLimiter rateLimiter;

    public AuthController(AuthService authService, JwtService jwtService, AuthCookies cookies, RateLimiter rateLimiter) {
        this.authService = authService;
        this.jwtService = jwtService;
        this.cookies = cookies;
        this.rateLimiter = rateLimiter;
    }

    /** Called once by the frontend on load so the XSRF-TOKEN cookie is issued. */
    @GetMapping("/api/auth/csrf")
    public ResponseEntity<Void> csrf() {
        return ResponseEntity.noContent().build();
    }

    @GetMapping("/api/auth/me")
    public MeResponse me(@AuthenticationPrincipal AuthPrincipal principal) {
        return new MeResponse(principal == null ? null : SessionUser.of(principal));
    }

    @PostMapping("/api/auth/register")
    public ResponseEntity<MessageResponse> register(@Valid @RequestBody RegisterRequest req, HttpServletRequest http) {
        rateLimiter.check("register:" + http.getRemoteAddr(), 100, Duration.ofMinutes(15));
        authService.register(req);
        return ResponseEntity.status(HttpStatus.CREATED).body(new MessageResponse(
                "Account created! We sent a verification link to your email."));
    }

    @PostMapping("/api/auth/verify-email")
    public MessageResponse verify(@Valid @RequestBody VerifyEmailRequest req, HttpServletRequest http) {
        rateLimiter.check("verify:" + http.getRemoteAddr(), 200, Duration.ofMinutes(15));
        authService.verifyEmail(req.token());
        return new MessageResponse("Email verified! An admin will now review your account.");
    }

    @PostMapping("/api/auth/resend-verification")
    public MessageResponse resend(@Valid @RequestBody ResendVerificationRequest req, HttpServletRequest http) {
        rateLimiter.check("resend:" + http.getRemoteAddr(), 50, Duration.ofMinutes(15));
        rateLimiter.check("resend-email:" + req.email().toLowerCase(Locale.ROOT), 3, Duration.ofHours(1));
        authService.resendVerification(req.email());
        return new MessageResponse("If that account exists and is not verified yet, a new link is on its way.");
    }

    @PostMapping("/api/auth/login")
    public MeResponse login(@Valid @RequestBody LoginRequest req, HttpServletRequest http, HttpServletResponse res) {
        limitLogin(req.email(), http);
        AuthPrincipal principal = authService.loginPromoter(req.email(), req.password());
        cookies.write(res, jwtService.issue(principal.role(), principal.id()), jwtService.getTtl());
        return new MeResponse(SessionUser.of(principal));
    }

    @PostMapping("/api/admin/auth/login")
    public MeResponse adminLogin(@Valid @RequestBody LoginRequest req, HttpServletRequest http, HttpServletResponse res) {
        limitLogin(req.email(), http);
        AuthPrincipal principal = authService.loginAdmin(req.email(), req.password());
        cookies.write(res, jwtService.issue(principal.role(), principal.id()), jwtService.getTtl());
        return new MeResponse(SessionUser.of(principal));
    }

    @PostMapping("/api/auth/logout")
    public ResponseEntity<Void> logout(HttpServletResponse res) {
        cookies.clear(res);
        return ResponseEntity.noContent().build();
    }

    private void limitLogin(String email, HttpServletRequest http) {
        // Per-IP limits are generous because a whole campus can share one public IP (university Wi-Fi);
        // the per-account limit below is what stops password guessing.
        rateLimiter.check("login-ip:" + http.getRemoteAddr(), 300, Duration.ofMinutes(10));
        rateLimiter.check("login-email:" + email.trim().toLowerCase(Locale.ROOT), 8, Duration.ofMinutes(10));
    }
}
