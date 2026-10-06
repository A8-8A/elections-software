package com.elections.promoter.mail;

import org.junit.jupiter.api.Test;
import org.springframework.http.HttpMethod;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.test.web.client.MockRestServiceServer;
import org.springframework.web.client.RestClient;

import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.springframework.test.web.client.match.MockRestRequestMatchers.content;
import static org.springframework.test.web.client.match.MockRestRequestMatchers.header;
import static org.springframework.test.web.client.match.MockRestRequestMatchers.jsonPath;
import static org.springframework.test.web.client.match.MockRestRequestMatchers.method;
import static org.springframework.test.web.client.match.MockRestRequestMatchers.requestTo;
import static org.springframework.test.web.client.response.MockRestResponseCreators.withStatus;
import static org.springframework.test.web.client.response.MockRestResponseCreators.withSuccess;

class BrevoEmailSenderTest {

    @Test
    void postsTransactionalEmail() {
        RestClient.Builder builder = RestClient.builder();
        MockRestServiceServer server = MockRestServiceServer.bindTo(builder).build();
        BrevoEmailSender sender = new BrevoEmailSender(builder, "https://api.brevo.test/v3", "xkeysib-test");
        server.expect(requestTo("https://api.brevo.test/v3/smtp/email"))
                .andExpect(method(HttpMethod.POST))
                .andExpect(header("api-key", "xkeysib-test"))
                .andExpect(content().contentTypeCompatibleWith(MediaType.APPLICATION_JSON))
                .andExpect(jsonPath("$.sender.email").value("team@example.com"))
                .andExpect(jsonPath("$.sender.name").value("Engineering Tarbawi"))
                .andExpect(jsonPath("$.to[0].email").value("user@example.com"))
                .andExpect(jsonPath("$.subject").value("Hello"))
                .andExpect(jsonPath("$.htmlContent").value("<p>hi</p>"))
                .andExpect(jsonPath("$.textContent").value("hi"))
                .andRespond(withSuccess("{\"messageId\":\"<1@smtp-relay.mailin.fr>\"}", MediaType.APPLICATION_JSON));

        sender.send("team@example.com", "Engineering Tarbawi", "user@example.com", "Hello", "hi", "<p>hi</p>");
        server.verify();
    }

    @Test
    void surfacesBrevoErrors() {
        RestClient.Builder builder = RestClient.builder();
        MockRestServiceServer server = MockRestServiceServer.bindTo(builder).build();
        BrevoEmailSender sender = new BrevoEmailSender(builder, "https://api.brevo.test/v3", "bad");
        server.expect(requestTo("https://api.brevo.test/v3/smtp/email"))
                .andRespond(withStatus(HttpStatus.UNAUTHORIZED).contentType(MediaType.APPLICATION_JSON)
                        .body("{\"code\":\"unauthorized\",\"message\":\"Key not found\"}"));

        assertThatThrownBy(() -> sender.send("a@b.c", "n", "d@e.f", "s", "t", "h"))
                .hasMessageContaining("401").hasMessageContaining("Key not found");
    }
}
