package com.wallet.gpayminor.service;

import com.wallet.gpayminor.model.EmailLog;
import com.wallet.gpayminor.model.User;
import com.wallet.gpayminor.model.Transaction;
import com.wallet.gpayminor.repository.EmailLogRepository;
import jakarta.mail.MessagingException;
import jakarta.mail.internet.MimeMessage;
import lombok.RequiredArgsConstructor;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.mail.javamail.JavaMailSender;
import org.springframework.mail.javamail.MimeMessageHelper;
import org.springframework.stereotype.Service;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;

import java.io.UnsupportedEncodingException;
import java.time.LocalDateTime;
import java.time.format.DateTimeFormatter;

@Service
@RequiredArgsConstructor
public class EmailService {

    private static final Logger logger = LoggerFactory.getLogger(EmailService.class);

    private final JavaMailSender mailSender;
    private final EmailLogRepository emailLogRepository;

    @Value("${spring.mail.from}")
    private String from;

    // ✅ ENHANCED: Generic method with detailed logging and exception handling
    /**
     * Sends an email with subject and HTML/text content
     *
     * @param to      recipient email
     * @param subject email subject
     * @param body    email body (HTML supported)
     */
    public void sendEmail(String to, String subject, String body) {
        System.out.println("📧 [EmailService] STARTING email send to: " + to);
        System.out.println("📧 [EmailService] Subject: " + subject);

        EmailLog log = new EmailLog();
        log.setToEmail(to);
        log.setSubject(subject);
        log.setBody(body);
        log.setSentAt(LocalDateTime.now());

        try {
            System.out.println("📧 [EmailService] Creating MIME message...");
            MimeMessage message = mailSender.createMimeMessage();
            MimeMessageHelper helper = new MimeMessageHelper(message, true, "UTF-8");

            helper.setTo(to);
            helper.setSubject(subject);
            helper.setText(body, true); // HTML support

            // ✅ FIXED Line 52 - Handle UnsupportedEncodingException
            try {
                helper.setFrom(from, "GPay Minor - Family Wallet");
                System.out.println("📧 [EmailService] From address set with name: " + from);
            } catch (UnsupportedEncodingException e) {
                helper.setFrom(from);
                System.out.println("⚠️ [EmailService] Sender name encoding issue, using email only: " + from);
                logger.warn("⚠️ Sender name encoding issue, using email only");
            }

            System.out.println("📧 [EmailService] Sending email via JavaMailSender...");
            mailSender.send(message);

            log.setSuccess(true);
            log.setErrorMessage(null);
            System.out.println("✅ [EmailService] Email SUCCESSFULLY sent to: " + to);
            logger.info("✅ Email successfully sent to: {}", to);

        } catch (MessagingException e) {
            log.setSuccess(false);
            log.setErrorMessage(e.getMessage());
            System.err.println("❌ [EmailService] FAILED to send email to " + to + ": " + e.getMessage());
            logger.error("❌ Failed to send email to {}: {}", to, e.getMessage(), e);
            // Don't throw exception - we still want to log the attempt
        } catch (Exception e) {
            log.setSuccess(false);
            log.setErrorMessage("Unexpected error: " + e.getMessage());
            System.err.println("❌ [EmailService] UNEXPECTED error sending email to " + to + ": " + e.getMessage());
            logger.error("❌ Unexpected error sending email to {}: {}", to, e.getMessage(), e);
        }

        // ✅ CRITICAL: Always attempt to save log, regardless of email success/failure
        try {
            System.out.println("📊 [EmailService] Attempting to save email log to database...");
            EmailLog savedLog = emailLogRepository.save(log);
            System.out.println("✅ [EmailService] EMAIL LOG SAVED SUCCESSFULLY with ID: " + savedLog.getId());
            System.out.println("📊 [EmailService] Log details - Success: " + savedLog.isSuccess() +
                    ", To: " + savedLog.getToEmail() + ", Subject: " + savedLog.getSubject());
        } catch (Exception e) {
            System.err.println("❌ [EmailService] CRITICAL ERROR - FAILED TO SAVE EMAIL LOG: " + e.getMessage());
            System.err.println("❌ [EmailService] Email Log Details - To: " + to + ", Subject: " + subject);
            e.printStackTrace();
        }

        System.out.println("📧 [EmailService] Email processing COMPLETED for: " + to);
    }

    // ✅ NEW: Professional Child Spend Alert for Parents
    public void sendChildSpendAlert(User parent, User child, Transaction transaction) {
        String subject = String.format("🚨 Child Spending Alert - %s spent ₹%.2f", child.getName(), transaction.getAmount());
        String htmlContent = buildChildSpendAlertHtml(parent, child, transaction);

        sendEmailWithLogging(parent.getEmail(), subject, htmlContent, "Child Spend Alert");
    }

    // ✅ NEW: Money Request Alert for Parents
    public void sendMoneyRequestAlert(User parent, User child, double amount, String description) {
        String subject = String.format("💸 Money Request - %s requests ₹%.2f", child.getName(), amount);
        String htmlContent = buildMoneyRequestHtml(parent, child, amount, description);

        sendEmailWithLogging(parent.getEmail(), subject, htmlContent, "Money Request Alert");
    }

    // ✅ NEW: Transaction Notification (for both parents and children)
    public void sendTransactionNotification(User user, Transaction transaction) {
        String subject = String.format("💰 Transaction Alert - ₹%.2f %s",
                transaction.getAmount(),
                transaction.getType().name().toLowerCase());
        String htmlContent = buildTransactionNotificationHtml(user, transaction);

        sendEmailWithLogging(user.getEmail(), subject, htmlContent, "Transaction Notification");
    }

    // ✅ NEW: Approval Result Notification for Children
    public void sendApprovalResultNotification(User child, User parent, double amount, boolean approved, String description) {
        String subject = String.format("%s Spending Request %s",
                approved ? "✅" : "❌",
                approved ? "Approved" : "Rejected");
        String htmlContent = buildApprovalResultHtml(child, parent, amount, approved, description);

        sendEmailWithLogging(child.getEmail(), subject, htmlContent, "Approval Result");
    }

    // ✅ NEW: Welcome Email for New Users
    public void sendWelcomeEmail(User user, String tempPassword) {
        String subject = "🎉 Welcome to GPay Minor - Your Family Wallet";
        String htmlContent = buildWelcomeEmailHtml(user, tempPassword);

        sendEmailWithLogging(user.getEmail(), subject, htmlContent, "Welcome Email");
    }

    // ✅ ENHANCED: Helper method with detailed logging and exception handling
    private void sendEmailWithLogging(String to, String subject, String body, String emailType) {
        System.out.println("📧 [EmailService] STARTING " + emailType + " email send to: " + to);

        EmailLog log = new EmailLog();
        log.setToEmail(to);
        log.setSubject(subject);
        log.setBody(body);
        log.setSentAt(LocalDateTime.now());

        try {
            System.out.println("📧 [EmailService] Creating MIME message for " + emailType + "...");
            MimeMessage message = mailSender.createMimeMessage();
            MimeMessageHelper helper = new MimeMessageHelper(message, true, "UTF-8");

            helper.setTo(to);
            helper.setSubject(subject);
            helper.setText(body, true);

            // ✅ FIXED Line 107 - Handle UnsupportedEncodingException
            try {
                helper.setFrom(from, "GPay Minor - Family Wallet");
                System.out.println("📧 [EmailService] From address set for " + emailType + ": " + from);
            } catch (UnsupportedEncodingException e) {
                helper.setFrom(from);
                System.out.println("⚠️ [EmailService] Sender name encoding issue for " + emailType + ", using email only");
                logger.warn("⚠️ Sender name encoding issue, using email only");
            }

            System.out.println("📧 [EmailService] Sending " + emailType + " email via JavaMailSender...");
            mailSender.send(message);

            log.setSuccess(true);
            log.setErrorMessage(null);
            System.out.println("✅ [EmailService] " + emailType + " email SUCCESSFULLY sent to: " + to);
            logger.info("✅ {} email sent successfully to: {}", emailType, to);

        } catch (MessagingException e) {
            log.setSuccess(false);
            log.setErrorMessage(e.getMessage());
            System.err.println("❌ [EmailService] FAILED to send " + emailType + " email to " + to + ": " + e.getMessage());
            logger.error("❌ Failed to send {} email to {}: {}", emailType, to, e.getMessage(), e);
        } catch (Exception e) {
            log.setSuccess(false);
            log.setErrorMessage("Unexpected error: " + e.getMessage());
            System.err.println("❌ [EmailService] UNEXPECTED error sending " + emailType + " email to " + to + ": " + e.getMessage());
            logger.error("❌ Unexpected error sending {} email to {}: {}", emailType, to, e.getMessage(), e);
        }

        // ✅ CRITICAL: Always attempt to save log
        try {
            System.out.println("📊 [EmailService] Attempting to save " + emailType + " email log to database...");
            EmailLog savedLog = emailLogRepository.save(log);
            System.out.println("✅ [EmailService] " + emailType + " EMAIL LOG SAVED SUCCESSFULLY with ID: " + savedLog.getId());
        } catch (Exception e) {
            System.err.println("❌ [EmailService] CRITICAL ERROR - FAILED TO SAVE " + emailType + " EMAIL LOG: " + e.getMessage());
            e.printStackTrace();
        }

        System.out.println("📧 [EmailService] " + emailType + " email processing COMPLETED for: " + to);
    }

    // ✅ CORRECTED: Child Spend Alert HTML Template (NO FRONTEND URLs)
    private String buildChildSpendAlertHtml(User parent, User child, Transaction transaction) {
        String timestamp = transaction.getTimestamp().format(DateTimeFormatter.ofPattern("MMM dd, yyyy 'at' hh:mm a"));

        return String.format("""
            <!DOCTYPE html>
            <html>
            <head>
                <meta charset="UTF-8">
                <meta name="viewport" content="width=device-width, initial-scale=1.0">
                <title>Child Spending Alert</title>
            </head>
            <body style="font-family: 'Segoe UI', Tahoma, Geneva, Verdana, sans-serif; margin: 0; padding: 0; background-color: #f5f5f5;">
                <div style="max-width: 600px; margin: 20px auto; background-color: white; border-radius: 10px; overflow: hidden; box-shadow: 0 4px 15px rgba(0,0,0,0.1);">
                    
                    <!-- Header -->
                    <div style="background: linear-gradient(135deg, #ff6b6b 0%%, #ee5a24 100%%); padding: 25px; text-align: center;">
                        <h1 style="color: white; margin: 0; font-size: 24px;">🚨 Child Spending Alert</h1>
                        <p style="color: rgba(255,255,255,0.9); margin: 5px 0 0 0; font-size: 14px;">GPay Minor Family Wallet</p>
                    </div>
                    
                    <!-- Content -->
                    <div style="padding: 30px;">
                        <h2 style="color: #333; margin: 0 0 20px 0; font-size: 20px;">Hi %s,</h2>
                        
                        <p style="color: #666; font-size: 16px; line-height: 1.6; margin: 0 0 25px 0;">
                            Your child <strong style="color: #333;">%s</strong> has made a purchase from their wallet.
                        </p>
                        
                        <!-- Transaction Details Card -->
                        <div style="background: #f8f9fa; border-radius: 8px; padding: 20px; margin: 20px 0; border-left: 4px solid #ff6b6b;">
                            <h3 style="color: #333; margin: 0 0 15px 0; font-size: 18px;">💳 Transaction Details</h3>
                            
                            <div style="margin-bottom: 12px;">
                                <span style="color: #666; font-weight: 600;">Amount Spent:</span>
                                <span style="color: #ff6b6b; font-weight: bold; font-size: 18px; margin-left: 10px;">- ₹%.2f</span>
                            </div>
                            
                            <div style="margin-bottom: 12px;">
                                <span style="color: #666; font-weight: 600;">Description:</span>
                                <span style="color: #333; margin-left: 10px;">%s</span>
                            </div>
                            
                            <div style="margin-bottom: 12px;">
                                <span style="color: #666; font-weight: 600;">Date & Time:</span>
                                <span style="color: #333; margin-left: 10px;">%s</span>
                            </div>
                            
                            <div>
                                <span style="color: #666; font-weight: 600;">Child's Remaining Balance:</span>
                                <span style="color: #28a745; font-weight: bold; margin-left: 10px;">₹%.2f</span>
                            </div>
                        </div>
                        
                        <!-- Information Box -->
                        <div style="background: #e3f2fd; border-radius: 8px; padding: 20px; margin: 25px 0; text-align: center; border-left: 4px solid #2196f3;">
                            <h4 style="color: #1976d2; margin: 0 0 10px 0; font-size: 16px;">📱 Next Steps</h4>
                            <p style="color: #555; font-size: 14px; margin: 0; line-height: 1.5;">
                                Log into your <strong>GPay Minor parent dashboard</strong> to:
                                <br>• Review all transactions and spending patterns
                                <br>• Set or adjust spending limits for your child
                                <br>• Transfer additional funds if needed
                            </p>
                        </div>
                        
                        <hr style="border: none; border-top: 1px solid #eee; margin: 25px 0;">
                        
                        <p style="color: #666; font-size: 14px; line-height: 1.6; margin: 0;">
                            This is an automated notification to keep you informed about your child's spending activities. 
                            You will receive alerts for all transactions to help monitor their financial activities.
                        </p>
                        
                        <p style="color: #333; font-size: 14px; margin: 20px 0 0 0;">
                            Best regards,<br>
                            <strong>The GPay Minor Team</strong>
                        </p>
                    </div>
                    
                    <!-- Footer -->
                    <div style="background: #2c3e50; color: white; padding: 20px; text-align: center;">
                        <p style="margin: 0; font-size: 14px; opacity: 0.9;">
                            💰 GPay Minor - Secure Family Financial Management
                        </p>
                        <p style="margin: 10px 0 0 0; font-size: 12px; opacity: 0.7;">
                            Built with Spring Boot & React | © 2025 GPay Minor
                        </p>
                    </div>
                </div>
            </body>
            </html>
            """,
                parent.getName(),                    // Hi %s
                child.getName(),                     // child name
                transaction.getAmount(),             // amount spent
                transaction.getDescription().isEmpty() ? "No description provided" : transaction.getDescription(), // description
                timestamp,                           // date & time
                child.getBalance()                   // remaining balance
        );
    }

    // ✅ CORRECTED: Money Request Alert HTML Template (NO FRONTEND URLs)
    private String buildMoneyRequestHtml(User parent, User child, double amount, String description) {
        return String.format("""
            <!DOCTYPE html>
            <html>
            <head>
                <meta charset="UTF-8">
                <meta name="viewport" content="width=device-width, initial-scale=1.0">
                <title>Money Request</title>
            </head>
            <body style="font-family: 'Segoe UI', Tahoma, Geneva, Verdana, sans-serif; margin: 0; padding: 0; background-color: #f5f5f5;">
                <div style="max-width: 600px; margin: 20px auto; background-color: white; border-radius: 10px; overflow: hidden; box-shadow: 0 4px 15px rgba(0,0,0,0.1);">
                    
                    <!-- Header -->
                    <div style="background: linear-gradient(135deg, #ffc107 0%%, #e0a800 100%%); padding: 25px; text-align: center;">
                        <h1 style="color: #212529; margin: 0; font-size: 24px;">💸 Money Request</h1>
                        <p style="color: rgba(33,37,41,0.8); margin: 5px 0 0 0; font-size: 14px;">GPay Minor Family Wallet</p>
                    </div>
                    
                    <!-- Content -->
                    <div style="padding: 30px;">
                        <h2 style="color: #333; margin: 0 0 20px 0; font-size: 20px;">Hi %s,</h2>
                        
                        <p style="color: #666; font-size: 16px; line-height: 1.6; margin: 0 0 25px 0;">
                            <strong style="color: #333;">%s</strong> has requested money from your wallet and is waiting for your approval.
                        </p>
                        
                        <!-- Request Details Card -->
                        <div style="background: #fff3cd; border-radius: 8px; padding: 20px; margin: 20px 0; border-left: 4px solid #ffc107;">
                            <h3 style="color: #333; margin: 0 0 15px 0; font-size: 18px;">💰 Request Details</h3>
                            
                            <div style="margin-bottom: 12px;">
                                <span style="color: #666; font-weight: 600;">Amount Requested:</span>
                                <span style="color: #e0a800; font-weight: bold; font-size: 18px; margin-left: 10px;">₹%.2f</span>
                            </div>
                            
                            <div>
                                <span style="color: #666; font-weight: 600;">Purpose:</span>
                                <span style="color: #333; margin-left: 10px;">%s</span>
                            </div>
                        </div>
                        
                        <!-- Information Box -->
                        <div style="background: #fff3cd; border-radius: 8px; padding: 20px; margin: 25px 0; text-align: center; border-left: 4px solid #ffc107;">
                            <h4 style="color: #b8860b; margin: 0 0 10px 0; font-size: 16px;">⏳ Action Required</h4>
                            <p style="color: #555; font-size: 14px; margin: 0; line-height: 1.5;">
                                This request is pending your approval. Please log into your 
                                <strong>GPay Minor parent dashboard</strong> to:
                                <br>• Review the request details
                                <br>• Approve or reject the money request
                                <br>• Add comments if needed
                            </p>
                        </div>
                        
                        <hr style="border: none; border-top: 1px solid #eee; margin: 25px 0;">
                        
                        <p style="color: #666; font-size: 14px; line-height: 1.6; margin: 0;">
                            You will receive another notification once you take action on this request. 
                            Your child will be notified of your decision automatically.
                        </p>
                        
                        <p style="color: #333; font-size: 14px; margin: 20px 0 0 0;">
                            Best regards,<br>
                            <strong>The GPay Minor Team</strong>
                        </p>
                    </div>
                    
                    <!-- Footer -->
                    <div style="background: #2c3e50; color: white; padding: 20px; text-align: center;">
                        <p style="margin: 0; font-size: 14px; opacity: 0.9;">
                            💰 GPay Minor - Secure Family Financial Management
                        </p>
                    </div>
                </div>
            </body>
            </html>
            """,
                parent.getName(),     // Hi %s
                child.getName(),      // child name
                amount,               // amount requested
                description.isEmpty() ? "No specific purpose mentioned" : description // purpose
        );
    }

    // ✅ Transaction Notification HTML Template
    private String buildTransactionNotificationHtml(User user, Transaction transaction) {
        String timestamp = transaction.getTimestamp().format(DateTimeFormatter.ofPattern("MMM dd, yyyy 'at' hh:mm a"));
        String transactionType = transaction.getType().name();
        String color = transactionType.equals("CREDIT") ? "#28a745" : "#ff6b6b";
        String symbol = transactionType.equals("CREDIT") ? "+" : "-";

        return String.format("""
            <!DOCTYPE html>
            <html>
            <head>
                <meta charset="UTF-8">
                <meta name="viewport" content="width=device-width, initial-scale=1.0">
                <title>Transaction Notification</title>
            </head>
            <body style="font-family: 'Segoe UI', Tahoma, Geneva, Verdana, sans-serif; margin: 0; padding: 0; background-color: #f5f5f5;">
                <div style="max-width: 600px; margin: 20px auto; background-color: white; border-radius: 10px; overflow: hidden; box-shadow: 0 4px 15px rgba(0,0,0,0.1);">
                    
                    <!-- Header -->
                    <div style="background: linear-gradient(135deg, %s 0%%, %s 100%%); padding: 25px; text-align: center;">
                        <h1 style="color: white; margin: 0; font-size: 24px;">💰 Transaction Alert</h1>
                        <p style="color: rgba(255,255,255,0.9); margin: 5px 0 0 0; font-size: 14px;">GPay Minor Family Wallet</p>
                    </div>
                    
                    <!-- Content -->
                    <div style="padding: 30px;">
                        <h2 style="color: #333; margin: 0 0 20px 0; font-size: 20px;">Hi %s,</h2>
                        
                        <p style="color: #666; font-size: 16px; line-height: 1.6; margin: 0 0 25px 0;">
                            A transaction has been processed on your GPay Minor account.
                        </p>
                        
                        <!-- Transaction Details Card -->
                        <div style="background: #f8f9fa; border-radius: 8px; padding: 20px; margin: 20px 0; border-left: 4px solid %s;">
                            <h3 style="color: #333; margin: 0 0 15px 0; font-size: 18px;">📊 Transaction Summary</h3>
                            
                            <div style="margin-bottom: 12px;">
                                <span style="color: #666; font-weight: 600;">Amount:</span>
                                <span style="color: %s; font-weight: bold; font-size: 18px; margin-left: 10px;">%s ₹%.2f</span>
                            </div>
                            
                            <div style="margin-bottom: 12px;">
                                <span style="color: #666; font-weight: 600;">Type:</span>
                                <span style="color: #333; margin-left: 10px;">%s</span>
                            </div>
                            
                            <div style="margin-bottom: 12px;">
                                <span style="color: #666; font-weight: 600;">Description:</span>
                                <span style="color: #333; margin-left: 10px;">%s</span>
                            </div>
                            
                            <div style="margin-bottom: 12px;">
                                <span style="color: #666; font-weight: 600;">Date & Time:</span>
                                <span style="color: #333; margin-left: 10px;">%s</span>
                            </div>
                            
                            <div>
                                <span style="color: #666; font-weight: 600;">Current Balance:</span>
                                <span style="color: #28a745; font-weight: bold; margin-left: 10px;">₹%.2f</span>
                            </div>
                        </div>
                        
                        <p style="color: #333; font-size: 14px; margin: 20px 0 0 0;">
                            Best regards,<br>
                            <strong>The GPay Minor Team</strong>
                        </p>
                    </div>
                    
                    <!-- Footer -->
                    <div style="background: #2c3e50; color: white; padding: 20px; text-align: center;">
                        <p style="margin: 0; font-size: 14px; opacity: 0.9;">
                            💰 GPay Minor - Secure Family Financial Management
                        </p>
                    </div>
                </div>
            </body>
            </html>
            """,
                color, color,                // header gradient colors
                user.getName(),              // Hi %s
                color,                       // border color
                color,                       // amount color
                symbol,                      // + or -
                transaction.getAmount(),     // amount
                transactionType,             // CREDIT/DEBIT
                transaction.getDescription().isEmpty() ? "No description provided" : transaction.getDescription(), // description
                timestamp,                   // date & time
                user.getBalance()            // current balance
        );
    }

    // ✅ Approval Result HTML Template
    private String buildApprovalResultHtml(User child, User parent, double amount, boolean approved, String description) {
        String statusColor = approved ? "#28a745" : "#dc3545";
        String statusText = approved ? "Approved" : "Rejected";
        String statusIcon = approved ? "✅" : "❌";

        return String.format("""
            <!DOCTYPE html>
            <html>
            <head>
                <meta charset="UTF-8">
                <meta name="viewport" content="width=device-width, initial-scale=1.0">
                <title>Spending Request %s</title>
            </head>
            <body style="font-family: 'Segoe UI', Tahoma, Geneva, Verdana, sans-serif; margin: 0; padding: 0; background-color: #f5f5f5;">
                <div style="max-width: 600px; margin: 20px auto; background-color: white; border-radius: 10px; overflow: hidden; box-shadow: 0 4px 15px rgba(0,0,0,0.1);">
                    
                    <!-- Header -->
                    <div style="background: linear-gradient(135deg, %s 0%%, %s 100%%); padding: 25px; text-align: center;">
                        <h1 style="color: white; margin: 0; font-size: 24px;">%s Spending Request %s</h1>
                        <p style="color: rgba(255,255,255,0.9); margin: 5px 0 0 0; font-size: 14px;">GPay Minor Family Wallet</p>
                    </div>
                    
                    <!-- Content -->
                    <div style="padding: 30px;">
                        <h2 style="color: #333; margin: 0 0 20px 0; font-size: 20px;">Hi %s,</h2>
                        
                        <p style="color: #666; font-size: 16px; line-height: 1.6; margin: 0 0 25px 0;">
                            Your spending request has been <strong style="color: %s;">%s</strong> by %s.
                        </p>
                        
                        <!-- Request Details Card -->
                        <div style="background: #f8f9fa; border-radius: 8px; padding: 20px; margin: 20px 0; border-left: 4px solid %s;">
                            <h3 style="color: #333; margin: 0 0 15px 0; font-size: 18px;">💰 Request Details</h3>
                            
                            <div style="margin-bottom: 12px;">
                                <span style="color: #666; font-weight: 600;">Amount:</span>
                                <span style="color: #333; font-weight: bold; margin-left: 10px;">₹%.2f</span>
                            </div>
                            
                            <div style="margin-bottom: 12px;">
                                <span style="color: #666; font-weight: 600;">Description:</span>
                                <span style="color: #333; margin-left: 10px;">%s</span>
                            </div>
                            
                            <div>
                                <span style="color: #666; font-weight: 600;">Status:</span>
                                <span style="color: %s; font-weight: bold; margin-left: 10px;">%s %s</span>
                            </div>
                        </div>
                        
                        <p style="color: #333; font-size: 14px; margin: 20px 0 0 0;">
                            Best regards,<br>
                            <strong>The GPay Minor Team</strong>
                        </p>
                    </div>
                    
                    <!-- Footer -->
                    <div style="background: #2c3e50; color: white; padding: 20px; text-align: center;">
                        <p style="margin: 0; font-size: 14px; opacity: 0.9;">
                            💰 GPay Minor - Secure Family Financial Management
                        </p>
                    </div>
                </div>
            </body>
            </html>
            """,
                statusText,                  // title
                statusColor, statusColor,    // header gradient colors
                statusIcon, statusText,      // header text
                child.getName(),             // Hi %s
                statusColor, statusText,     // status color and text
                parent.getName(),            // parent name
                statusColor,                 // border color
                amount,                      // amount
                description.isEmpty() ? "No description provided" : description, // description
                statusColor, statusIcon, statusText // final status
        );
    }

    // ✅ Welcome Email HTML Template
    private String buildWelcomeEmailHtml(User user, String tempPassword) {
        return String.format("""
            <!DOCTYPE html>
            <html>
            <head>
                <meta charset="UTF-8">
                <meta name="viewport" content="width=device-width, initial-scale=1.0">
                <title>Welcome to GPay Minor</title>
            </head>
            <body style="font-family: 'Segoe UI', Tahoma, Geneva, Verdana, sans-serif; margin: 0; padding: 0; background-color: #f5f5f5;">
                <div style="max-width: 600px; margin: 20px auto; background-color: white; border-radius: 10px; overflow: hidden; box-shadow: 0 4px 15px rgba(0,0,0,0.1);">
                    
                    <!-- Header -->
                    <div style="background: linear-gradient(135deg, #667eea 0%%, #764ba2 100%%); padding: 25px; text-align: center;">
                        <h1 style="color: white; margin: 0; font-size: 24px;">🎉 Welcome to GPay Minor</h1>
                        <p style="color: rgba(255,255,255,0.9); margin: 5px 0 0 0; font-size: 14px;">Your Family Wallet Journey Starts Here</p>
                    </div>
                    
                    <!-- Content -->
                    <div style="padding: 30px;">
                        <h2 style="color: #333; margin: 0 0 20px 0; font-size: 20px;">Hi %s,</h2>
                        
                        <p style="color: #666; font-size: 16px; line-height: 1.6; margin: 0 0 25px 0;">
                            Welcome to <strong>GPay Minor</strong> - your secure family wallet system! Your account has been created successfully.
                        </p>
                        
                        <!-- Account Details Card -->
                        <div style="background: #f8f9fa; border-radius: 8px; padding: 20px; margin: 20px 0; border-left: 4px solid #667eea;">
                            <h3 style="color: #333; margin: 0 0 15px 0; font-size: 18px;">🔐 Your Account Details</h3>
                            
                            <div style="margin-bottom: 12px;">
                                <span style="color: #666; font-weight: 600;">Username:</span>
                                <span style="color: #333; font-weight: bold; margin-left: 10px;">%s</span>
                            </div>
                            
                            <div style="margin-bottom: 12px;">
                                <span style="color: #666; font-weight: 600;">Role:</span>
                                <span style="color: #333; margin-left: 10px;">%s</span>
                            </div>
                            
                            <div style="margin-bottom: 12px;">
                                <span style="color: #666; font-weight: 600;">Email:</span>
                                <span style="color: #333; margin-left: 10px;">%s</span>
                            </div>
                            
                            <div>
                                <span style="color: #666; font-weight: 600;">Temporary Password:</span>
                                <span style="color: #dc3545; font-weight: bold; margin-left: 10px;">%s</span>
                            </div>
                        </div>
                        
                        <!-- Security Notice -->
                        <div style="background: #fff3cd; border-radius: 8px; padding: 20px; margin: 25px 0; border-left: 4px solid #ffc107;">
                            <h4 style="color: #856404; margin: 0 0 10px 0; font-size: 16px;">🔒 Important Security Notice</h4>
                            <p style="color: #856404; font-size: 14px; margin: 0;">
                                Please log in using your temporary password and change it immediately for security reasons.
                                Keep your login credentials secure and never share them with anyone.
                            </p>
                        </div>
                        
                        <hr style="border: none; border-top: 1px solid #eee; margin: 25px 0;">
                        
                        <p style="color: #666; font-size: 14px; line-height: 1.6; margin: 0;">
                            Start managing your family finances securely today! Log into your account to explore all the features.
                        </p>
                        
                        <p style="color: #333; font-size: 14px; margin: 20px 0 0 0;">
                            Best regards,<br>
                            <strong>The GPay Minor Team</strong>
                        </p>
                    </div>
                    
                    <!-- Footer -->
                    <div style="background: #2c3e50; color: white; padding: 20px; text-align: center;">
                        <p style="margin: 0; font-size: 14px; opacity: 0.9;">
                            💰 GPay Minor - Secure Family Financial Management
                        </p>
                    </div>
                </div>
            </body>
            </html>
            """,
                user.getName(),              // Hi %s
                user.getUsername(),          // username
                user.getRole().name(),       // role
                user.getEmail(),             // email
                tempPassword                 // temporary password
        );
    }
}
