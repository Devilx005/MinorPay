package com.wallet.gpayminor.security;

import org.springframework.security.config.Customizer;
import org.springframework.security.config.annotation.web.configurers.AbstractHttpConfigurer;
import com.wallet.gpayminor.repository.UserRepository;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.security.authentication.AuthenticationManager;
import org.springframework.security.authentication.AuthenticationProvider;
import org.springframework.security.authentication.dao.DaoAuthenticationProvider;
import org.springframework.security.config.annotation.authentication.configuration.AuthenticationConfiguration;
import org.springframework.security.config.annotation.method.configuration.EnableMethodSecurity;
import org.springframework.security.config.annotation.web.builders.HttpSecurity;
import org.springframework.security.config.annotation.web.configuration.WebSecurityCustomizer;
import org.springframework.security.config.http.SessionCreationPolicy;
import org.springframework.security.core.userdetails.UserDetailsService;
import org.springframework.security.core.userdetails.UsernameNotFoundException;
import org.springframework.security.crypto.bcrypt.BCryptPasswordEncoder;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.security.web.SecurityFilterChain;
import org.springframework.security.web.authentication.UsernamePasswordAuthenticationFilter;
import org.springframework.security.web.header.writers.StaticHeadersWriter;
import org.springframework.web.cors.CorsConfiguration;
import org.springframework.web.cors.CorsConfigurationSource;
import org.springframework.web.cors.UrlBasedCorsConfigurationSource;
import org.springframework.web.bind.annotation.CrossOrigin;
import java.util.Arrays;
import java.util.List;

@Configuration
@EnableMethodSecurity
public class SecurityConfig {

    private final UserRepository userRepository;
    private final JwtAuthFilter jwtAuthFilter;

    public SecurityConfig(UserRepository userRepository, JwtAuthFilter jwtAuthFilter) {
        this.userRepository = userRepository;
        this.jwtAuthFilter = jwtAuthFilter;
    }

    @Bean
    public SecurityFilterChain securityFilterChain(HttpSecurity http) throws Exception {
        return http
                .csrf(AbstractHttpConfigurer::disable) // ✅ CSRF disabled for mobile/desktop apps
                .cors(Customizer.withDefaults()) // ✅ Enable CORS with custom config
                .authorizeHttpRequests(auth -> auth
                        // ✅ PUBLIC ENDPOINTS
                        .requestMatchers("/api/auth/**").permitAll()
                        .requestMatchers("/api/public/**").permitAll()
                        .requestMatchers("/api/debug/**").permitAll() // Debug endpoints
                        .requestMatchers("/h2-console/**").permitAll() // H2 database console

                        // ✅ ROLE-BASED ENDPOINTS
                        .requestMatchers("/api/parent/**").hasRole("PARENT")
                        .requestMatchers("/api/child/**").hasRole("CHILD")
                        .requestMatchers("/api/admin/**").hasRole("ADMIN")

                        // ✅ TRANSACTION ENDPOINTS (Both roles can access)
                        .requestMatchers("/api/transactions/**").hasAnyRole("PARENT", "CHILD", "ADMIN")

                        // ✅ All other requests require authentication
                        .anyRequest().authenticated()
                )
                .sessionManagement(session -> session
                        .sessionCreationPolicy(SessionCreationPolicy.STATELESS) // ✅ Perfect for mobile/desktop
                )
                .authenticationProvider(authenticationProvider())
                .addFilterBefore(jwtAuthFilter, UsernamePasswordAuthenticationFilter.class)
                // ✅ HEADERS CONFIGURATION (DEVELOPMENT FRIENDLY)
                .headers(headers -> headers
                        // ✅ ALLOW FRAMES FOR H2 CONSOLE (Development)
                        .frameOptions(frameOptions -> frameOptions.sameOrigin())

                        // ✅ BASIC HSTS (Simple Configuration)
                        .httpStrictTransportSecurity(hsts -> hsts
                                .includeSubDomains(false)        // ✅ Simplified for development
                                .maxAgeInSeconds(31536000)       // ✅ 1 year
                        )

                        // ✅ ESSENTIAL SECURITY HEADERS
                        .contentTypeOptions(Customizer.withDefaults())
                        .addHeaderWriter(new StaticHeadersWriter("Referrer-Policy", "strict-origin-when-cross-origin"))
                        .addHeaderWriter(new StaticHeadersWriter("X-Content-Type-Options", "nosniff"))
                )
                .build();
    }

    // ✅ COMPREHENSIVE CORS CONFIGURATION (FLUTTER WINDOWS DESKTOP COMPATIBLE)
    @Bean
    public CorsConfigurationSource corsConfigurationSource() {
        CorsConfiguration config = new CorsConfiguration();

        // ✅ EXPLICIT ALLOWED ORIGINS (COVERS ALL SCENARIOS)
        config.setAllowedOrigins(Arrays.asList(
                // React Frontend
                "http://localhost:3000",
                "http://127.0.0.1:3000",

                // Backend Self-Requests
                "http://localhost:8081",
                "http://127.0.0.1:8081",

                // Flutter Web (Common Ports)
                "http://localhost:8080",
                "http://127.0.0.1:8080",
                "http://localhost:5000",
                "http://127.0.0.1:5000",

                // Flutter Desktop Debug Service (Windows)
                "http://127.0.0.1:51228",
                "http://localhost:51228",

                // Android Emulator
                "http://10.0.2.2:8081",
                "http://10.0.2.2:3000"
        ));

        // ✅ ALSO ADD ORIGIN PATTERNS FOR DYNAMIC PORTS
        config.setAllowedOriginPatterns(Arrays.asList(
                "http://localhost:*",           // Any localhost port
                "http://127.0.0.1:*",          // Any 127.0.0.1 port (Windows Desktop)
                "http://10.0.2.2:*",           // Android emulator any port
                "http://192.168.*.*:*",        // Local network devices
                "http://172.16.*.*:*",         // Docker networks
                "https://localhost:*",         // HTTPS variants
                "https://127.0.0.1:*"          // HTTPS 127.0.0.1
        ));

        // ✅ ALL HTTP METHODS (COMPREHENSIVE)
        config.setAllowedMethods(Arrays.asList(
                "GET", "POST", "PUT", "DELETE", "OPTIONS", "PATCH", "HEAD"
        ));

        // ✅ ALL HEADERS (FLUTTER NEEDS FULL ACCESS)
        config.setAllowedHeaders(Arrays.asList("*"));

        // ✅ CREDENTIALS SUPPORT (ESSENTIAL FOR JWT)
        config.setAllowCredentials(true);

        // ✅ PREFLIGHT CACHE (1 HOUR)
        config.setMaxAge(3600L);

        // ✅ EXPOSE HEADERS (FOR FLUTTER TO READ RESPONSES)
        config.setExposedHeaders(Arrays.asList(
                "Authorization",
                "Content-Type",
                "Content-Length",
                "X-Requested-With",
                "Access-Control-Allow-Origin",
                "Access-Control-Allow-Methods",
                "Access-Control-Allow-Headers"
        ));

        // ✅ APPLY TO ALL ENDPOINTS
        UrlBasedCorsConfigurationSource source = new UrlBasedCorsConfigurationSource();
        source.registerCorsConfiguration("/**", config);
        return source;
    }

    // ✅ USER DETAILS SERVICE (UNCHANGED - WORKING PERFECTLY)
    @Bean
    public UserDetailsService userDetailsService() {
        return username -> {
            var user = userRepository.findByUsername(username)
                    .orElseThrow(() -> new UsernameNotFoundException("User not found"));

            // ✅ ENSURE ROLE HAS PROPER PREFIX
            String role = user.getRole().name();
            if (!role.startsWith("ROLE_")) {
                role = "ROLE_" + role;
            }

            return org.springframework.security.core.userdetails.User.builder()
                    .username(user.getUsername())
                    .password(user.getPassword())
                    .authorities(role)
                    .accountExpired(false)
                    .accountLocked(false)
                    .credentialsExpired(false)
                    .disabled(false)
                    .build();
        };
    }

    @Bean
    public AuthenticationProvider authenticationProvider() {
        DaoAuthenticationProvider authProvider = new DaoAuthenticationProvider();
        authProvider.setUserDetailsService(userDetailsService());
        authProvider.setPasswordEncoder(passwordEncoder());
        return authProvider;
    }

    @Bean
    public AuthenticationManager authenticationManager(AuthenticationConfiguration config) throws Exception {
        return config.getAuthenticationManager();
    }

    @Bean
    public PasswordEncoder passwordEncoder() {
        return new BCryptPasswordEncoder();
    }

    // ✅ WEB SECURITY CUSTOMIZER (STATIC RESOURCES)
    @Bean
    public WebSecurityCustomizer webSecurityCustomizer() {
        return (web) -> web.ignoring()
                .requestMatchers(
                        "/static/**",
                        "/css/**",
                        "/js/**",
                        "/images/**",
                        "/favicon.ico",
                        "/actuator/**"
                );
    }
}
