--File: 04_queries_advanced.sql
--Purpose: Advanced SQL analytics and reporting

SET search_path TO fleet, public;


--SECTION 1 COMMON TABLE EXPRESSIONS

--Tenant fleet summary (CTEs)

WITH device_summary AS (
    SELECT
       l.tenant_id,
       COUNT(d.device_id) AS total_devices
    FROM locations l
    LEFT JOIN devices d
        ON l.location_id = d.location_id
    GROUP BY l.tenant_id
),

deployment_summary AS (
     SELECT
         l.tenant_id,
         COUNT(dep.deployment_id) AS total_deployments
     FROM locations l
     JOIN devices d
         ON l.location_id = d.location_id
     LEFT JOIN deployments dep
         ON d.device_id = dep.device_id
     GROUP BY l.tenant_id
)
SELECT
    t.tenant_name,
    COALESCE(ds.total_devices,0) AS total_devices,
    COALESCE(dp.total_deployments,0) AS total_deployments
FROM fleet.tenants AS t
LEFT JOIN device_summary ds
    ON t.tenant_id = ds.tenant_id
LEFT JOIN deployment_summary dp
    ON t.tenant_id = dp.tenant_id
ORDER BY total_devices DESC;

--Find devices with no recorded heartbeat

SELECT
   d.device_id,
   d.serial_number,
   d.status
FROM devices d
WHERE NOT EXISTS (
    SELECT 1
    FROM heartbeats h
    WHERE h.device_id = d.device_id
);


--Section 2: WINDOW FUNCTIONS


--Ranking devices by their latest CPU usage

WITH ranked_heartbeats AS (
   SELECT
       h.device_id,
       h.cpu_pct,
       h.memory_pct,
       h.recorded_at,
       ROW_NUMBER() OVER (
          PARTITION BY h.device_id
          ORDER BY h.recorded_at DESC
        ) AS reading_rank
    FROM heartbeats h
)
SELECT
    d.serial_number,
    rh.cpu_pct,
    rh.memory_pct,
    rh.recorded_at,
    RANK() OVER (
        ORDER BY rh.cpu_pct DESC

     ) AS cpu_usage_rank
FROM ranked_heartbeats rh
JOIN devices d
    ON rh.device_id = d.device_id
WHERE rh.reading_rank = 1
ORDER BY cpu_usage_rank;

--2.2 Calculating average cpu usage.
-- Each result uses the current and previous readings.

SELECT
   device_id,
   recorded_at,
   cpu_pct,
   ROUND(
       AVG(cpu_pct) OVER (
          PARTITION BY device_id
          ORDER BY recorded_at
          ROWS BETWEEN 2 PRECEDING AND CURRENT ROW
       ),
       2
  ) AS rolling_avg_cpu
FROM heartbeats
ORDER BY device_id, recorded_at;

--Ranking models by validation accuracy

SELECT
   m.name AS model_name,
   mv.version_label,
   mv.validation_accuracy,
   DENSE_RANK() OVER (
       PARTITION BY m.model_id
       ORDER BY mv.validation_accuracy DESC NULLS LAST
) AS accuracy_rank
FROM models m
JOIN model_versions mv
    ON m.model_id = mv.model_id
ORDER BY m.name, accuracy_rank;

--SECTION 3 BUSINESS AND AGGREGATION REPORTING

--3.1 Calculating average device CPU, memory and temperature


SELECT
   d.serial_number,
   COUNT(h.heartbeat_id) AS heartbeat_count,
   ROUND(AVG(h.cpu_pct),2) AS average_cpu,
   ROUND(AVG(h.memory_pct),2) AS average_memory,
   ROUND(AVG(h.temperature_c),2) AS average_temperature
FROM devices d
LEFT JOIN heartbeats h
    ON d.device_id = h.device_id
GROUP BY d.device_id, d.serial_number
ORDER BY average_cpu DESC NULLS LAST;

--3.2 Analysing inference performance by model deployed

SELECT
    m.name AS model_name,
    COUNT(ie.event_id) AS total_inferences,
    ROUND(AVG(ie.latency_ms), 2) AS average_latency_ms,
    ROUND(AVG(ie.confidence), 4) AS average_confidence
FROM inference_events ie
JOIN deployments dep
    ON ie.deployment_id = dep.deployment_id
JOIN model_versions mv
    ON dep.model_version_id = mv.model_version_id
JOIN models m
    ON mv.model_id = m.model_id
GROUP BY m.model_id, m.name
ORDER BY average_latency_ms ASC;


--3.3 Counting alerts by alert type and their severity

SELECT
    at.name AS alert_type,
    at.default_severity,
    COUNT(a.alert_id) AS total_alerts,
    COUNT(a.alert_id) FILTER (
        WHERE a.resolved_at IS NULL
    ) AS unresolved_alerts
FROM alert_types at
LEFT JOIN alerts a
    ON at.alert_type_id = a.alert_type_id
GROUP BY at.alert_type_id, at.name, at.default_severity
ORDER BY total_alerts DESC;


--3.4 Calculating deployment succes and failure

SELECT
    status,
    COUNT(*) AS deployment_count
FROM deployments
GROUP BY status
ORDER BY deployment_count DESC;


-- SECTION 4: SUBQUERIES


--4.1 Finding the cpu that exceeds overal

SELECT
    d.serial_number,
    h.cpu_pct,
    h.recorded_at
FROM heartbeats h
JOIN devices d
    ON h.device_id = d.device_id
WHERE h.cpu_pct > (
    SELECT AVG(cpu_pct)
    FROM heartbeats
)
ORDER BY h.cpu_pct DESC;


--4.2 Finding models with above-average accuracy
SELECT
    m.name,
    mv.version_label,
    mv.validation_accuracy
FROM models m
JOIN model_versions mv
    ON m.model_id = mv.model_id
WHERE mv.validation_accuracy > (
    SELECT AVG(validation_accuracy)
    FROM model_versions
    WHERE validation_accuracy IS NOT NULL
)
ORDER BY mv.validation_accuracy DESC;


-- SECTION 5 : MULTITABLE OPERATION REPORT

-- 5.1 Fleet overview connecting devices, locations, tenants,
-- deployments, models and engineers

SELECT
    t.tenant_name,
    l.site_name,
    d.serial_number,
    d.status AS device_status,
    m.name AS model_name,
    dep.status AS deployment_status,
    e.first_name || ' ' || e.last_name AS deployed_by
FROM devices d
JOIN locations l
    ON d.location_id = l.location_id
JOIN tenants t
    ON l.tenant_id = t.tenant_id
LEFT JOIN deployments dep
    ON d.device_id = dep.device_id
LEFT JOIN model_versions mv
    ON dep.model_version_id = mv.model_version_id
LEFT JOIN models m
    ON mv.model_id = m.model_id
LEFT JOIN engineers e
    ON dep.deployed_by = e.engineer_id
ORDER BY t.tenant_name, d.serial_number;
