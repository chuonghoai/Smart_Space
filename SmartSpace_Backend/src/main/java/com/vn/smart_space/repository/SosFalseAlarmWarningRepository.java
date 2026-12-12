package com.vn.smart_space.repository;

import java.util.Collection;
import java.util.List;
import java.util.Optional;

import org.springframework.data.jpa.repository.EntityGraph;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.stereotype.Repository;

import com.vn.smart_space.model.SosFalseAlarmWarning;

@Repository
public interface SosFalseAlarmWarningRepository extends JpaRepository<SosFalseAlarmWarning, String> {

    @EntityGraph(attributePaths = { "sentBy" })
    List<SosFalseAlarmWarning> findByUserIdOrderBySentAtDesc(String userId);

    Optional<SosFalseAlarmWarning> findFirstByUserIdOrderBySentAtAsc(String userId);

    List<SosFalseAlarmWarning> findByUserIdInOrderBySentAtAsc(Collection<String> userIds);

    @EntityGraph(attributePaths = { "user" })
    @Query("SELECT w FROM SosFalseAlarmWarning w ORDER BY w.sentAt ASC")
    List<SosFalseAlarmWarning> findAllWithUserOrderBySentAtAsc();
}
