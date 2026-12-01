package com.vn.smart_space.configuration.database;

import org.hibernate.dialect.MySQLDialect;
import org.hibernate.dialect.sql.ast.MySQLSqlAstTranslator;
import org.hibernate.engine.jdbc.dialect.spi.DialectResolutionInfo;
import org.hibernate.engine.spi.SessionFactoryImplementor;
import org.hibernate.sql.ast.SqlAstTranslator;
import org.hibernate.sql.ast.SqlAstTranslatorFactory;
import org.hibernate.sql.ast.spi.StandardSqlAstTranslatorFactory;
import org.hibernate.sql.ast.tree.Statement;
import org.hibernate.sql.ast.tree.from.DerivedTableReference;
import org.hibernate.sql.ast.tree.from.QueryPartTableReference;
import org.hibernate.sql.exec.spi.JdbcOperation;

import java.util.Locale;

/**
 * Mở rộng {@link MySQLDialect} để tương thích với TiDB Cloud:
 * <ul>
 *   <li>TiDB không hỗ trợ {@code FOR UPDATE OF <alias>} của MySQL 8.0 → dùng {@code FOR UPDATE} chuẩn.</li>
 *   <li>TiDB không hỗ trợ column alias list trên derived table {@code (SELECT ...) alias(c1, c2)}
 *       của MySQL 8.0.19+ → emulate column aliasing trong SELECT con giống MariaDB.</li>
 * </ul>
 * Trên MySQL 8.0 thuần, toàn bộ hành vi mặc định của {@link MySQLDialect} được giữ nguyên.
 */
public class SmartSpaceMySQLDialect extends MySQLDialect {

    private final boolean tidb;

    public SmartSpaceMySQLDialect() {
        super();
        this.tidb = false;
    }

    public SmartSpaceMySQLDialect(DialectResolutionInfo info) {
        super(info);
        this.tidb = isTiDb(info);
    }

    static boolean isTiDb(DialectResolutionInfo info) {
        if (info == null) {
            return false;
        }
        String version = info.getDatabaseVersion();
        if (version != null && version.toLowerCase(Locale.ROOT).contains("tidb")) {
            return true;
        }
        String dbName = info.getDatabaseName();
        return dbName != null && dbName.toLowerCase(Locale.ROOT).contains("tidb");
    }

    boolean isTidb() {
        return tidb;
    }

    @Override
    protected boolean supportsAliasLocks() {
        return !tidb && super.supportsAliasLocks();
    }

    @Override
    public SqlAstTranslatorFactory getSqlAstTranslatorFactory() {
        if (!tidb) {
            return super.getSqlAstTranslatorFactory();
        }
        final SmartSpaceMySQLDialect dialect = this;
        return new StandardSqlAstTranslatorFactory() {
            @Override
            protected <T extends JdbcOperation> SqlAstTranslator<T> buildTranslator(
                    SessionFactoryImplementor sessionFactory, Statement statement) {
                return new MySQLSqlAstTranslator<>(sessionFactory, statement, dialect) {
                    @Override
                    public void visitQueryPartTableReference(QueryPartTableReference tableReference) {
                        emulateQueryPartTableReferenceColumnAliasing(tableReference);
                    }

                    @Override
                    protected void renderDerivedTableReferenceIdentificationVariable(
                            DerivedTableReference tableReference) {
                        renderTableReferenceIdentificationVariable(tableReference);
                    }
                };
            }
        };
    }
}
