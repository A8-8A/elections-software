package com.elections.promoter.auth;

import com.elections.promoter.auth.AuthDtos.LoginRequest;
import com.elections.promoter.auth.AuthDtos.MeResponse;
import com.elections.promoter.auth.AuthDtos.RegisterRequest;
import com.elections.promoter.auth.AuthDtos.SessionUser;
import com.elections.promoter.common.RateLimiter;
import com.elections.promoter.security.AuthCookies;
import com.elections.promoter.security.AuthPrincipal;
import com.elections.promoter.security.JwtService;
import com.elections.promoter.security.Role;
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

    /** Open sign-up: creates an active account and signs the new promoter in. */
    @PostMapping("/api/auth/register")
    public ResponseEntity<MeResponse> register(@Valid @RequestBody RegisterRequest req, HttpServletRequest http,
                                               HttpServletResponse res) {
        rateLimiter.check("register:" + http.getRemoteAddr(), 100, Duration.ofMinutes(15));
        AuthPrincipal principal = authService.register(req);
        cookies.write(res, jwtService.issue(principal.role(), principal.id()), jwtService.getTtl());
        return ResponseEntity.status(HttpStatus.CREATED).body(new MeResponse(SessionUser.of(principal)));
    }

    @PostMapping("/api/auth/login")
    public MeResponse login(@Valid @RequestBody LoginRequest req, HttpServletRequest http, HttpServletResponse res) {
        limitLogin(req.email(), http);
        AuthPrincipal principal = authService.login(req.email(), req.password(), Role.PROMOTER);
        cookies.write(res, jwtService.issue(principal.role(), principal.id()), jwtService.getTtl());
        return new MeResponse(SessionUser.of(principal));
    }

    @PostMapping("/api/admin/auth/login")
    public MeResponse adminLogin(@Valid @RequestBody LoginRequest req, HttpServletRequest http, HttpServletResponse res) {
        limitLogin(req.email(), http);
        AuthPrincipal principal = authService.login(req.email(), req.password(), Role.ADMIN);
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
