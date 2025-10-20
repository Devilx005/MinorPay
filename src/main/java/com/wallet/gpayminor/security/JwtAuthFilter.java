package com.wallet.gpayminor.security;

import io.jsonwebtoken.JwtException;
import jakarta.servlet.FilterChain;
import jakarta.servlet.ServletException;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.security.authentication.UsernamePasswordAuthenticationToken;
import org.springframework.security.core.authority.SimpleGrantedAuthority;
import org.springframework.security.core.context.SecurityContextHolder;
import org.springframework.security.web.authentication.WebAuthenticationDetailsSource;
import org.springframework.stereotype.Component;
import org.springframework.web.filter.OncePerRequestFilter;

import java.io.IOException;
import java.util.Collections;

@Component
public class JwtAuthFilter extends OncePerRequestFilter {

    private final JwtService jwtService;
    private final CustomUserDetailsService userDetailsService;

    @Autowired
    public JwtAuthFilter(JwtService jwtService, CustomUserDetailsService userDetailsService) {
        this.jwtService = jwtService;
        this.userDetailsService = userDetailsService;
    }

    @Override
    protected void doFilterInternal(HttpServletRequest request,
                                    HttpServletResponse response,
                                    FilterChain filterChain)
            throws ServletException, IOException {

        String path = request.getServletPath();
        System.out.println("🔐 JwtAuthFilter processing: " + path);

        // ✅ CRITICAL: Debug the Authorization header
        final String authHeader = request.getHeader("Authorization");
        System.out.println("🔑 Authorization header: " +
                (authHeader != null ? authHeader.substring(0, Math.min(50, authHeader.length())) + "..." : "null"));

        if (authHeader == null || !authHeader.startsWith("Bearer ")) {
            System.out.println("❌ No valid Authorization header found - skipping authentication");
            filterChain.doFilter(request, response);
            return;
        }

        final String token = authHeader.substring(7);
        System.out.println("🔍 JWT token extracted, length: " + token.length());

        try {
            String username = jwtService.extractUsername(token);
            String role = jwtService.extractRole(token);

            System.out.println("👤 Extracted username: " + username);
            System.out.println("🎭 Extracted role: " + role);

            if (username != null && SecurityContextHolder.getContext().getAuthentication() == null) {
                System.out.println("🔍 Validating token for user: " + username);

                if (jwtService.isTokenValid(token)) {
                    System.out.println("✅ Token is valid for user: " + username);

                    SimpleGrantedAuthority authority = new SimpleGrantedAuthority("ROLE_" + role);
                    UsernamePasswordAuthenticationToken authToken =
                            new UsernamePasswordAuthenticationToken(username, null, Collections.singletonList(authority));

                    authToken.setDetails(new WebAuthenticationDetailsSource().buildDetails(request));
                    SecurityContextHolder.getContext().setAuthentication(authToken);

                    System.out.println("✅ Successfully authenticated: " + username + " with role: ROLE_" + role);
                } else {
                    System.out.println("❌ Token is invalid for user: " + username);
                }
            } else if (username == null) {
                System.out.println("❌ No username extracted from token");
            } else {
                System.out.println("ℹ️ User already authenticated in SecurityContext");
            }

        } catch (JwtException e) {
            System.out.println("❌ JWT Exception: " + e.getMessage());
            e.printStackTrace();

            // ✅ FIXED: Don't return 401 immediately, let Spring Security handle it
            System.out.println("🔄 Continuing filter chain despite JWT exception");

        } catch (Exception e) {
            System.out.println("❌ Unexpected error processing JWT: " + e.getMessage());
            e.printStackTrace();
        }

        System.out.println("🔄 Continuing filter chain for: " + path);
        filterChain.doFilter(request, response);
    }

    @Override
    protected boolean shouldNotFilter(HttpServletRequest request) throws ServletException {
        String path = request.getServletPath();

        boolean skip = path.startsWith("/api/auth") ||
                path.startsWith("/api/debug") ||
                path.equals("/error") ||
                path.startsWith("/swagger-ui") ||
                path.startsWith("/v3/api-docs") ||
                path.equals("/favicon.ico") ||
                path.startsWith("/actuator") ||
                path.startsWith("/h2-console");

        System.out.println("📛 JWT Filter skip check for: " + path + " → " + skip);
        return skip;
    }
}
