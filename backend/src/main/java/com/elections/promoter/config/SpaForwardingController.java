package com.elections.promoter.config;

import org.springframework.stereotype.Controller;
import org.springframework.web.bind.annotation.GetMapping;

/**
 * When the React build is bundled into the jar (see Dockerfile), client-side routes such as
 * /admin or /register must serve index.html.
 */
@Controller
public class SpaForwardingController {

    @GetMapping({"/", "/login", "/register", "/app", "/app/**", "/admin", "/admin/**"})
    public String forward() {
        return "forward:/index.html";
    }
}
