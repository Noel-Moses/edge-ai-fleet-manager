---Edge AI Fleet management seed sample data. nano sql/02_seed.sql
---Data Entry into Tenats table with CONFLICT

-- Includes the two tenants and five engineers already used
-- in the user's original seed file.
-- ============================================================

\set ON_ERROR_STOP on

SET search_path TO fleet;

-- The live device_types table predates the current schema file.
-- CREATE TABLE IF NOT EXISTS does not add columns to an existing
-- table, so bring the live table into line with 01_schema.sql.
ALTER TABLE Device_types
    ADD COLUMN IF NOT EXISTS manufacturer VARCHAR(150);

ALTER TABLE Device_types
    ADD COLUMN IF NOT EXISTS ram_mb INTEGER;

ALTER TABLE Device_types
    ADD COLUMN IF NOT EXISTS has_accelerator BOOLEAN;

BEGIN;

-- 1. TENANTS
INSERT INTO Tenants (tenant_name, status)
VALUES
    ('Kisumu port smart Infrastructure LTD', 'ACTIVE'),
    ('KWS Animal location Tracking system', 'ACTIVE')
ON CONFLICT (tenant_name) DO NOTHING;

-- 2. ENGINEERS
INSERT INTO Engineers (first_name, last_name, email, role)
VALUES
    ('Noel', 'Moses', 'n.m445@gmail.com', 'AI Engineer'),
    ('Kevin', 'Wainaina', 'k.m224@gmail.com', 'Data Scientist'),
    ('Grace', 'Wanjiku', 'G.k778@gmail.com', 'IoT Engineer'),
    ('Daniel', 'Oyoo', 'D.O988@gmail.com', 'Systems Administrator'),
    ('Kiptoo', 'Mutua', 'K.m909@gmail.com', 'ML Engineer')
ON CONFLICT (email) DO NOTHING;

-- 3. DEVICE TYPES
INSERT INTO Device_types (name, manufacturer, ram_mb, has_accelerator)
SELECT v.name, v.manufacturer, v.ram_mb, v.has_accelerator
FROM (VALUES
    ('AI Camera', 'LG Camera', 4590, TRUE),
    ('Environmental Sensor', 'Bosch', 2090, FALSE),
    ('Edge Gateway', 'NVIDIA', 8670, TRUE)
) AS v(name, manufacturer, ram_mb, has_accelerator)
WHERE NOT EXISTS (
    SELECT 1
    FROM Device_types dt
    WHERE dt.name = v.name
);

-- 4. MODELS
INSERT INTO Models (name, task_type)
VALUES
    ('YOLOv8n', 'OBJECT_DETECTION'),
    ('EfficientNet-B0', 'IMAGE_CLASSIFICATION')
ON CONFLICT (name) DO NOTHING;

-- 5. ALERT TYPES
INSERT INTO Alert_types (name, default_severity)
SELECT v.name, v.default_severity
FROM (VALUES
    ('CPU Threshold', 'HIGH'),
    ('Memory Threshold', 'HIGH'),
    ('Temperature Threshold', 'CRITICAL'),
    ('Inference Failure', 'MEDIUM')
) AS v(name, default_severity)
WHERE NOT EXISTS (
    SELECT 1
    FROM Alert_types at
    WHERE at.name = v.name
);

-- 6. TENANT-ENGINEER MEMBERSHIPS
INSERT INTO Tenant_Engineers
    (tenant_id, engineer_id, membership_role, membership_status)
SELECT t.tenant_id, e.engineer_id, v.membership_role, 'ACTIVE'
FROM (VALUES
    ('Kisumu port smart Infrastructure LTD', 'n.m445@gmail.com', 'ADMIN'),
    ('Kisumu port smart Infrastructure LTD', 'k.m224@gmail.com', 'ENGINEER'),
    ('Kisumu port smart Infrastructure LTD', 'G.k778@gmail.com', 'IOT_ENGINEER'),
    ('KWS Animal location Tracking system', 'G.k778@gmail.com', 'ADMIN'),
    ('KWS Animal location Tracking system', 'D.O988@gmail.com', 'ENGINEER'),
    ('KWS Animal location Tracking system', 'K.m909@gmail.com', 'ML_ENGINEER')
) AS v(tenant_name, engineer_email, membership_role)
JOIN Tenants t
    ON t.tenant_name = v.tenant_name
JOIN Engineers e
    ON e.email = v.engineer_email
WHERE NOT EXISTS (
    SELECT 1
    FROM Tenant_Engineers te
    WHERE te.tenant_id = t.tenant_id
      AND te.engineer_id = e.engineer_id
);

-- 7. LOCATIONS
INSERT INTO Locations
    (site_name, city, country, latitude, longitude, tenant_id)
SELECT v.site_name, v.city, v.country,
       v.latitude, v.longitude, t.tenant_id
FROM (VALUES
    ('Kisumu Port Monitoring Station', 'Kisumu', 'Kenya',
     -0.091700, 34.768000, 'Kisumu port smart Infrastructure LTD'),
    ('Kisumu CBD Smart Hub', 'Kisumu', 'Kenya',
     -0.102200, 34.761700, 'Kisumu port smart Infrastructure LTD'),
    ('KWS Nairobi Monitoring Centre', 'Nairobi', 'Kenya',
     -1.286389, 36.817223, 'KWS Animal location Tracking system'),
    ('Tsavo East Wildlife Station', 'Voi', 'Kenya',
     -3.396000, 38.460000, 'KWS Animal location Tracking system')
) AS v(site_name, city, country, latitude, longitude, tenant_name)
JOIN Tenants t
    ON t.tenant_name = v.tenant_name
WHERE NOT EXISTS (
    SELECT 1
    FROM Locations l
    WHERE l.site_name = v.site_name
      AND l.tenant_id = t.tenant_id
);

-- 8. MODEL VERSIONS
INSERT INTO Model_versions
    (model_id, version_label, framework, size_mb,
     validation_accuracy, released_at)
SELECT m.model_id, v.version_label, v.framework,
       v.size_mb, v.validation_accuracy, v.released_at
FROM (VALUES
    ('YOLOv8n', '1.0', 'PyTorch', 12.50, 0.9123,
     TIMESTAMPTZ '2026-02-15 08:00:00+00'),
    ('YOLOv8n', '1.1', 'PyTorch', 13.55, 0.9294,
     TIMESTAMPTZ '2026-05-14 11:00:00+00'),
    ('EfficientNet-B0', '1.0', 'TensorFlow', 20.90, 0.9676,
     TIMESTAMPTZ '2026-06-10 22:00:00+00')
) AS v(model_name, version_label, framework, size_mb,
       validation_accuracy, released_at)
JOIN Models m
    ON m.name = v.model_name
WHERE NOT EXISTS (
    SELECT 1
    FROM Model_versions mv
    WHERE mv.model_id = m.model_id
      AND mv.version_label = v.version_label
);

-- 9. ALERT RULES
INSERT INTO Alert_rules
    (alert_type_id, tenant_id, device_type_id, rule_name,
     metric_name, comparison_operator, threshold_value,
     threshold_unit, evaluation_window_seconds, severity, created_by)
SELECT at.alert_type_id, t.tenant_id, dt.device_type_id,
       v.rule_name, v.metric_name, v.comparison_operator,
       v.threshold_value, v.threshold_unit,
       v.evaluation_window_seconds, v.severity, e.engineer_id
FROM (VALUES
    ('CPU Threshold', 'Kisumu port smart Infrastructure LTD',
     'AI Camera', 'High CPU Usage', 'cpu_pct', 'GT',
     89.0, '%', 60, 'HIGH', 'n.m445@gmail.com'),
    ('Memory Threshold', 'Kisumu port smart Infrastructure LTD',
     'Edge Gateway', 'High Memory Usage', 'memory_pct', 'GT',
     90.0, '%', 60, 'HIGH', 'k.m224@gmail.com'),
    ('Temperature Threshold', 'KWS Animal location Tracking system',
     'Environmental Sensor', 'High Device Temperature',
     'temperature_c', 'GT', 80.0, 'C', 120, 'CRITICAL',
     'G.k778@gmail.com'),
    ('Inference Failure', 'KWS Animal location Tracking system',
     'AI Camera', 'Low Inference Confidence', 'confidence', 'LT',
     0.50, 'score', 60, 'MEDIUM', 'K.m909@gmail.com')
) AS v(alert_type_name, tenant_name, device_type_name,
       rule_name, metric_name, comparison_operator, threshold_value,
       threshold_unit, evaluation_window_seconds, severity, creator_email)
JOIN Alert_types at
    ON at.name = v.alert_type_name
JOIN Tenants t
    ON t.tenant_name = v.tenant_name
JOIN Device_types dt
    ON dt.name = v.device_type_name
JOIN Engineers e
    ON e.email = v.creator_email
WHERE NOT EXISTS (
    SELECT 1
    FROM Alert_rules ar
    WHERE ar.rule_name = v.rule_name
      AND ar.tenant_id = t.tenant_id
);

-- 10. DEVICES
INSERT INTO Devices (serial_number, device_type_id, location_id, status)
SELECT v.serial_number, dt.device_type_id, l.location_id, 'ACTIVE'
FROM (VALUES
    ('KIS-PORT-CAM-001', 'AI Camera', 'Kisumu Port Monitoring Station'),
    ('KIS-CBD-GTW-001', 'Edge Gateway', 'Kisumu CBD Smart Hub'),
    ('KWS-TSV-CAM-001', 'AI Camera', 'Tsavo East Wildlife Station'),
    ('KWS-TSV-SEN-001', 'Environmental Sensor', 'Tsavo East Wildlife Station'),
    ('KWS-NAI-GTW-001', 'Edge Gateway', 'KWS Nairobi Monitoring Centre')
) AS v(serial_number, device_type_name, site_name)
JOIN Device_types dt
    ON dt.name = v.device_type_name
JOIN Locations l
    ON l.site_name = v.site_name
WHERE NOT EXISTS (
    SELECT 1
    FROM Devices d
    WHERE d.serial_number = v.serial_number
);

-- 11. DEVICE LOCATION HISTORY
INSERT INTO Device_location_history
    (device_id, location_id, valid_from, changed_by, changed_reason)
SELECT d.device_id, l.location_id,
       TIMESTAMPTZ '2026-12-01 08:30:00+00',
       e.engineer_id, 'Initial device registration'
FROM (VALUES
    ('KIS-PORT-CAM-001', 'Kisumu Port Monitoring Station', 'n.m445@gmail.com'),
    ('KIS-CBD-GTW-001', 'Kisumu CBD Smart Hub', 'k.m224@gmail.com'),
    ('KWS-TSV-CAM-001', 'Tsavo East Wildlife Station', 'G.k778@gmail.com'),
    ('KWS-TSV-SEN-001', 'Tsavo East Wildlife Station', 'D.O988@gmail.com'),
    ('KWS-NAI-GTW-001', 'KWS Nairobi Monitoring Centre', 'K.m909@gmail.com')
) AS v(serial_number, site_name, engineer_email)
JOIN Devices d
    ON d.serial_number = v.serial_number
JOIN Locations l
    ON l.site_name = v.site_name
JOIN Engineers e
    ON e.email = v.engineer_email
WHERE NOT EXISTS (
    SELECT 1
    FROM Device_location_history h
    WHERE h.device_id = d.device_id
      AND h.valid_to IS NULL
);

-- 12. DEPLOYMENTS
INSERT INTO Deployments
    (device_id, model_version_id, deployed_by, deployed_at, status)
SELECT d.device_id, mv.model_version_id, e.engineer_id,
       TIMESTAMPTZ '2026-12-05 10:00:00+00', 'ACTIVE'
FROM (VALUES
    ('KIS-PORT-CAM-001', 'YOLOv8n', '1.1', 'n.m445@gmail.com'),
    ('KIS-CBD-GTW-001', 'YOLOv8n', '1.0', 'k.m224@gmail.com'),
    ('KWS-TSV-CAM-001', 'YOLOv8n', '1.1', 'G.k778@gmail.com'),
    ('KWS-TSV-SEN-001', 'EfficientNet-B0', '1.0', 'D.O988@gmail.com'),
    ('KWS-NAI-GTW-001', 'EfficientNet-B0', '1.0', 'K.m909@gmail.com')
) AS v(serial_number, model_name, version_label, engineer_email)
JOIN Devices d
    ON d.serial_number = v.serial_number
JOIN Models m
    ON m.name = v.model_name
JOIN Model_versions mv
    ON mv.model_id = m.model_id
   AND mv.version_label = v.version_label
JOIN Engineers e
    ON e.email = v.engineer_email
WHERE NOT EXISTS (
    SELECT 1
    FROM Deployments dep
    WHERE dep.device_id = d.device_id
      AND dep.status = 'ACTIVE'
);

-- 13. HEARTBEATS
INSERT INTO Heartbeats
    (device_id, recorded_at, cpu_pct, memory_pct, temperature_c)
SELECT d.device_id, v.recorded_at, v.cpu_pct, v.memory_pct, v.temperature_c
FROM (VALUES
    ('KIS-PORT-CAM-001', TIMESTAMPTZ '2026-12-14 08:00:00+00', 93.0, 82.0, 62.0),
    ('KIS-PORT-CAM-001', TIMESTAMPTZ '2026-12-14 09:00:00+00', 89.5, 83.0, 63.0),
    ('KIS-CBD-GTW-001', TIMESTAMPTZ '2026-12-14 08:00:00+00', 65.0, 92.0, 58.0),
    ('KWS-TSV-CAM-001', TIMESTAMPTZ '2026-12-14 08:00:00+00', 70.0, 78.0, 66.0),
    ('KWS-TSV-SEN-001', TIMESTAMPTZ '2026-12-14 08:00:00+00', 60.0, 80.0, 82.0),
    ('KWS-NAI-GTW-001', TIMESTAMPTZ '2026-12-14 08:00:00+00', 50.0, 70.0, 48.0)
) AS v(serial_number, recorded_at, cpu_pct, memory_pct, temperature_c)
JOIN Devices d
    ON d.serial_number = v.serial_number
WHERE NOT EXISTS (
    SELECT 1
    FROM Heartbeats h
    WHERE h.device_id = d.device_id
      AND h.recorded_at = v.recorded_at
);

-- 14. DEPLOYMENT LOGS
INSERT INTO Deployment_logs
    (deployment_id, performed_by, event_type, status, message, details)
SELECT dep.deployment_id, dep.deployed_by,
       'MODEL_DEPLOYMENT', 'SUCCESS',
       'AI model deployed successfully',
       '{"environment":"edge","method":"automated"}'::jsonb
FROM Deployments dep
WHERE NOT EXISTS (
    SELECT 1
    FROM Deployment_logs dl
    WHERE dl.deployment_id = dep.deployment_id
      AND dl.event_type = 'MODEL_DEPLOYMENT'
);

-- 15. INFERENCE EVENTS
INSERT INTO Inference_events
    (deployment_id, occurred_at, latency_ms,
     confidence, predicted_label, payload)
SELECT dep.deployment_id, v.occurred_at, v.latency_ms,
       v.confidence, v.predicted_label, v.payload::jsonb
FROM (VALUES
    ('KIS-PORT-CAM-001', TIMESTAMPTZ '2026-12-14 08:05:00+00',
     56, 0.9480, 'Vehicle detected', '{"objects":3}'),
    ('KIS-PORT-CAM-001', TIMESTAMPTZ '2026-12-14 08:10:00+00',
     49, 0.9210, 'Pedestrian detected', '{"objects":1}'),
    ('KWS-TSV-CAM-001', TIMESTAMPTZ '2026-12-14 08:15:00+00',
     64, 0.4350, 'Uncertain classification', '{"objects":2}'),
    ('KWS-NAI-GTW-001', TIMESTAMPTZ '2026-12-14 08:20:00+00',
     78, 0.9067, 'Animal detected', '{"objects":1}')
) AS v(serial_number, occurred_at, latency_ms,
       confidence, predicted_label, payload)
JOIN Devices d
    ON d.serial_number = v.serial_number
JOIN Deployments dep
    ON dep.device_id = d.device_id
   AND dep.status = 'ACTIVE'
WHERE NOT EXISTS (
    SELECT 1
    FROM Inference_events ie
    WHERE ie.deployment_id = dep.deployment_id
      AND ie.occurred_at = v.occurred_at
);

-- 16a. ALERTS TRIGGERED BY HEARTBEATS
INSERT INTO Alerts
    (device_id, alert_type_id, raised_at, rule_id,
     triggering_heartbeat_id)
SELECT d.device_id, at.alert_type_id, v.raised_at,
       ar.rule_id, h.heartbeat_id
FROM (VALUES
    ('KIS-PORT-CAM-001', 'CPU Threshold', 'High CPU Usage',
     TIMESTAMPTZ '2026-12-14 08:00:00+00'),
    ('KIS-CBD-GTW-001', 'Memory Threshold', 'High Memory Usage',
     TIMESTAMPTZ '2026-12-14 08:00:00+00'),
    ('KWS-TSV-SEN-001', 'Temperature Threshold', 'High Device Temperature',
     TIMESTAMPTZ '2026-12-14 08:00:00+00')
) AS v(serial_number, alert_type_name, rule_name, raised_at)
JOIN Devices d
    ON d.serial_number = v.serial_number
JOIN Locations l
    ON l.location_id = d.location_id
JOIN Alert_types at
    ON at.name = v.alert_type_name
JOIN Alert_rules ar
    ON ar.rule_name = v.rule_name
   AND ar.tenant_id = l.tenant_id
JOIN Heartbeats h
    ON h.device_id = d.device_id
   AND h.recorded_at = v.raised_at
WHERE NOT EXISTS (
    SELECT 1
    FROM Alerts a
    WHERE a.device_id = d.device_id
      AND a.alert_type_id = at.alert_type_id
      AND a.raised_at = v.raised_at
);

-- 16b. ALERT TRIGGERED BY AN INFERENCE EVENT
INSERT INTO Alerts
    (device_id, alert_type_id, raised_at, rule_id,
     triggering_event_id)
SELECT d.device_id, at.alert_type_id, ie.occurred_at,
       ar.rule_id, ie.event_id
FROM Devices d
JOIN Locations l
    ON l.location_id = d.location_id
JOIN Deployments dep
    ON dep.device_id = d.device_id
   AND dep.status = 'ACTIVE'
JOIN Inference_events ie
    ON ie.deployment_id = dep.deployment_id
   AND ie.predicted_label = 'Uncertain classification'
JOIN Alert_types at
    ON at.name = 'Inference Failure'
JOIN Alert_rules ar
    ON ar.rule_name = 'Low Inference Confidence'
   AND ar.tenant_id = l.tenant_id
WHERE d.serial_number = 'KWS-TSV-CAM-001'
  AND NOT EXISTS (
      SELECT 1
      FROM Alerts a
      WHERE a.device_id = d.device_id
        AND a.alert_type_id = at.alert_type_id
        AND a.raised_at = ie.occurred_at
  );

-- 17. AUDIT LOGS
INSERT INTO Audit_logs
    (tenant_id, engineer_id, actor_type, action,
     entity_type, entity_id, after_data, request_id)
SELECT t.tenant_id, e.engineer_id, 'ENGINEER',
       'DEVICE_REGISTERED', 'DEVICE', d.device_id,
       jsonb_build_object(
           'serial_number', d.serial_number,
           'status', d.status
       ),
       v.request_id::uuid
FROM (VALUES
    ('KIS-PORT-CAM-001', 'n.m445@gmail.com',
     'Kisumu port smart Infrastructure LTD',
     '11111111-1111-4111-8111-111111111111'),
    ('KWS-TSV-SEN-001', 'G.k778@gmail.com',
     'KWS Animal location Tracking system',
     '22222222-2222-4222-8222-222222222222')
) AS v(serial_number, engineer_email, tenant_name, request_id)
JOIN Devices d
    ON d.serial_number = v.serial_number
JOIN Engineers e
    ON e.email = v.engineer_email
JOIN Tenants t
    ON t.tenant_name = v.tenant_name
WHERE NOT EXISTS (
    SELECT 1
    FROM Audit_logs al
    WHERE al.request_id = v.request_id::uuid
);

COMMIT;
