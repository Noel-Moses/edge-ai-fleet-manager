--File 5 Optimization

SET search_path TO fleet, public;

--Creating Table Indexes

--Aid in finding locations belonging to particular tenant

CREATE INDEX IF NOT EXISTS idx_locations_tenant_id
ON fleet.locations (tenant_id);

--Join Devices to there locations
CREATE INDEX IF NOT EXISTS idx_devices_location_id
ON fleet.devices (location_id);

--Retrieve a device's deployment history
CREATE INDEX IF NOT EXISTS idx_deployments_device_deployed_at
ON fleet.deployments (device_id, deployed_at DESC);

--Retrieve unresloved alerts for devices with latest alerts
CREATE INDEX IF NOT EXISTS idx_alerts_unresloved_device_raised_at
ON fleet.alerts (device_id, raised_at DESC)
WHERE resolved_at IS NULL;


--2. UPDATE TABLE STATISTICS
--Postgresql uses statistics to choose effiecient query plans
ANALYZE fleet.locations;
ANALYZE fleet.devices;
ANALYZE fleet.heartbeats;
ANALYZE fleet.deployments;
ANALYZE fleet.alerts;


--3 REVIEW EXISTING INDEXES

SELECT
   tablename,
   indexname,
   indexdef
FROM pg_indexes
WHERE schemaname = 'fleet'
ORDER BY tablename, indexname;

--4 QUERY PERFOMANCE ANALYSIS

-- 4.1 Retrieve the latest heartbeat for each device

EXPLAIN (ANALYZE, BUFFERS)
SELECT DISTINCT ON (device_id)
     device_id,
     recorded_at,
     cpu_pct,
     memory_pct,
     temperature_c
FROM fleet.heartbeats
ORDER BY device_id, recorded_at DESC;

--4.2 Retrive unresolved alerts

EXPLAIN (ANALYZE, BUFFERS)
SELECT
   alert_id,
   device_id,
   alert_type_id,
   raised_at
FROM fleet.alerts
WHERE resolved_at IS NULL
ORDER BY device_id, raised_at DESC;


--4.3 Retrieve deployment history by device
EXPLAIN (ANALYZE, BUFFERS)
SELECT
    deployment_id,
    device_id,
    model_version_id,
    status,
    deployed_at
FROM fleet.deployments
WHERE device_id IS NOT NULL
ORDER BY device_id, deployed_at DESC;

--4.4Count devices belonging to each tenant
EXPLAIN (ANALYZE, BUFFERS)
SELECT
   l.tenant_id,
   COUNT(d.device_id) AS total_devices
FROM fleet.locations AS l
LEFT JOIN fleet.devices AS d
    ON d.location_id = l.location_id
GROUP BY l.tenant_id
ORDER BY l.tenant_id;


--5 REVIEW OF STATISTICS
SELECT
   relname AS table_name,
   n_live_tup AS estimated_live_rows,
   n_dead_tup AS estimated_dead_rows,
FROM pg_stat_user_tables
WHERE schemaname = 'fleet'
ORDER BY n_live_tup DESC;
