package com.vn.smart_space.configuration.database;

import org.hibernate.dialect.sql.ast.MySQLSqlAstTranslator;
import org.hibernate.engine.jdbc.dialect.spi.DialectResolutionInfo;
import org.hibernate.engine.spi.SessionFactoryImplementor;
import org.hibernate.sql.ast.SqlAstTranslator;
import org.hibernate.sql.ast.SqlAstTranslatorFactory;
import org.hibernate.sql.ast.tree.select.SelectStatement;
import org.junit.jupiter.api.Test;
import org.mockito.Mockito;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotEquals;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.Mockito.when;

class SmartSpaceMySQLDialectTest {

    @Test
    void whenTidbServerVersionDetected_disablesAliasLocksAndUsesTidbTranslator() {
        DialectResolutionInfo info = mockInfo("MySQL", "8.0.11-TiDB-v8.5.3-serverless", 8, 0, 11);

        SmartSpaceMySQLDialect dialect = new SmartSpaceMySQLDialect(info);

        assertTrue(SmartSpaceMySQLDialect.isTiDb(info));
        assertTrue(dialect.isTidb());
        assertFalse(dialect.supportsAliasLocks());
        assertEquals(" for update", dialect.getForUpdateString("r1_0"));

        SqlAstTranslatorFactory factory = dialect.getSqlAstTranslatorFactory();
        SessionFactoryImplementor sf = Mockito.mock(SessionFactoryImplementor.class, Mockito.RETURNS_DEEP_STUBS);
        SelectStatement stmt = Mockito.mock(SelectStatement.class);
        SqlAstTranslator<?> translator = factory.buildSelectTranslator(sf, stmt);
        assertTrue(translator instanceof MySQLSqlAstTranslator);
        assertNotEquals(MySQLSqlAstTranslator.class, translator.getClass());
    }

    @Test
    void whenStandardMysql8Detected_preservesAliasLocksAndDefaultTranslator() {
        DialectResolutionInfo info = mockInfo("MySQL", "8.0.40", 8, 0, 40);

        SmartSpaceMySQLDialect dialect = new SmartSpaceMySQLDialect(info);

        assertFalse(SmartSpaceMySQLDialect.isTiDb(info));
        assertFalse(dialect.isTidb());
        assertTrue(dialect.supportsAliasLocks());
        assertEquals(" for update of r1_0", dialect.getForUpdateString("r1_0"));

        SqlAstTranslatorFactory factory = dialect.getSqlAstTranslatorFactory();
        SessionFactoryImplementor sf = Mockito.mock(SessionFactoryImplementor.class, Mockito.RETURNS_DEEP_STUBS);
        SelectStatement stmt = Mockito.mock(SelectStatement.class);
        SqlAstTranslator<?> translator = factory.buildSelectTranslator(sf, stmt);
        assertEquals(MySQLSqlAstTranslator.class, translator.getClass());
    }

    private static DialectResolutionInfo mockInfo(
            String dbName, String dbVersion, int major, int minor, int micro) {
        DialectResolutionInfo info = Mockito.mock(DialectResolutionInfo.class);
        when(info.getDatabaseName()).thenReturn(dbName);
        when(info.getDatabaseVersion()).thenReturn(dbVersion);
        when(info.getDatabaseMajorVersion()).thenReturn(major);
        when(info.getDatabaseMinorVersion()).thenReturn(minor);
        when(info.getDatabaseMicroVersion()).thenReturn(micro);
        when(info.getSQLKeywords()).thenReturn("");
        return info;
    }
}
