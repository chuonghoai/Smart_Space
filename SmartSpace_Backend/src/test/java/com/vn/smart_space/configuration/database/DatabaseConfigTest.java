package com.vn.smart_space.configuration.database;

import org.junit.jupiter.api.Test;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

class DatabaseConfigTest {

    @Test
    void parseDatabaseUrl_withTidbCloudUri_parsesCredentialsAndEnforcesVerifyIdentityTls() {
        DatabaseConfig.ResolvedDatabaseSettings settings = DatabaseConfig.parseDatabaseUrl(
                "mysql://cloudUser.root:s3cr3tPass@gateway01.ap-southeast-1.prod.aws.tidbcloud.com:4000/test",
                "fallbackUser",
                "fallbackPass"
        );

        assertTrue(settings.tls());
        assertEquals("VERIFY_IDENTITY", settings.sslMode());
        assertEquals("gateway01.ap-southeast-1.prod.aws.tidbcloud.com", settings.host());
        assertEquals(4000, settings.port());
        assertEquals("test", settings.database());
        assertEquals("cloudUser.root", settings.username());
        assertEquals("s3cr3tPass", settings.password());
        assertTrue(settings.jdbcUrl().startsWith("jdbc:mysql://gateway01.ap-southeast-1.prod.aws.tidbcloud.com:4000/test?"));
        assertTrue(settings.jdbcUrl().contains("sslMode=VERIFY_IDENTITY"));
        assertTrue(settings.jdbcUrl().contains("enabledTLSProtocols=TLSv1.2%2CTLSv1.3")
                || settings.jdbcUrl().contains("enabledTLSProtocols=TLSv1.2,TLSv1.3"));
        assertFalse(settings.jdbcUrl().contains("s3cr3tPass"));
        assertFalse(settings.jdbcUrl().contains("cloudUser.root"));
    }

    @Test
    void parseDatabaseUrl_withEncodedSpecialCharsAndRawPlus_decodesSafelyWithoutCorruptingPlus() {
        DatabaseConfig.ResolvedDatabaseSettings settings = DatabaseConfig.parseDatabaseUrl(
                "mysql://user%3Aname%40org:p%40ss%3Aw0rd%2F%23%3F%2B%25+raw@db.tidbcloud.com:4000/smart_space",
                "",
                ""
        );

        assertEquals("user:name@org", settings.username());
        assertEquals("p@ss:w0rd/#?+%+raw", settings.password());
        assertEquals("smart_space", settings.database());
        assertTrue(settings.tls());
    }

    @Test
    void parseDatabaseUrl_withExplicitVerifyCa_preservesRequestedStrictSslMode() {
        DatabaseConfig.ResolvedDatabaseSettings settings = DatabaseConfig.parseDatabaseUrl(
                "mysql://u1:p1@gateway01.tidbcloud.com:4000/test?sslMode=VERIFY_CA&serverTimezone=UTC",
                "",
                ""
        );

        assertTrue(settings.tls());
        assertEquals("VERIFY_CA", settings.sslMode());
        assertTrue(settings.jdbcUrl().contains("sslMode=VERIFY_CA"));
        assertTrue(settings.jdbcUrl().contains("serverTimezone=UTC"));
    }

    @Test
    void parseDatabaseUrl_withDisabledSslOnCloudHost_throwsIllegalArgumentException() {
        String secret = "verySecretPassword99";
        IllegalArgumentException ex1 = assertThrows(
                IllegalArgumentException.class,
                () -> DatabaseConfig.parseDatabaseUrl(
                        "mysql://u1:" + secret + "@gateway01.tidbcloud.com:4000/test?sslMode=DISABLED",
                        "",
                        ""
                )
        );
        assertFalse(ex1.getMessage().contains(secret));

        IllegalArgumentException ex2 = assertThrows(
                IllegalArgumentException.class,
                () -> DatabaseConfig.parseDatabaseUrl(
                        "mysql://u1:" + secret + "@gateway01.tidbcloud.com:4000/test?useSSL=false",
                        "",
                        ""
                )
        );
        assertFalse(ex2.getMessage().contains(secret));
    }

    @Test
    void parseDatabaseUrl_withJdbcMysqlLocalUrl_preservesUrlAndFallbackCredentials() {
        DatabaseConfig.ResolvedDatabaseSettings settings = DatabaseConfig.parseDatabaseUrl(
                "jdbc:mysql://localhost:3306/smart_space?createDatabaseIfNotExist=true",
                "root",
                "localPass"
        );

        assertEquals("localhost", settings.host());
        assertEquals(3306, settings.port());
        assertEquals("smart_space", settings.database());
        assertEquals("jdbc:mysql://localhost:3306/smart_space?createDatabaseIfNotExist=true", settings.jdbcUrl());
        assertEquals("root", settings.username());
        assertEquals("localPass", settings.password());
    }

    @Test
    void parseDatabaseUrl_whenInvalidOrBlank_throwsWithoutLeakingSecret() {
        assertThrows(IllegalArgumentException.class, () -> DatabaseConfig.parseDatabaseUrl("   ", "root", "pw"));
        assertThrows(IllegalArgumentException.class, () -> DatabaseConfig.parseDatabaseUrl(null, "root", "pw"));

        String secret = "TopSecret#2026!";
        IllegalArgumentException badScheme = assertThrows(
                IllegalArgumentException.class,
                () -> DatabaseConfig.parseDatabaseUrl("postgres://user:" + secret + "@host:5432/test", "", "")
        );
        assertFalse(badScheme.getMessage().contains(secret));

        IllegalArgumentException badSyntax = assertThrows(
                IllegalArgumentException.class,
                () -> DatabaseConfig.parseDatabaseUrl("mysql://user:" + secret + "@bad host:4000/test", "", "")
        );
        assertFalse(badSyntax.getMessage().contains(secret));

        IllegalArgumentException missingDb = assertThrows(
                IllegalArgumentException.class,
                () -> DatabaseConfig.parseDatabaseUrl("mysql://user:" + secret + "@gateway01.tidbcloud.com:4000", "", "")
        );
        assertFalse(missingDb.getMessage().contains(secret));
    }
}
