package com.elections.promoter.mail;

import org.springframework.http.HttpStatusCode;
import org.springframework.http.MediaType;
import org.springframework.web.client.RestClient;

import java.util.List;
import java.util.Map;

/**
 * Sends transactional email through Brevo's HTTP API (https://developers.brevo.com/reference/sendtransacemail).
 * Uses HTTPS instead of SMTP, which also works on hosts that block outbound SMTP ports.
 */
public class BrevoEmailSender {

    private final RestClient client;

    public BrevoEmailSender(RestClient.Builder builder, String baseUrl, String apiKey) {
        this.client = builder
                .baseUrl(baseUrl)
                .defaultHeader("api-key", apiKey)
                .defaultHeader("accept", MediaType.APPLICATION_JSON_VALUE)
                .build();
    }

    public void send(String fromEmail, String fromName, String to, String subject, String text, String html) {
        Map<String, Object> body = Map.of(
                "sender", Map.of("email", fromEmail, "name", fromName),
                "to", List.of(Map.of("email", to)),
                "subject", subject,
                "htmlContent", html,
                "textContent", text);
        client.post()
                .uri("/smtp/email")
                .contentType(MediaType.APPLICATION_JSON)
                .body(body)
                .retrieve()
                .onStatus(HttpStatusCode::isError, (req, res) -> {
                    String detail = new String(res.getBody().readAllBytes());
                    throw new IllegalStateException("Brevo returned " + res.getStatusCode() + ": " + detail);
                })
                .toBodilessEntity();
    }
}
