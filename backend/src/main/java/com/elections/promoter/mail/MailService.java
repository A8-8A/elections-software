package com.elections.promoter.mail;

import com.elections.promoter.config.AppProperties;
import jakarta.mail.internet.MimeMessage;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.client.BufferingClientHttpRequestFactory;
import org.springframework.http.client.ClientHttpRequestFactory;
import org.springframework.http.client.SimpleClientHttpRequestFactory;
import org.springframework.mail.javamail.JavaMailSender;
import org.springframework.mail.javamail.MimeMessageHelper;
import org.springframework.scheduling.annotation.Async;
import org.springframework.stereotype.Service;
import org.springframework.web.client.RestClient;
import org.springframework.web.util.HtmlUtils;

import java.nio.charset.StandardCharsets;

@Service
public class MailService {

    private static final Logger log = LoggerFactory.getLogger(MailService.class);

    private final ObjectProvider<JavaMailSender> senderProvider;
    private final AppProperties props;
    /** Preferred transport when BREVO_API_KEY is set; otherwise SMTP (MAIL_HOST); otherwise log only. */
    private final BrevoEmailSender brevo;
    private final boolean smtpConfigured;

    public MailService(ObjectProvider<JavaMailSender> senderProvider, AppProperties props,
                       RestClient.Builder restClientBuilder, @Value("${spring.mail.host:}") String mailHost) {
        this.senderProvider = senderProvider;
        this.props = props;
        String apiKey = props.mail().brevoApiKey();
        this.brevo = apiKey == null || apiKey.isBlank() ? null
                : new BrevoEmailSender(restClientBuilder.clone().requestFactory(timeouts()),
                        props.mail().brevoApiUrl(), apiKey.trim());
        this.smtpConfigured = mailHost != null && !mailHost.isBlank();
        if (brevo != null) {
            log.info("Sending email through the Brevo API as {}", props.mail().from());
        } else if (smtpConfigured) {
            log.info("Sending email through SMTP host {}", mailHost);
        } else {
            log.warn("Neither BREVO_API_KEY nor MAIL_HOST is set: emails will be written to the log instead of being sent");
        }
    }

    /** Small JSON bodies are buffered so they're sent with a Content-Length header. */
    private static ClientHttpRequestFactory timeouts() {
        SimpleClientHttpRequestFactory factory = new SimpleClientHttpRequestFactory();
        factory.setConnectTimeout(10_000);
        factory.setReadTimeout(15_000);
        return new BufferingClientHttpRequestFactory(factory);
    }

    @Async
    public void sendVerification(String to, String firstName, String token) {
        String link = props.frontendUrl() + "/verify-email?token=" + token;
        send(to, "Confirm your email address",
                "Hi " + firstName + ",",
                "Thanks for signing up as a promoter. Please confirm your email address by clicking the button below. "
                        + "The link is valid for " + props.verification().ttlHours() + " hours.",
                "Verify my email", link,
                "After verifying, an admin will review your request. We'll email you once you're approved.");
    }

    @Async
    public void sendApproved(String to, String firstName) {
        send(to, "You're approved! You can now sign in",
                "Great news, " + firstName + "!",
                "Your promoter account has been approved by an admin. You can now sign in and start adding the "
                        + "supporters you've talked to.",
                "Sign in", props.frontendUrl() + "/login",
                "Thank you for being part of the team.");
    }

    @Async
    public void sendRejected(String to, String firstName) {
        send(to, "Update on your promoter account",
                "Hi " + firstName + ",",
                "Your request for access to the promoter platform was not approved. If you think this is a mistake, "
                        + "please contact the campaign team.",
                null, null, null);
    }

    private void send(String to, String subject, String greeting, String body,
                      String buttonText, String buttonUrl, String footer) {
        if (brevo == null && !smtpConfigured) {
            log.info("[mail disabled] to={} subject='{}' link={}", to, subject, buttonUrl);
            return;
        }
        String text = greeting + "\n\n" + body + (buttonUrl != null ? "\n\n" + buttonText + ": " + buttonUrl : "")
                + (footer != null ? "\n\n" + footer : "");
        String html = html(greeting, body, buttonText, buttonUrl, footer);
        try {
            if (brevo != null) {
                brevo.send(props.mail().from(), props.mail().fromName(), to, subject, text, html);
            } else {
                JavaMailSender sender = senderProvider.getObject();
                MimeMessage message = sender.createMimeMessage();
                MimeMessageHelper helper = new MimeMessageHelper(message, false, StandardCharsets.UTF_8.name());
                helper.setFrom(props.mail().from(), props.mail().fromName());
                helper.setTo(to);
                helper.setSubject(subject);
                helper.setText(text, html);
                sender.send(message);
            }
            log.info("Sent '{}' email to {}", subject, to);
        } catch (Exception e) {
            log.error("Failed to send '{}' email to {}", subject, to, e);
        }
    }

    private static String html(String greeting, String body, String buttonText, String buttonUrl, String footer) {
        String button = buttonUrl == null ? "" :
                "<p style=\"margin:28px 0\"><a href=\"" + HtmlUtils.htmlEscape(buttonUrl) + "\" "
                        + "style=\"background:#1479b0;color:#fff;padding:12px 22px;border-radius:10px;"
                        + "text-decoration:none;font-weight:600;display:inline-block\">"
                        + HtmlUtils.htmlEscape(buttonText) + "</a></p>"
                        + "<p style=\"font-size:12px;color:#6b7280\">Or paste this link in your browser:<br>"
                        + HtmlUtils.htmlEscape(buttonUrl) + "</p>";
        return "<div style=\"font-family:-apple-system,Segoe UI,Roboto,sans-serif;background:#f4f8fb;padding:32px\">"
                + "<div style=\"max-width:520px;margin:auto;background:#fff;border-radius:16px;padding:32px;"
                + "color:#0a0a0a;line-height:1.6;border-top:5px solid #56bae9\">"
                + "<p style=\"margin:0 0 20px;font-weight:700;color:#3f5761;letter-spacing:.2px\">Engineering Tarbawi</p>"
                + "<h2 style=\"margin-top:0\">" + HtmlUtils.htmlEscape(greeting) + "</h2>"
                + "<p>" + HtmlUtils.htmlEscape(body) + "</p>" + button
                + (footer != null ? "<p style=\"color:#4b5563\">" + HtmlUtils.htmlEscape(footer) + "</p>" : "")
                + "</div></div>";
    }
}
