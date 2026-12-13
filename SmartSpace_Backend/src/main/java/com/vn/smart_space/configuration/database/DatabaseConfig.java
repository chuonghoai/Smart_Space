package com.vn.smart_space.configuration.database;

import com.zaxxer.hikari.HikariDataSource;
import com.zaxxer.hikari.HikariPoolMXBean;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.context.event.ApplicationReadyEvent;
import org.springframework.boot.context.properties.ConfigurationProperties;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.context.event.EventListener;
import org.springframework.util.StringUtils;
import org.springframework.web.util.UriUtils;

import javax.sql.DataSource;
import java.net.URI;
import java.net.URISyntaxException;
import java.nio.charset.StandardCharsets;
import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.util.LinkedHashMap;
import java.util.Locale;
import java.util.Map;
import java.util.Set;

@Configuration
public class DatabaseConfig {

    private static final Logger log = LoggerFactory.getLogger(DatabaseConfig.class);
    private static final int DEFAULT_MYSQL_PORT = 3306;
    private static final Set<String> LOCAL_HOSTS = Set.of("localhost", "127.0.0.1", "::1");

    @Bean
    @ConfigurationProperties(prefix = "spring.datasource.hikari")
    public HikariDataSource dataSource(
            @Value("${spring.datasource.url}") String rawUrl,
            @Value("${spring.datasource.username:}") String fallbackUsername,
            @Value("${spring.datasource.password:}") String fallbackPassword,
            @Value("${spring.datasource.driver-class-name:com.mysql.cj.jdbc.Driver}") String driverClassName,
            @Value("${smartspace.database.local-only:false}") boolean localOnly) {

        ResolvedDatabaseSettings settings = parseDatabaseUrl(rawUrl, fallbackUsername, fallbackPassword, localOnly);
        String mode = isLocalHost(settings.host()) ? "LOCAL" : "CLOUD";

        log.info(
                "Initializing MySQL DataSource [mode={}, tls={}, sslMode={}, host={}, port={}, database={}]",
                mode,
                settings.tls(),
                settings.sslMode(),
                settings.host(),
                settings.port(),
                settings.database()
        );

        HikariDataSource dataSource = new HikariDataSource();
        dataSource.setJdbcUrl(settings.jdbcUrl());
        if (StringUtils.hasText(driverClassName)) {
            dataSource.setDriverClassName(driverClassName.trim());
        }
        if (StringUtils.hasText(settings.username())) {
            dataSource.setUsername(settings.username());
        }
        if (settings.password() != null && !settings.password().isEmpty()) {
            dataSource.setPassword(settings.password());
        }
        return dataSource;
    }

    @EventListener(ApplicationReadyEvent.class)
    public void verifyDatabaseConnectionOnStartup(ApplicationReadyEvent event) {
        DataSource ds = event.getApplicationContext().getBean(DataSource.class);
        String poolName = ds instanceof HikariDataSource hikari ? hikari.getPoolName() : ds.getClass().getSimpleName();

        try (Connection conn = ds.getConnection()) {
            String database = null;
            String version = null;
            try (PreparedStatement ps = conn.prepareStatement("SELECT DATABASE(), VERSION()");
                 ResultSet rs = ps.executeQuery()) {
                if (rs.next()) {
                    database = rs.getString(1);
                    version = rs.getString(2);
                }
            }

            String sslCipher = "";
            try (PreparedStatement ps = conn.prepareStatement("SHOW STATUS LIKE 'Ssl_cipher'");
                 ResultSet rs = ps.executeQuery()) {
                if (rs.next()) {
                    sslCipher = rs.getString(2);
                }
            }

            String poolStats = "";
            if (ds instanceof HikariDataSource hikari) {
                HikariPoolMXBean mxBean = hikari.getHikariPoolMXBean();
                if (mxBean != null) {
                    poolStats = String.format(
                            "active=%d,idle=%d,total=%d",
                            mxBean.getActiveConnections(),
                            mxBean.getIdleConnections(),
                            mxBean.getTotalConnections()
                    );
                }
            }

            log.info(
                    "Database connection ready [database={}, version={}, sslCipher={}, pool={}, stats={}]",
                    database,
                    version,
                    StringUtils.hasText(sslCipher) ? sslCipher : "NONE",
                    poolName,
                    poolStats
            );
        } catch (Exception ex) {
            log.warn(
                    "Database connection check failed on startup [pool={}, errorType={}]",
                    poolName,
                    ex.getClass().getSimpleName()
            );
        }
    }

    static ResolvedDatabaseSettings parseDatabaseUrl(
            String rawUrl,
            String fallbackUsername,
            String fallbackPassword) {
        return parseDatabaseUrl(rawUrl, fallbackUsername, fallbackPassword, false);
    }

    static ResolvedDatabaseSettings parseDatabaseUrl(
            String rawUrl,
            String fallbackUsername,
            String fallbackPassword,
            boolean localOnly) {

        if (!StringUtils.hasText(rawUrl)) {
            throw new IllegalArgumentException("Database connection URL must not be blank");
        }

        String trimmed = rawUrl.trim();
        ResolvedDatabaseSettings settings = trimmed.regionMatches(true, 0, "jdbc:", 0, 5)
                ? parseJdbcUrl(trimmed, fallbackUsername, fallbackPassword)
                : parseConnectionUri(trimmed, fallbackUsername, fallbackPassword);

        if (localOnly && !isLocalHost(settings.host())) {
            throw new IllegalStateException(
                    "Local database mode (profile=local) forbids connecting to non-local host '" + settings.host() + "'"
            );
        }
        return settings;
    }

    private static ResolvedDatabaseSettings parseJdbcUrl(
            String jdbcUrl,
            String fallbackUsername,
            String fallbackPassword) {

        String withoutJdbc = jdbcUrl.substring(5);
        URI uri;
        try {
            uri = new URI(withoutJdbc);
        } catch (URISyntaxException ex) {
            throw new IllegalArgumentException("Invalid JDBC database URL syntax");
        }

        String scheme = uri.getScheme() == null ? "" : uri.getScheme().toLowerCase(Locale.ROOT);
        if (!"mysql".equals(scheme)) {
            throw new IllegalArgumentException("Unsupported JDBC scheme '" + scheme + "'. Expected jdbc:mysql");
        }

        String host = StringUtils.hasText(uri.getHost()) ? uri.getHost() : "unknown";
        int port = uri.getPort() > 0 ? uri.getPort() : DEFAULT_MYSQL_PORT;
        String database = extractDatabaseName(uri.getRawPath(), true);
        Map<String, String> queryParams = parseQueryParams(uri.getRawQuery());

        String sslMode = findParamIgnoreCase(queryParams, "sslMode");
        boolean tls = !"DISABLED".equalsIgnoreCase(sslMode)
                && !"false".equalsIgnoreCase(findParamIgnoreCase(queryParams, "useSSL"));
        if (!StringUtils.hasText(sslMode)) {
            sslMode = tls ? "PREFERRED" : "DISABLED";
        }

        return new ResolvedDatabaseSettings(
                tls,
                sslMode.toUpperCase(Locale.ROOT),
                host,
                port,
                database,
                jdbcUrl,
                fallbackUsername != null ? fallbackUsername : "",
                fallbackPassword != null ? fallbackPassword : ""
        );
    }

    private static ResolvedDatabaseSettings parseConnectionUri(
            String rawUri,
            String fallbackUsername,
            String fallbackPassword) {

        URI uri;
        try {
            uri = new URI(rawUri);
        } catch (URISyntaxException ex) {
            // Never include rawUri or ex.getMessage() because it may leak credentials.
            throw new IllegalArgumentException("Invalid DB_CONNECTION URI syntax");
        }

        String scheme = uri.getScheme() == null ? "" : uri.getScheme().toLowerCase(Locale.ROOT);
        if (!"mysql".equals(scheme) && !"mysqls".equals(scheme)) {
            throw new IllegalArgumentException(
                    "Unsupported DB_CONNECTION scheme '" + scheme + "'. Expected mysql or mysqls"
            );
        }

        String host = uri.getHost();
        if (!StringUtils.hasText(host)) {
            throw new IllegalArgumentException("Invalid DB_CONNECTION: missing host");
        }

        int port = uri.getPort() > 0 ? uri.getPort() : DEFAULT_MYSQL_PORT;
        String database = extractDatabaseName(uri.getRawPath(), false);

        String username = fallbackUsername != null ? fallbackUsername : "";
        String password = fallbackPassword != null ? fallbackPassword : "";

        String rawUserInfo = uri.getRawUserInfo();
        if (StringUtils.hasText(rawUserInfo)) {
            int colonIdx = rawUserInfo.indexOf(':');
            if (colonIdx >= 0) {
                String rawUser = rawUserInfo.substring(0, colonIdx);
                String rawPass = rawUserInfo.substring(colonIdx + 1);
                if (StringUtils.hasText(rawUser)) {
                    username = decodeUriPart(rawUser);
                }
                password = decodeUriPart(rawPass);
            } else {
                username = decodeUriPart(rawUserInfo);
            }
        }

        Map<String, String> queryParams = parseQueryParams(uri.getRawQuery());
        boolean isCloudOrTls = "mysqls".equals(scheme) || port == 4000 || !isLocalHost(host);

        String sslMode = findParamIgnoreCase(queryParams, "sslMode");
        String useSsl = findParamIgnoreCase(queryParams, "useSSL");

        if (isCloudOrTls) {
            if ("DISABLED".equalsIgnoreCase(sslMode) || "false".equalsIgnoreCase(useSsl)) {
                throw new IllegalArgumentException("SSL/TLS cannot be disabled for MySQL Cloud connections");
            }
            if (!StringUtils.hasText(sslMode) || "PREFERRED".equalsIgnoreCase(sslMode)) {
                putOrReplaceIgnoreCase(queryParams, "sslMode", "VERIFY_IDENTITY");
                sslMode = "VERIFY_IDENTITY";
            }
            if (!StringUtils.hasText(findParamIgnoreCase(queryParams, "enabledTLSProtocols"))) {
                putOrReplaceIgnoreCase(queryParams, "enabledTLSProtocols", "TLSv1.2,TLSv1.3");
            }
        }

        boolean tls = isCloudOrTls || (!"DISABLED".equalsIgnoreCase(sslMode) && !"false".equalsIgnoreCase(useSsl));
        if (!StringUtils.hasText(sslMode)) {
            sslMode = tls ? "PREFERRED" : "DISABLED";
        }

        String rebuiltJdbcUrl = buildJdbcUrl(host, port, database, queryParams);

        return new ResolvedDatabaseSettings(
                tls,
                sslMode.toUpperCase(Locale.ROOT),
                host,
                port,
                database,
                rebuiltJdbcUrl,
                username,
                password
        );
    }

    private static String extractDatabaseName(String rawPath, boolean allowEmpty) {
        if (!StringUtils.hasText(rawPath) || "/".equals(rawPath)) {
            if (allowEmpty) {
                return "";
            }
            throw new IllegalArgumentException("Invalid DB_CONNECTION: missing database name");
        }
        String trimmed = rawPath.startsWith("/") ? rawPath.substring(1) : rawPath;
        if (trimmed.contains("/")) {
            throw new IllegalArgumentException("Invalid DB_CONNECTION: invalid database path");
        }
        return decodeUriPart(trimmed);
    }

    private static Map<String, String> parseQueryParams(String rawQuery) {
        Map<String, String> params = new LinkedHashMap<>();
        if (!StringUtils.hasText(rawQuery)) {
            return params;
        }
        for (String pair : rawQuery.split("&")) {
            if (pair.isEmpty()) {
                continue;
            }
            int eqIdx = pair.indexOf('=');
            if (eqIdx >= 0) {
                String key = decodeUriPart(pair.substring(0, eqIdx));
                String val = decodeUriPart(pair.substring(eqIdx + 1));
                params.put(key, val);
            } else {
                params.put(decodeUriPart(pair), "");
            }
        }
        return params;
    }

    private static String buildJdbcUrl(String host, int port, String database, Map<String, String> queryParams) {
        StringBuilder sb = new StringBuilder("jdbc:mysql://");
        if (host.contains(":") && !host.startsWith("[")) {
            sb.append('[').append(host).append(']');
        } else {
            sb.append(host);
        }
        sb.append(':').append(port).append('/').append(UriUtils.encodePathSegment(database, StandardCharsets.UTF_8));

        if (!queryParams.isEmpty()) {
            sb.append('?');
            boolean first = true;
            for (Map.Entry<String, String> entry : queryParams.entrySet()) {
                if (!first) {
                    sb.append('&');
                }
                first = false;
                sb.append(UriUtils.encodeQueryParam(entry.getKey(), StandardCharsets.UTF_8));
                if (!entry.getValue().isEmpty()) {
                    sb.append('=').append(UriUtils.encodeQueryParam(entry.getValue(), StandardCharsets.UTF_8));
                }
            }
        }
        return sb.toString();
    }

    private static String findParamIgnoreCase(Map<String, String> params, String targetKey) {
        for (Map.Entry<String, String> entry : params.entrySet()) {
            if (entry.getKey().equalsIgnoreCase(targetKey)) {
                return entry.getValue();
            }
        }
        return null;
    }

    private static void putOrReplaceIgnoreCase(Map<String, String> params, String key, String value) {
        String existingKey = null;
        for (String k : params.keySet()) {
            if (k.equalsIgnoreCase(key)) {
                existingKey = k;
                break;
            }
        }
        if (existingKey != null) {
            params.remove(existingKey);
        }
        params.put(key, value);
    }

    private static boolean isLocalHost(String host) {
        return LOCAL_HOSTS.contains(host.toLowerCase(Locale.ROOT));
    }

    private static String decodeUriPart(String rawPart) {
        return UriUtils.decode(rawPart, StandardCharsets.UTF_8);
    }

    record ResolvedDatabaseSettings(
            boolean tls,
            String sslMode,
            String host,
            int port,
            String database,
            String jdbcUrl,
            String username,
            String password
    ) {
    }
}
