package com.vn.smart_space.configuration.auth;

import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.http.HttpMethod;
import org.springframework.security.config.Customizer;
import org.springframework.security.config.annotation.method.configuration.EnableMethodSecurity;
import org.springframework.security.config.annotation.web.builders.HttpSecurity;
import org.springframework.security.config.annotation.web.configuration.EnableWebSecurity;
import org.springframework.security.config.annotation.web.configurers.AbstractHttpConfigurer;
import org.springframework.security.oauth2.server.resource.authentication.JwtAuthenticationConverter;
import org.springframework.security.oauth2.server.resource.authentication.JwtGrantedAuthoritiesConverter;
import org.springframework.security.oauth2.server.resource.web.BearerTokenResolver;
import org.springframework.security.oauth2.server.resource.web.DefaultBearerTokenResolver;
import org.springframework.security.oauth2.server.resource.web.authentication.BearerTokenAuthenticationFilter;
import org.springframework.security.web.SecurityFilterChain;

import com.vn.smart_space.configuration.ratelimit.ApiRateLimitFilter;

@Configuration
@EnableWebSecurity
@EnableMethodSecurity
public class SecurityConfig {

    private static final String[] PUBLIC_ENDPOINTS = {
            "/auth/login",
            "/auth/login/google",
            "/auth/refresh-token",
            "/auth/register",
            "/auth/send-otp-register",
            "/auth/verify-otp-register",
            "/auth/send-otp-forgot-password",
            "/auth/reset-password",
            SecurityConfig.LOGOUT_PATH
    };

    // Logout tự xác thực chữ ký token trong service (chấp nhận token đã hết hạn) nên
    // bỏ qua bearer filter — nếu không, token hết hạn bị 401 trước khi tới controller
    // và phiên của thiết bị không bao giờ được xoá.
    static final String LOGOUT_PATH = "/auth/logout";
    private final CustomJwtDecoder customJwtDecoder;
    private final JwtAuthenticationEntryPoint jwtAuthenticationEntryPoint;
    private final JwtAccessDeniedHandler jwtAccessDeniedHandler;
    private final ApiRateLimitFilter apiRateLimitFilter;

    public SecurityConfig(CustomJwtDecoder customJwtDecoder,
                          JwtAuthenticationEntryPoint jwtAuthenticationEntryPoint,
                          JwtAccessDeniedHandler jwtAccessDeniedHandler,
                          ApiRateLimitFilter apiRateLimitFilter) {
        this.customJwtDecoder = customJwtDecoder;
        this.jwtAuthenticationEntryPoint = jwtAuthenticationEntryPoint;
        this.jwtAccessDeniedHandler = jwtAccessDeniedHandler;
        this.apiRateLimitFilter = apiRateLimitFilter;
    }

    @Bean
    public SecurityFilterChain filterChain(HttpSecurity httpSecurity) throws Exception {
        // 1. Cấu hình các đường dẫn được public và bị khóa
        httpSecurity.authorizeHttpRequests(request -> request
                .requestMatchers(HttpMethod.POST, PUBLIC_ENDPOINTS).permitAll()
                .requestMatchers(HttpMethod.GET, "/news", "/news/**").permitAll()
                .requestMatchers("/ws/**", "/ws-socketjs/**").permitAll()
                .requestMatchers("/swagger-ui/**", "/v3/api-docs/**", "/swagger-ui.html").permitAll()
                .anyRequest().authenticated());

        // 2. Cấu hình OAuth2 Resource Server để dùng JWT
        httpSecurity.oauth2ResourceServer(oauth2 -> oauth2
                .bearerTokenResolver(bearerTokenResolver())
                .jwt(jwtConfigurer -> jwtConfigurer
                        .decoder(customJwtDecoder)
                        .jwtAuthenticationConverter(jwtAuthenticationConverter()))
                .authenticationEntryPoint(jwtAuthenticationEntryPoint)
                .accessDeniedHandler(jwtAccessDeniedHandler));

        // 3. Tắt CSRF vì đang dùng JWT Stateless
        httpSecurity.csrf(AbstractHttpConfigurer::disable);

        // 4. Tắt LogoutFilter mặc định
        httpSecurity.logout(logout -> logout.disable());

        // 4. Cho phép CORS
        httpSecurity.cors(Customizer.withDefaults());

        // 5. Rate limit filter cho auth/OTP/write endpoints
        httpSecurity.addFilterBefore(apiRateLimitFilter, BearerTokenAuthenticationFilter.class);

        return httpSecurity.build();
    }

    private BearerTokenResolver bearerTokenResolver() {
        DefaultBearerTokenResolver defaultResolver = new DefaultBearerTokenResolver();
        return request -> LOGOUT_PATH.equals(request.getServletPath())
                ? null
                : defaultResolver.resolve(request);
    }

    @Bean
    JwtAuthenticationConverter jwtAuthenticationConverter() {
        JwtGrantedAuthoritiesConverter jwtGrantedAuthoritiesConverter = new JwtGrantedAuthoritiesConverter();
        // Xóa chữ "SCOPE_" mặc định của Spring
        jwtGrantedAuthoritiesConverter.setAuthorityPrefix("");

        JwtAuthenticationConverter jwtAuthenticationConverter = new JwtAuthenticationConverter();
        jwtAuthenticationConverter.setJwtGrantedAuthoritiesConverter(jwtGrantedAuthoritiesConverter);
        jwtAuthenticationConverter.setPrincipalClaimName("userId");

        return jwtAuthenticationConverter;
    }

}
