package com.vn.smart_space.repository;

import java.time.LocalDateTime;
import java.util.Collection;
import java.util.List;
import java.util.Optional;

import org.springframework.data.jpa.repository.EntityGraph;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.stereotype.Repository;

import com.vn.smart_space.model.SosFalseAlarmWarning;

@Repository
public interface SosFalseAlarmWarningRepository extends JpaRepository<SosFalseAlarmWarning, String> {

    interface WarningStatsProjection {
        String getUserId();

        Long getWarningCount();

        LocalDateTime getFirstWarnedAt();

        LocalDateTime getLastWarnedAt();
    }

    @EntityGraph(attributePaths = { "sentBy" })
    List<SosFalseAlarmWarning> findByUserIdOrderBySentAtDesc(String userId);

    Optional<SosFalseAlarmWarning> findFirstByUserIdOrderBySentAtAsc(String userId);

    Optional<SosFalseAlarmWarning> findFirstByUserIdOrderBySentAtDesc(String userId);

    @Query("SELECT w.user.id AS userId, COUNT(w) AS warningCount, "
            + "MIN(w.sentAt) AS firstWarnedAt, MAX(w.sentAt) AS lastWarnedAt "
            + "FROM SosFalseAlarmWarning w "
            + "WHERE w.user.id IN :userIds "
            + "GROUP BY w.user.id")
    List<WarningStatsProjection> aggregateStatsByUserIds(@Param("userIds") Collection<String> userIds);
}
