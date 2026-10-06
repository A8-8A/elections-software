package com.elections.promoter.auth;

import com.elections.promoter.security.AuthPrincipal;
import jakarta.validation.constraints.Email;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;

public final class AuthDtos {

    private AuthDtos() {}

    public record RegisterRequest(
            @NotBlank(message = "First name is required") @Size(max = 80, message = "First name is too long")
            String firstName,
            @NotBlank(message = "Last name is required") @Size(max = 80, message = "Last name is too long")
            String lastName,
            @NotBlank(message = "Email is required") @Email(message = "Enter a valid email address")
            @Size(max = 255, message = "Email is too long")
            String email,
            @NotBlank(message = "Phone number is required") @Size(max = 32, message = "Phone number is too long")
            String phone,
            @NotBlank(message = "Password is required")
            @Size(min = 8, max = 72, message = "Password must be 8 to 72 characters")
            @Pattern(regexp = "^(?=.*[A-Za-z])(?=.*\\d).+$", message = "Password must contain letters and numbers")
            String password
    ) {}

    public record LoginRequest(
            @NotBlank(message = "Email is required") @Size(max = 255, message = "Incorrect email or password") String email,
            @NotBlank(message = "Password is required") @Size(max = 1000, message = "Incorrect email or password") String password
    ) {}

    public record VerifyEmailRequest(@NotBlank @Size(max = 200) String token) {}

    public record ResendVerificationRequest(@NotBlank @Email @Size(max = 255) String email) {}

    public record MessageResponse(String message) {}

    public record MeResponse(SessionUser user) {}

    public record SessionUser(Long id, String role, String email, String displayName) {
        public static SessionUser of(AuthPrincipal p) {
            return new SessionUser(p.id(), p.role().name(), p.email(), p.displayName());
        }
    }
}
