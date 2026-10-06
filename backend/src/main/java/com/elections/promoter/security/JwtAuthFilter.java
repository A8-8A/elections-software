package com.elections.promoter.security;

import com.elections.promoter.admin.AdminRepository;
import com.elections.promoter.user.UserRepository;
import com.elections.promoter.user.UserStatus;
import jakarta.servlet.FilterChain;
import jakarta.servlet.ServletException;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import org.springframework.security.authentication.UsernamePasswordAuthenticationToken;
import org.springframework.security.core.authority.SimpleGrantedAuthority;
import org.springframework.security.core.context.SecurityContextHolder;
import org.springframework.stereotype.Component;
import org.springframework.web.filter.OncePerRequestFilter;

import java.io.IOException;
import java.util.List;
import java.util.Optional;

/**
 * Authenticates requests from the session cookie. The account is re-checked on every request,
 * so revoking a promoter takes effect immediately rather than when the token expires.
 */
@Component
public class JwtAuthFilter extends OncePerRequestFilter {

    private final JwtService jwtService;
    private final AuthCookies authCookies;
    private final UserRepository users;
    private final AdminRepository admins;

    public JwtAuthFilter(JwtService jwtService, AuthCookies authCookies, UserRepository users, AdminRepository admins) {
        this.jwtService = jwtService;
        this.authCookies = authCookies;
        this.users = users;
        this.admins = admins;
    }

    @Override
    protected boolean shouldNotFilter(HttpServletRequest request) {
        return !request.getRequestURI().startsWith("/api/");
    }

    @Override
    protected void doFilterInternal(HttpServletRequest request, HttpServletResponse response, FilterChain chain)
            throws ServletException, IOException {
        authCookies.read(request)
                .flatMap(jwtService::parse)
                .flatMap(this::loadPrincipal)
                .ifPresent(principal -> {
                    var auth = new UsernamePasswordAuthenticationToken(principal, null,
                            List.of(new SimpleGrantedAuthority("ROLE_" + principal.role().name())));
                    SecurityContextHolder.getContext().setAuthentication(auth);
                });
        chain.doFilter(request, response);
    }

    private Optional<AuthPrincipal> loadPrincipal(JwtService.TokenData data) {
        return switch (data.role()) {
            case ADMIN -> admins.findById(data.subjectId())
                    .map(a -> new AuthPrincipal(a.getId(), Role.ADMIN, a.getEmail(),
                            a.getDisplayName() != null ? a.getDisplayName() : "Admin"));
            case PROMOTER -> users.findById(data.subjectId())
                    .filter(u -> u.isEmailVerified() && u.getStatus() == UserStatus.APPROVED)
                    .map(u -> new AuthPrincipal(u.getId(), Role.PROMOTER, u.getEmail(), u.getFullName()));
        };
    }
}
