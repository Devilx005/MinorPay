package com.wallet.gpayminor.controller;

import com.wallet.gpayminor.service.EmailService;
import lombok.RequiredArgsConstructor;
import org.springframework.context.annotation.Profile;
import org.springframework.web.bind.annotation.*;

@RestController
@RequiredArgsConstructor
@RequestMapping("/api/email")
@Profile({"dev", "test"}) // ✅ Only available in development/test environments
public class EmailTestController {

    private final EmailService emailService;

    @GetMapping("/test")
    public String sendTestEmail(@RequestParam String to) {
        String subject = "Test Email from GPay Minor - Development";
        String body = """
            <html>
            <body style="font-family: Arial, sans-serif;">
                <h2 style="color: #4CAF50;">📧 Email Test Successful!</h2>
                <p>This is a test email from your GPay Minor application.</p>
                <div style="background: #f0f0f0; padding: 15px; border-radius: 5px; margin: 20px 0;">
                    <h3>🧪 Test Details:</h3>
                    <ul>
                        <li><strong>Service:</strong> EmailService</li>
                        <li><strong>SMTP:</strong> Gmail</li>
                        <li><strong>Status:</strong> Working ✅</li>
                    </ul>
                </div>
                <p style="color: #666;">GPay Minor Email System - Development Environment</p>
            </body>
            </html>
            """;
        emailService.sendEmail(to, subject, body);
        return "✅ Test email sent to: " + to;
    }
}
