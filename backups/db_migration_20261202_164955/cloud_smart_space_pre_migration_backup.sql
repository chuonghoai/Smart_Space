-- MySQL dump 10.13  Distrib 9.0.1, for Win64 (x86_64)
--
-- Host: gateway01.ap-southeast-1.prod.aws.tidbcloud.com    Database: smart_space
-- ------------------------------------------------------
-- Server version	8.0.11-TiDB-v8.5.3-serverless

/*!40101 SET @OLD_CHARACTER_SET_CLIENT=@@CHARACTER_SET_CLIENT */;
/*!40101 SET @OLD_CHARACTER_SET_RESULTS=@@CHARACTER_SET_RESULTS */;
/*!40101 SET @OLD_COLLATION_CONNECTION=@@COLLATION_CONNECTION */;
/*!50503 SET NAMES utf8mb4 */;
/*!40103 SET @OLD_TIME_ZONE=@@TIME_ZONE */;
/*!40103 SET TIME_ZONE='+00:00' */;
/*!40014 SET @OLD_UNIQUE_CHECKS=@@UNIQUE_CHECKS, UNIQUE_CHECKS=0 */;
/*!40014 SET @OLD_FOREIGN_KEY_CHECKS=@@FOREIGN_KEY_CHECKS, FOREIGN_KEY_CHECKS=0 */;
/*!40101 SET @OLD_SQL_MODE=@@SQL_MODE, SQL_MODE='NO_AUTO_VALUE_ON_ZERO' */;
/*!40111 SET @OLD_SQL_NOTES=@@SQL_NOTES, SQL_NOTES=0 */;

--
-- Table structure for table `account_lock_evidences`
--

DROP TABLE IF EXISTS `account_lock_evidences`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `account_lock_evidences` (
  `id` varchar(255) NOT NULL,
  `created_at` datetime(6) NOT NULL,
  `updated_at` datetime(6) NOT NULL,
  `image_url` varchar(1000) DEFAULT NULL,
  `type` varchar(20) NOT NULL,
  `report_id` varchar(255) DEFAULT NULL,
  `request_id` varchar(255) NOT NULL,
  PRIMARY KEY (`id`) /*T![clustered_index] CLUSTERED */,
  KEY `idx_lock_evidence_request` (`request_id`),
  KEY `FKl0cpgw5egrkcjjjucbx8c2gu` (`report_id`),
  CONSTRAINT `FKl0cpgw5egrkcjjjucbx8c2gu` FOREIGN KEY (`report_id`) REFERENCES `reports` (`id`),
  CONSTRAINT `FKjpgky2u9s5o7k993lf8hff2im` FOREIGN KEY (`request_id`) REFERENCES `account_lock_requests` (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `account_lock_evidences`
--

/*!40000 ALTER TABLE `account_lock_evidences` DISABLE KEYS */;
/*!40000 ALTER TABLE `account_lock_evidences` ENABLE KEYS */;

--
-- Table structure for table `account_lock_requests`
--

DROP TABLE IF EXISTS `account_lock_requests`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `account_lock_requests` (
  `id` varchar(255) NOT NULL,
  `created_at` datetime(6) NOT NULL,
  `updated_at` datetime(6) NOT NULL,
  `expires_at` datetime(6) NOT NULL,
  `reason` text NOT NULL,
  `resolved_at` datetime(6) DEFAULT NULL,
  `status` varchar(20) NOT NULL,
  `proposer_id` varchar(255) NOT NULL,
  `target_id` varchar(255) NOT NULL,
  PRIMARY KEY (`id`) /*T![clustered_index] CLUSTERED */,
  KEY `idx_lock_req_status_created` (`status`,`created_at`),
  KEY `idx_lock_req_target_status` (`target_id`,`status`),
  KEY `FKapty5r9b8a1c0sk9s52yde7qy` (`proposer_id`),
  CONSTRAINT `FKapty5r9b8a1c0sk9s52yde7qy` FOREIGN KEY (`proposer_id`) REFERENCES `users` (`id`),
  CONSTRAINT `FKbupwn3m1mjn6e97nri9qh1flk` FOREIGN KEY (`target_id`) REFERENCES `users` (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `account_lock_requests`
--

/*!40000 ALTER TABLE `account_lock_requests` DISABLE KEYS */;
/*!40000 ALTER TABLE `account_lock_requests` ENABLE KEYS */;

--
-- Table structure for table `account_lock_votes`
--

DROP TABLE IF EXISTS `account_lock_votes`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `account_lock_votes` (
  `id` varchar(255) NOT NULL,
  `created_at` datetime(6) NOT NULL,
  `updated_at` datetime(6) NOT NULL,
  `comment` varchar(500) DEFAULT NULL,
  `decision` varchar(20) NOT NULL,
  `request_id` varchar(255) NOT NULL,
  `voter_id` varchar(255) NOT NULL,
  PRIMARY KEY (`id`) /*T![clustered_index] CLUSTERED */,
  UNIQUE KEY `uk_lock_vote_request_voter` (`request_id`,`voter_id`),
  KEY `FKehxx12cu7vwm9n355b8i23h6s` (`voter_id`),
  CONSTRAINT `FKemclyeqnjjbaef4xr9euj0aqd` FOREIGN KEY (`request_id`) REFERENCES `account_lock_requests` (`id`),
  CONSTRAINT `FKehxx12cu7vwm9n355b8i23h6s` FOREIGN KEY (`voter_id`) REFERENCES `users` (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `account_lock_votes`
--

/*!40000 ALTER TABLE `account_lock_votes` DISABLE KEYS */;
/*!40000 ALTER TABLE `account_lock_votes` ENABLE KEYS */;

--
-- Table structure for table `activity_histories`
--

DROP TABLE IF EXISTS `activity_histories`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `activity_histories` (
  `id` varchar(255) NOT NULL,
  `created_at` datetime(6) NOT NULL,
  `updated_at` datetime(6) NOT NULL,
  `i18n_key` varchar(255) NOT NULL,
  `target_id` varchar(255) DEFAULT NULL,
  `actor_id` varchar(255) DEFAULT NULL,
  PRIMARY KEY (`id`) /*T![clustered_index] CLUSTERED */,
  KEY `FKk0uk0xga8v2214sdwwensffp9` (`actor_id`),
  CONSTRAINT `FKk0uk0xga8v2214sdwwensffp9` FOREIGN KEY (`actor_id`) REFERENCES `users` (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `activity_histories`
--

/*!40000 ALTER TABLE `activity_histories` DISABLE KEYS */;
INSERT INTO `activity_histories` VALUES ('b47a78d1-88c4-407c-a822-02dc8527b903','2026-12-01 11:17:07.736465','2026-12-01 11:17:07.736465','activity.report.created|Trần Thị User','53b3fd80-b1d9-4879-a2a6-ccf133bf2392','5e9f3b2c-9c78-4d2b-ad30-8cfe73df81db');
/*!40000 ALTER TABLE `activity_histories` ENABLE KEYS */;

--
-- Table structure for table `assignment_decision_logs`
--

DROP TABLE IF EXISTS `assignment_decision_logs`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `assignment_decision_logs` (
  `id` varchar(255) NOT NULL,
  `created_at` datetime(6) NOT NULL,
  `updated_at` datetime(6) NOT NULL,
  `active_load_score` double DEFAULT NULL,
  `active_processing_count` int DEFAULT NULL,
  `candidates_snapshot_json` text DEFAULT NULL,
  `category_code` varchar(50) DEFAULT NULL,
  `category_id` varchar(255) DEFAULT NULL,
  `distance_km` double DEFAULT NULL,
  `distance_score` double DEFAULT NULL,
  `eligible_candidate_count` int DEFAULT NULL,
  `fallback_reason` varchar(120) DEFAULT NULL,
  `final_score` double DEFAULT NULL,
  `mode_at_decision` enum('ASSIST','AUTO','MANUAL') NOT NULL,
  `monthly_workload` int DEFAULT NULL,
  `monthly_workload_score` double DEFAULT NULL,
  `on_time_rate_30d` double DEFAULT NULL,
  `on_time_rate_score` double DEFAULT NULL,
  `outcome` enum('ASSIGNED','FALLBACK_PENDING','OVERRIDDEN','RECOMMENDED') NOT NULL,
  `overridden_at` datetime(6) DEFAULT NULL,
  `overridden_by_admin_id` varchar(255) DEFAULT NULL,
  `overridden_to_staff_id` varchar(255) DEFAULT NULL,
  `source` enum('AUTO','DELEGATION','MANUAL','RECOMMEND_CLICK') NOT NULL,
  `report_id` varchar(255) NOT NULL,
  `selected_staff_id` varchar(255) DEFAULT NULL,
  PRIMARY KEY (`id`) /*T![clustered_index] CLUSTERED */,
  KEY `idx_decision_report_created` (`report_id`,`created_at`),
  KEY `idx_decision_outcome_created` (`outcome`,`created_at`),
  KEY `FKokvvll056qcmmjwdaiu4fqbly` (`selected_staff_id`),
  CONSTRAINT `FK4r4tukloxb86pjqq4l4mmwsyn` FOREIGN KEY (`report_id`) REFERENCES `reports` (`id`),
  CONSTRAINT `FKokvvll056qcmmjwdaiu4fqbly` FOREIGN KEY (`selected_staff_id`) REFERENCES `users` (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `assignment_decision_logs`
--

/*!40000 ALTER TABLE `assignment_decision_logs` DISABLE KEYS */;
INSERT INTO `assignment_decision_logs` VALUES ('4ba0af06-6cb4-4bd0-8afe-ee8066978219','2026-12-01 11:17:08.087901','2026-12-01 11:17:08.087901',NULL,NULL,NULL,'PUBLIC_ORDER','3d0028a0-d71c-4e90-af94-2e98d2677472',NULL,NULL,0,'auto_assign.fallback.no_mapped_positions',NULL,'ASSIST',NULL,NULL,NULL,NULL,'FALLBACK_PENDING',NULL,NULL,NULL,'AUTO','53b3fd80-b1d9-4879-a2a6-ccf133bf2392',NULL);
/*!40000 ALTER TABLE `assignment_decision_logs` ENABLE KEYS */;

--
-- Table structure for table `auto_assign_configs`
--

DROP TABLE IF EXISTS `auto_assign_configs`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `auto_assign_configs` (
  `id` varchar(255) NOT NULL,
  `created_at` datetime(6) NOT NULL,
  `updated_at` datetime(6) NOT NULL,
  `active_load_weight` double NOT NULL,
  `distance_weight` double NOT NULL,
  `max_concurrent_tasks` int NOT NULL,
  `max_radius_km` double NOT NULL,
  `mode` enum('ASSIST','AUTO','MANUAL') NOT NULL,
  `monthly_workload_weight` double NOT NULL,
  `on_time_rate_weight` double NOT NULL,
  `target_monthly_tasks` int NOT NULL,
  `updated_by_admin_id` varchar(255) DEFAULT NULL,
  PRIMARY KEY (`id`) /*T![clustered_index] CLUSTERED */
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `auto_assign_configs`
--

/*!40000 ALTER TABLE `auto_assign_configs` DISABLE KEYS */;
INSERT INTO `auto_assign_configs` VALUES ('b00df2d6-7b4f-422f-b24f-c9931413ca00','2026-12-01 10:03:50.879942','2026-12-01 10:03:50.879942',0.15,0.45,10,15,'ASSIST',0.35,0.05,20,NULL);
/*!40000 ALTER TABLE `auto_assign_configs` ENABLE KEYS */;

--
-- Table structure for table `call_sessions`
--

DROP TABLE IF EXISTS `call_sessions`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `call_sessions` (
  `id` varchar(255) NOT NULL,
  `accepted_at` datetime(6) DEFAULT NULL,
  `accepted_device_id` varchar(100) DEFAULT NULL,
  `caller_device_id` varchar(100) DEFAULT NULL,
  `connected_at` datetime(6) DEFAULT NULL,
  `conversation_id` varchar(255) DEFAULT NULL,
  `created_at` datetime(6) NOT NULL,
  `duration_seconds` int DEFAULT NULL,
  `end_reason` varchar(100) DEFAULT NULL,
  `ended_at` datetime(6) DEFAULT NULL,
  `expires_at` datetime(6) NOT NULL,
  `is_anonymous` bit(1) NOT NULL,
  `ringing_at` datetime(6) DEFAULT NULL,
  `status` enum('ACCEPTED','CANCELLED','CONNECTING','ENDED','FAILED','MISSED','ONGOING','REJECTED','RINGING') NOT NULL,
  `caller_id` varchar(255) NOT NULL,
  `receiver_id` varchar(255) NOT NULL,
  PRIMARY KEY (`id`) /*T![clustered_index] CLUSTERED */,
  KEY `idx_call_sessions_caller_status` (`caller_id`,`status`),
  KEY `idx_call_sessions_receiver_status` (`receiver_id`,`status`),
  KEY `idx_call_sessions_status_expires` (`status`,`expires_at`),
  CONSTRAINT `FKe1u7o1ejcvueh47twx16g40ua` FOREIGN KEY (`caller_id`) REFERENCES `users` (`id`),
  CONSTRAINT `FKfp2l2idbyu4ygg98whvdcy72r` FOREIGN KEY (`receiver_id`) REFERENCES `users` (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `call_sessions`
--

/*!40000 ALTER TABLE `call_sessions` DISABLE KEYS */;
/*!40000 ALTER TABLE `call_sessions` ENABLE KEYS */;

--
-- Table structure for table `chat_message_reports`
--

DROP TABLE IF EXISTS `chat_message_reports`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `chat_message_reports` (
  `message_id` varchar(255) NOT NULL,
  `report_id` varchar(255) NOT NULL,
  KEY `FKtlwfi2lb7x0uy5qg24u7s6rn1` (`report_id`),
  KEY `FKite4phw5e8px6wmaeu01e54is` (`message_id`),
  CONSTRAINT `FKtlwfi2lb7x0uy5qg24u7s6rn1` FOREIGN KEY (`report_id`) REFERENCES `reports` (`id`),
  CONSTRAINT `FKite4phw5e8px6wmaeu01e54is` FOREIGN KEY (`message_id`) REFERENCES `chat_messages` (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `chat_message_reports`
--

/*!40000 ALTER TABLE `chat_message_reports` DISABLE KEYS */;
/*!40000 ALTER TABLE `chat_message_reports` ENABLE KEYS */;

--
-- Table structure for table `chat_messages`
--

DROP TABLE IF EXISTS `chat_messages`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `chat_messages` (
  `id` varchar(255) NOT NULL,
  `content` text NOT NULL,
  `message_type` varchar(32) DEFAULT NULL,
  `sent_at` datetime(6) NOT NULL,
  `conversation_id` varchar(255) NOT NULL,
  `report_id` varchar(255) DEFAULT NULL,
  `sender_id` varchar(255) DEFAULT NULL,
  PRIMARY KEY (`id`) /*T![clustered_index] CLUSTERED */,
  KEY `FKc8ljv426x8fj9tcywei40stu9` (`conversation_id`),
  KEY `FKgltww6epb194l5y9auvd7aqv8` (`report_id`),
  KEY `FKgiqeap8ays4lf684x7m0r2729` (`sender_id`),
  CONSTRAINT `FKc8ljv426x8fj9tcywei40stu9` FOREIGN KEY (`conversation_id`) REFERENCES `conversations` (`id`),
  CONSTRAINT `FKgltww6epb194l5y9auvd7aqv8` FOREIGN KEY (`report_id`) REFERENCES `reports` (`id`),
  CONSTRAINT `FKgiqeap8ays4lf684x7m0r2729` FOREIGN KEY (`sender_id`) REFERENCES `users` (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `chat_messages`
--

/*!40000 ALTER TABLE `chat_messages` DISABLE KEYS */;
/*!40000 ALTER TABLE `chat_messages` ENABLE KEYS */;

--
-- Table structure for table `conversation_participants`
--

DROP TABLE IF EXISTS `conversation_participants`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `conversation_participants` (
  `id` varchar(255) NOT NULL,
  `joined_at` datetime(6) NOT NULL,
  `last_read_at` datetime(6) DEFAULT NULL,
  `unread_count` int DEFAULT NULL,
  `conversation_id` varchar(255) NOT NULL,
  `user_id` varchar(255) NOT NULL,
  PRIMARY KEY (`id`) /*T![clustered_index] CLUSTERED */,
  UNIQUE KEY `UK9sr5qudr0ccvvi0q4idhmpgt5` (`conversation_id`,`user_id`),
  KEY `FKjukjgq6uinvvk4307y8u9lixu` (`user_id`),
  CONSTRAINT `FK84npv3fo2vwl7ut63im0p417q` FOREIGN KEY (`conversation_id`) REFERENCES `conversations` (`id`),
  CONSTRAINT `FKjukjgq6uinvvk4307y8u9lixu` FOREIGN KEY (`user_id`) REFERENCES `users` (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `conversation_participants`
--

/*!40000 ALTER TABLE `conversation_participants` DISABLE KEYS */;
/*!40000 ALTER TABLE `conversation_participants` ENABLE KEYS */;

--
-- Table structure for table `conversations`
--

DROP TABLE IF EXISTS `conversations`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `conversations` (
  `id` varchar(255) NOT NULL,
  `conversation_avatar` varchar(255) DEFAULT NULL,
  `conversation_type` enum('GROUP','PRIVATE') DEFAULT NULL,
  `created_at` datetime(6) DEFAULT NULL,
  `is_anonymous` bit(1) DEFAULT NULL,
  `last_message_content` varchar(255) DEFAULT NULL,
  `last_message_id` varchar(255) DEFAULT NULL,
  `last_message_time` datetime(6) DEFAULT NULL,
  `last_message_type` enum('audio','file','image','report','system','text','video') DEFAULT NULL,
  `name` varchar(255) DEFAULT NULL,
  `participant_hash` varchar(255) DEFAULT NULL,
  `report_id` varchar(255) DEFAULT NULL,
  PRIMARY KEY (`id`) /*T![clustered_index] CLUSTERED */,
  UNIQUE KEY `UK57fuw67j1q40auu5pba69ul4x` (`participant_hash`),
  KEY `FKf75i3vtdua4bmjyiebnu77uc6` (`report_id`),
  CONSTRAINT `FKf75i3vtdua4bmjyiebnu77uc6` FOREIGN KEY (`report_id`) REFERENCES `reports` (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `conversations`
--

/*!40000 ALTER TABLE `conversations` DISABLE KEYS */;
/*!40000 ALTER TABLE `conversations` ENABLE KEYS */;

--
-- Table structure for table `device_tokens`
--

DROP TABLE IF EXISTS `device_tokens`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `device_tokens` (
  `id` varchar(255) NOT NULL,
  `created_at` datetime(6) NOT NULL,
  `updated_at` datetime(6) NOT NULL,
  `device_id` varchar(100) DEFAULT NULL,
  `device_name` varchar(255) DEFAULT NULL,
  `fcm_token` varchar(512) NOT NULL,
  `last_used_at` datetime(6) DEFAULT NULL,
  `platform` varchar(255) NOT NULL,
  `user_id` varchar(255) NOT NULL,
  PRIMARY KEY (`id`) /*T![clustered_index] CLUSTERED */,
  UNIQUE KEY `UKf89g1ab6dsvki5vky2a7748sb` (`user_id`,`fcm_token`),
  CONSTRAINT `FKhc7d11bnr8x9gs5biohdhnx1c` FOREIGN KEY (`user_id`) REFERENCES `users` (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `device_tokens`
--

/*!40000 ALTER TABLE `device_tokens` DISABLE KEYS */;
INSERT INTO `device_tokens` VALUES ('43691315-6c65-4135-9b7b-7bb969db0861','2026-12-02 15:40:29.367438','2026-12-02 15:40:29.367452','65bf0d0f-4850-48c2-b65b-a86ee6255f66',NULL,'fIoJYfnPRhSusOf5MxYnf5:APA91bE8NVNlDvReTQ8THr7KS44F9pgC-TNOT3kvRZD5H45CAT7A-PU5mn5beINrS3N3MKVMP3ese-0FJObEIksNBWpgZ-ymPPjVFMiwk5Vgo_v8BbIu1pQ','2026-12-02 15:40:29.273437','android','b1815023-4ef8-4f12-9c82-0b983c139d33'),('9a2b9110-bd23-40df-9795-d27a8a3dda3f','2026-12-02 15:39:00.800600','2026-12-02 15:39:00.800639','f53e0c42-e837-486f-9cd4-c5e2a80f5da3',NULL,'fRsTh4M2SMG7CZYJF2kOU1:APA91bGGlB2gGFc50tK1BOyBfBhzMfNBfXa_a1XEOzOQYuC7HJWpWjirST5h0IqO2UwAOe6m2K23oDyYsuxzQMfdWPn5MK3D0DqrG84qQxYAs6vNaqsEGCk','2026-12-02 15:39:00.694180','android','5e9f3b2c-9c78-4d2b-ad30-8cfe73df81db');
/*!40000 ALTER TABLE `device_tokens` ENABLE KEYS */;

--
-- Table structure for table `emergency_contacts`
--

DROP TABLE IF EXISTS `emergency_contacts`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `emergency_contacts` (
  `id` varchar(255) NOT NULL,
  `created_at` datetime(6) NOT NULL,
  `updated_at` datetime(6) NOT NULL,
  `consent_at` datetime(6) DEFAULT NULL,
  `consent_channel` varchar(20) NOT NULL,
  `name` varchar(100) NOT NULL,
  `phone` varchar(15) NOT NULL,
  `priority` int NOT NULL,
  `relationship` varchar(20) NOT NULL,
  `status` varchar(20) NOT NULL,
  `linked_user_id` varchar(255) DEFAULT NULL,
  `owner_id` varchar(255) NOT NULL,
  PRIMARY KEY (`id`) /*T![clustered_index] CLUSTERED */,
  KEY `idx_emergency_contact_owner` (`owner_id`,`priority`),
  KEY `idx_emergency_contact_linked_status` (`linked_user_id`,`status`),
  CONSTRAINT `FKrkb2bimahhw6ok86gc08bcir6` FOREIGN KEY (`linked_user_id`) REFERENCES `users` (`id`),
  CONSTRAINT `FKkbiswtkoqavcv7q5oe7yskbxl` FOREIGN KEY (`owner_id`) REFERENCES `users` (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `emergency_contacts`
--

/*!40000 ALTER TABLE `emergency_contacts` DISABLE KEYS */;
/*!40000 ALTER TABLE `emergency_contacts` ENABLE KEYS */;

--
-- Table structure for table `message_media`
--

DROP TABLE IF EXISTS `message_media`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `message_media` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `file_name` varchar(255) NOT NULL,
  `file_type` varchar(255) NOT NULL,
  `thumbnail_url` varchar(255) NOT NULL,
  `uploaded_at` datetime(6) NOT NULL,
  `message_id` varchar(255) NOT NULL,
  PRIMARY KEY (`id`) /*T![clustered_index] CLUSTERED */,
  KEY `FKkppa391hy26utf8eavj5hxc9j` (`message_id`),
  CONSTRAINT `FKkppa391hy26utf8eavj5hxc9j` FOREIGN KEY (`message_id`) REFERENCES `chat_messages` (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `message_media`
--

/*!40000 ALTER TABLE `message_media` DISABLE KEYS */;
/*!40000 ALTER TABLE `message_media` ENABLE KEYS */;

--
-- Table structure for table `news`
--

DROP TABLE IF EXISTS `news`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `news` (
  `id` varchar(255) NOT NULL,
  `created_at` datetime(6) NOT NULL,
  `updated_at` datetime(6) NOT NULL,
  `author_name` varchar(255) DEFAULT NULL,
  `content` longtext NOT NULL,
  `image_urls` text DEFAULT NULL,
  `title` varchar(255) NOT NULL,
  `author_id` varchar(255) DEFAULT NULL,
  PRIMARY KEY (`id`) /*T![clustered_index] CLUSTERED */,
  KEY `FK3qvva8ftw201mxkeuirniflgb` (`author_id`),
  CONSTRAINT `FK3qvva8ftw201mxkeuirniflgb` FOREIGN KEY (`author_id`) REFERENCES `users` (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `news`
--

/*!40000 ALTER TABLE `news` DISABLE KEYS */;
/*!40000 ALTER TABLE `news` ENABLE KEYS */;

--
-- Table structure for table `notifications`
--

DROP TABLE IF EXISTS `notifications`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `notifications` (
  `id` varchar(255) NOT NULL,
  `created_at` datetime(6) NOT NULL,
  `updated_at` datetime(6) NOT NULL,
  `action_data` text DEFAULT NULL,
  `image_url` varchar(255) DEFAULT NULL,
  `is_read` bit(1) NOT NULL,
  `message` text NOT NULL,
  `title` varchar(255) NOT NULL,
  `user_id` varchar(255) DEFAULT NULL,
  PRIMARY KEY (`id`) /*T![clustered_index] CLUSTERED */,
  KEY `FK9y21adhxn0ayjhfocscqox7bh` (`user_id`),
  CONSTRAINT `FK9y21adhxn0ayjhfocscqox7bh` FOREIGN KEY (`user_id`) REFERENCES `users` (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `notifications`
--

/*!40000 ALTER TABLE `notifications` DISABLE KEYS */;
INSERT INTO `notifications` VALUES ('2be565a7-87fb-44ab-ac66-779c2401ff0d','2026-12-01 11:17:07.762509','2026-12-01 11:17:07.762509','{\"type\": \"REPORT_DETAIL\", \"payload\": {\"reportId\": \"53b3fd80-b1d9-4879-a2a6-ccf133bf2392\"}}','https://res.cloudinary.com/dcrxiky8s/image/upload/v1796098634/smartspace/sfdcoprft54pgw5suilv.jpg',0x00,'Phản ánh của bạn đã được ghi nhận và đang chờ xử lý.','Tạo phản ánh thành công','5e9f3b2c-9c78-4d2b-ad30-8cfe73df81db'),('f9bfd5f6-1581-4874-b8fc-7f5fe871a0a2','2026-12-01 11:17:07.789722','2026-12-02 15:41:37.859687','{\"type\": \"REPORT_DETAIL\", \"payload\": {\"reportId\": \"53b3fd80-b1d9-4879-a2a6-ccf133bf2392\", \"title\": \"abc\", \"status\": \"pending\", \"severity\": \"medium\", \"createdAt\": \"2026-12-01T11:17:02.39103\", \"imageUrl\": \"https://res.cloudinary.com/dcrxiky8s/image/upload/v1796098634/smartspace/sfdcoprft54pgw5suilv.jpg\", \"address\": \"abc\"}}','https://res.cloudinary.com/dcrxiky8s/image/upload/v1796098634/smartspace/sfdcoprft54pgw5suilv.jpg',0x01,'abc','Có phản ánh mới','b1815023-4ef8-4f12-9c82-0b983c139d33');
/*!40000 ALTER TABLE `notifications` ENABLE KEYS */;

--
-- Table structure for table `positions`
--

DROP TABLE IF EXISTS `positions`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `positions` (
  `id` varchar(255) NOT NULL,
  `created_at` datetime(6) NOT NULL,
  `updated_at` datetime(6) NOT NULL,
  `code` varchar(50) NOT NULL,
  `description` text DEFAULT NULL,
  `is_active` bit(1) NOT NULL,
  `name` varchar(100) NOT NULL,
  PRIMARY KEY (`id`) /*T![clustered_index] CLUSTERED */,
  UNIQUE KEY `UKdjkia0ifarv9epmv78bh62r3o` (`code`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `positions`
--

/*!40000 ALTER TABLE `positions` DISABLE KEYS */;
/*!40000 ALTER TABLE `positions` ENABLE KEYS */;

--
-- Table structure for table `report_categories`
--

DROP TABLE IF EXISTS `report_categories`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `report_categories` (
  `id` varchar(255) NOT NULL,
  `created_at` datetime(6) NOT NULL,
  `updated_at` datetime(6) NOT NULL,
  `code` varchar(50) NOT NULL,
  `default_severity` enum('critical','high','low','medium') NOT NULL,
  `description` text DEFAULT NULL,
  `display_order` int NOT NULL,
  `icon_key` varchar(50) DEFAULT NULL,
  `is_active` bit(1) NOT NULL,
  `name_en` varchar(120) NOT NULL,
  `name_vi` varchar(120) NOT NULL,
  PRIMARY KEY (`id`) /*T![clustered_index] CLUSTERED */,
  UNIQUE KEY `UKefgnh1s9xt00r9softvh4rmuo` (`code`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `report_categories`
--

/*!40000 ALTER TABLE `report_categories` DISABLE KEYS */;
INSERT INTO `report_categories` VALUES ('3d0028a0-d71c-4e90-af94-2e98d2677472','2026-12-01 10:03:50.606000','2026-12-01 10:03:50.606000','PUBLIC_ORDER','medium',NULL,5,'shield',0x01,'Public Order & Safety','Trật tự & An toàn công cộng'),('67b940bf-b712-431a-b897-04d6f8592ab2','2026-12-01 10:03:50.297022','2026-12-01 10:03:50.297022','LIGHTING_ELECTRIC','high',NULL,3,'bolt',0x01,'Lighting & Electricity','Chiếu sáng & Điện'),('7d2e5731-2c30-4782-b1f5-7070fd2db642','2026-12-01 10:03:50.002277','2026-12-01 10:03:50.002277','ENVIRONMENT','medium',NULL,1,'eco',0x01,'Environment & Waste','Môi trường & Rác thải'),('7eaf2aec-0b26-4b9f-a202-220d1000c8c3','2026-12-01 10:03:50.454612','2026-12-01 10:03:50.454612','WATER_DRAINAGE','high',NULL,4,'water_drop',0x01,'Water & Drainage','Cấp thoát nước & Ngập úng'),('a66ac68f-9ec1-481d-88c4-a55c0a713438','2026-12-01 10:03:50.151955','2026-12-01 10:03:50.151955','INFRASTRUCTURE','high',NULL,2,'construction',0x01,'Infrastructure & Roads','Hạ tầng & Đường bộ');
/*!40000 ALTER TABLE `report_categories` ENABLE KEYS */;

--
-- Table structure for table `report_category_positions`
--

DROP TABLE IF EXISTS `report_category_positions`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `report_category_positions` (
  `category_id` varchar(255) NOT NULL,
  `position_id` varchar(255) NOT NULL,
  PRIMARY KEY (`category_id`,`position_id`) /*T![clustered_index] CLUSTERED */,
  KEY `FK99ty3v2jxi664di4qc5op5bdi` (`position_id`),
  CONSTRAINT `FK99ty3v2jxi664di4qc5op5bdi` FOREIGN KEY (`position_id`) REFERENCES `positions` (`id`),
  CONSTRAINT `FK2hn4yifhvqry6x8pr3967sy7j` FOREIGN KEY (`category_id`) REFERENCES `report_categories` (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `report_category_positions`
--

/*!40000 ALTER TABLE `report_category_positions` DISABLE KEYS */;
/*!40000 ALTER TABLE `report_category_positions` ENABLE KEYS */;

--
-- Table structure for table `report_delegations`
--

DROP TABLE IF EXISTS `report_delegations`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `report_delegations` (
  `id` varchar(255) NOT NULL,
  `created_at` datetime(6) NOT NULL,
  `updated_at` datetime(6) NOT NULL,
  `completed_at` datetime(6) DEFAULT NULL,
  `expires_at` datetime(6) NOT NULL,
  `note` varchar(500) DEFAULT NULL,
  `responded_at` datetime(6) DEFAULT NULL,
  `severity` varchar(20) DEFAULT NULL,
  `status` varchar(30) NOT NULL,
  `helper_id` varchar(255) NOT NULL,
  `report_id` varchar(255) NOT NULL,
  `requester_id` varchar(255) NOT NULL,
  PRIMARY KEY (`id`) /*T![clustered_index] CLUSTERED */,
  KEY `idx_delegation_report_status` (`report_id`,`status`),
  KEY `idx_delegation_helper_status` (`helper_id`,`status`),
  KEY `idx_delegation_requester` (`requester_id`),
  KEY `idx_delegation_status_expires` (`status`,`expires_at`),
  CONSTRAINT `FK2yyrpqfy6sfdebbu55iw5g79d` FOREIGN KEY (`helper_id`) REFERENCES `users` (`id`),
  CONSTRAINT `FKnrddk8owsvie8ku67h47ktjvd` FOREIGN KEY (`report_id`) REFERENCES `reports` (`id`),
  CONSTRAINT `FKr565ydk3tca83vk8dgg4eodtp` FOREIGN KEY (`requester_id`) REFERENCES `users` (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `report_delegations`
--

/*!40000 ALTER TABLE `report_delegations` DISABLE KEYS */;
/*!40000 ALTER TABLE `report_delegations` ENABLE KEYS */;

--
-- Table structure for table `reports`
--

DROP TABLE IF EXISTS `reports`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `reports` (
  `id` varchar(255) NOT NULL,
  `created_at` datetime(6) NOT NULL,
  `updated_at` datetime(6) NOT NULL,
  `address` varchar(255) DEFAULT NULL,
  `assigned_at` datetime(6) DEFAULT NULL,
  `assignment_source` enum('AUTO','DELEGATION','MANUAL','RECOMMEND_CLICK') DEFAULT NULL,
  `deadline` datetime(6) DEFAULT NULL,
  `decision_log_id` varchar(255) DEFAULT NULL,
  `description` text DEFAULT NULL,
  `image_url` varchar(255) DEFAULT NULL,
  `image_urls` text DEFAULT NULL,
  `is_anonymous` bit(1) DEFAULT NULL,
  `is_review_resolved` bit(1) DEFAULT NULL,
  `latitude` double DEFAULT NULL,
  `location_description` text DEFAULT NULL,
  `longitude` double DEFAULT NULL,
  `rating` int DEFAULT NULL,
  `rejected_at` datetime(6) DEFAULT NULL,
  `rejected_reason` text DEFAULT NULL,
  `resolved_at` datetime(6) DEFAULT NULL,
  `resolved_image_urls` text DEFAULT NULL,
  `resolved_note` text DEFAULT NULL,
  `review_image_urls` text DEFAULT NULL,
  `review_note` text DEFAULT NULL,
  `reviewed_at` datetime(6) DEFAULT NULL,
  `severity` enum('critical','high','low','medium') DEFAULT NULL,
  `status` enum('pending','processed','processing','rejected','unknown') NOT NULL,
  `title` varchar(255) NOT NULL,
  `assigned_staff_id` varchar(255) DEFAULT NULL,
  `category_id` varchar(255) DEFAULT NULL,
  `conversation_id` varchar(255) DEFAULT NULL,
  `user_id` varchar(255) DEFAULT NULL,
  PRIMARY KEY (`id`) /*T![clustered_index] CLUSTERED */,
  KEY `idx_reports_lat_lng` (`latitude`,`longitude`),
  KEY `FKaqijr4ve8no5ss5htrkgar0ta` (`assigned_staff_id`),
  KEY `FKfbhu3raban69qm5v3hogustwd` (`category_id`),
  KEY `FK3r1pnnr44oudnh1h45icvjc25` (`conversation_id`),
  KEY `FK2o32rer9hfweeylg7x8ut8rj2` (`user_id`),
  CONSTRAINT `FKaqijr4ve8no5ss5htrkgar0ta` FOREIGN KEY (`assigned_staff_id`) REFERENCES `users` (`id`),
  CONSTRAINT `FKfbhu3raban69qm5v3hogustwd` FOREIGN KEY (`category_id`) REFERENCES `report_categories` (`id`),
  CONSTRAINT `FK3r1pnnr44oudnh1h45icvjc25` FOREIGN KEY (`conversation_id`) REFERENCES `conversations` (`id`),
  CONSTRAINT `FK2o32rer9hfweeylg7x8ut8rj2` FOREIGN KEY (`user_id`) REFERENCES `users` (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `reports`
--

/*!40000 ALTER TABLE `reports` DISABLE KEYS */;
INSERT INTO `reports` VALUES ('53b3fd80-b1d9-4879-a2a6-ccf133bf2392','2026-12-01 11:17:02.391030','2026-12-01 11:17:08.121325','abc',NULL,NULL,'2026-12-06 11:17:02.391030','4ba0af06-6cb4-4bd0-8afe-ee8066978219','ababbb','https://res.cloudinary.com/dcrxiky8s/image/upload/v1796098634/smartspace/sfdcoprft54pgw5suilv.jpg','https://res.cloudinary.com/dcrxiky8s/image/upload/v1796098634/smartspace/sfdcoprft54pgw5suilv.jpg',0x00,NULL,10.8818606,'abc',106.7643684,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,'medium','pending','abc',NULL,'3d0028a0-d71c-4e90-af94-2e98d2677472',NULL,'5e9f3b2c-9c78-4d2b-ad30-8cfe73df81db');
/*!40000 ALTER TABLE `reports` ENABLE KEYS */;

--
-- Table structure for table `sos_alerts`
--

DROP TABLE IF EXISTS `sos_alerts`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `sos_alerts` (
  `id` varchar(255) NOT NULL,
  `created_at` datetime(6) NOT NULL,
  `updated_at` datetime(6) NOT NULL,
  `accuracy` double DEFAULT NULL,
  `acknowledged_at` datetime(6) DEFAULT NULL,
  `last_location_at` datetime(6) NOT NULL,
  `latitude` double NOT NULL,
  `longitude` double NOT NULL,
  `message` varchar(500) DEFAULT NULL,
  `notified_contacts` int NOT NULL,
  `resolution` varchar(30) DEFAULT NULL,
  `resolution_note` varchar(500) DEFAULT NULL,
  `resolved_at` datetime(6) DEFAULT NULL,
  `status` varchar(20) NOT NULL,
  `acknowledged_by` varchar(255) DEFAULT NULL,
  `resolved_by` varchar(255) DEFAULT NULL,
  `user_id` varchar(255) NOT NULL,
  PRIMARY KEY (`id`) /*T![clustered_index] CLUSTERED */,
  KEY `idx_sos_user_status` (`user_id`,`status`),
  KEY `idx_sos_status_created` (`status`,`created_at`),
  KEY `FKfisf1y1jhvemd68yviuqs3v4c` (`acknowledged_by`),
  KEY `FKqk7yrop97n1r0jyg46jyc9efi` (`resolved_by`),
  CONSTRAINT `FKfisf1y1jhvemd68yviuqs3v4c` FOREIGN KEY (`acknowledged_by`) REFERENCES `users` (`id`),
  CONSTRAINT `FKqk7yrop97n1r0jyg46jyc9efi` FOREIGN KEY (`resolved_by`) REFERENCES `users` (`id`),
  CONSTRAINT `FKqhneayx47bw3smq9cuf2mqgy0` FOREIGN KEY (`user_id`) REFERENCES `users` (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `sos_alerts`
--

/*!40000 ALTER TABLE `sos_alerts` DISABLE KEYS */;
/*!40000 ALTER TABLE `sos_alerts` ENABLE KEYS */;

--
-- Table structure for table `sos_location_points`
--

DROP TABLE IF EXISTS `sos_location_points`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `sos_location_points` (
  `id` varchar(255) NOT NULL,
  `created_at` datetime(6) NOT NULL,
  `updated_at` datetime(6) NOT NULL,
  `accuracy` double DEFAULT NULL,
  `latitude` double NOT NULL,
  `longitude` double NOT NULL,
  `recorded_at` datetime(6) NOT NULL,
  `sos_alert_id` varchar(255) NOT NULL,
  PRIMARY KEY (`id`) /*T![clustered_index] CLUSTERED */,
  KEY `idx_sos_point_alert_time` (`sos_alert_id`,`recorded_at`),
  CONSTRAINT `FKlwk058i6vi5eyp0ivd0o2pm47` FOREIGN KEY (`sos_alert_id`) REFERENCES `sos_alerts` (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `sos_location_points`
--

/*!40000 ALTER TABLE `sos_location_points` DISABLE KEYS */;
/*!40000 ALTER TABLE `sos_location_points` ENABLE KEYS */;

--
-- Table structure for table `user_notification_states`
--

DROP TABLE IF EXISTS `user_notification_states`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `user_notification_states` (
  `id` varchar(255) NOT NULL,
  `created_at` datetime(6) NOT NULL,
  `updated_at` datetime(6) NOT NULL,
  `is_read` bit(1) NOT NULL,
  `notification_id` varchar(255) NOT NULL,
  `user_id` varchar(255) NOT NULL,
  PRIMARY KEY (`id`) /*T![clustered_index] CLUSTERED */,
  KEY `FKoexkimda35gca57ktnnsxx9jd` (`notification_id`),
  KEY `FKmwbbwiru40wi0j7l5nxtq9im2` (`user_id`),
  CONSTRAINT `FKoexkimda35gca57ktnnsxx9jd` FOREIGN KEY (`notification_id`) REFERENCES `notifications` (`id`),
  CONSTRAINT `FKmwbbwiru40wi0j7l5nxtq9im2` FOREIGN KEY (`user_id`) REFERENCES `users` (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `user_notification_states`
--

/*!40000 ALTER TABLE `user_notification_states` DISABLE KEYS */;
/*!40000 ALTER TABLE `user_notification_states` ENABLE KEYS */;

--
-- Table structure for table `users`
--

DROP TABLE IF EXISTS `users`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `users` (
  `id` varchar(255) NOT NULL,
  `created_at` datetime(6) NOT NULL,
  `updated_at` datetime(6) NOT NULL,
  `avatar_url` varchar(255) DEFAULT NULL,
  `base_address` varchar(255) DEFAULT NULL,
  `base_latitude` double DEFAULT NULL,
  `base_longitude` double DEFAULT NULL,
  `date_of_birth` date DEFAULT NULL,
  `email` varchar(255) DEFAULT NULL,
  `full_name` varchar(255) DEFAULT NULL,
  `gender` enum('female','male','other') DEFAULT NULL,
  `language` varchar(255) DEFAULT NULL,
  `password` varchar(255) DEFAULT NULL,
  `phone` varchar(255) DEFAULT NULL,
  `role` enum('admin','client','staff') DEFAULT NULL,
  `status` enum('active','blocked') DEFAULT NULL,
  `position_id` varchar(255) DEFAULT NULL,
  PRIMARY KEY (`id`) /*T![clustered_index] CLUSTERED */,
  KEY `idx_users_role_created_at` (`role`,`created_at`),
  UNIQUE KEY `UKrt5t35g9uapoa2ucv5t5tjkov` (`email`,`role`),
  KEY `FK6ph6xiiydudp6umjf2xckbbmi` (`position_id`),
  CONSTRAINT `FK6ph6xiiydudp6umjf2xckbbmi` FOREIGN KEY (`position_id`) REFERENCES `positions` (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `users`
--

/*!40000 ALTER TABLE `users` DISABLE KEYS */;
INSERT INTO `users` VALUES ('5e9f3b2c-9c78-4d2b-ad30-8cfe73df81db','2026-12-01 10:03:49.687156','2026-12-01 10:03:49.687156','https://ui-avatars.com/api/?name=US&background=10b981&color=fff&size=200&bold=true&font-size=0.4',NULL,NULL,NULL,NULL,'user@gmail.com','Trần Thị User','female','vi','$2a$10$8Pz96S6LA4vCQkPvNvIHn.71jWVw6aAxeKuLJ/5UzFdA.vCblJgaK','0912345678','client','active',NULL),('a17a0850-0097-428e-9f74-a7ad7a3cfcb9','2026-12-01 10:03:49.477019','2026-12-01 10:03:49.477019','https://ui-avatars.com/api/?name=ST&background=0284c7&color=fff&size=200&bold=true&font-size=0.4',NULL,NULL,NULL,NULL,'staff1@gmail.com','Nguyễn Văn Nhân Viên','male','vi','$2a$10$fe4esJ.0bYajNIobOomrbu6Syz0MAIOK0X3CVmCOWggNJ54qgO7yK','0934567890','staff','active',NULL),('b1815023-4ef8-4f12-9c82-0b983c139d33','2026-12-01 10:03:49.254929','2026-12-01 10:03:49.254929','https://ui-avatars.com/api/?name=AD&background=6366f1&color=fff&size=200&bold=true&font-size=0.4',NULL,NULL,NULL,NULL,'admin@gmail.com','Nguyễn Văn Admin','male','vi','$2a$10$kT/rQspZppii4Za1i3vA/O4vUWJPrlhhE08Ng2QEmEVW5Sf9uO8Ci','0901234567','admin','active',NULL);
/*!40000 ALTER TABLE `users` ENABLE KEYS */;
/*!40103 SET TIME_ZONE=@OLD_TIME_ZONE */;

/*!40101 SET SQL_MODE=@OLD_SQL_MODE */;
/*!40014 SET FOREIGN_KEY_CHECKS=@OLD_FOREIGN_KEY_CHECKS */;
/*!40014 SET UNIQUE_CHECKS=@OLD_UNIQUE_CHECKS */;
/*!40101 SET CHARACTER_SET_CLIENT=@OLD_CHARACTER_SET_CLIENT */;
/*!40101 SET CHARACTER_SET_RESULTS=@OLD_CHARACTER_SET_RESULTS */;
/*!40101 SET COLLATION_CONNECTION=@OLD_COLLATION_CONNECTION */;
/*!40111 SET SQL_NOTES=@OLD_SQL_NOTES */;

-- Dump completed on 2026-12-02 16:50:42
