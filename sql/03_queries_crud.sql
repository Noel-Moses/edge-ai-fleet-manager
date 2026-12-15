
-- File: 03_queries_crud.sql
-- Purpose: Demonstrate CREATE, READ, UPDATE and DELETE.


SET search_path TO fleet, public;



-- SECTION 1: CREATE OPERATIONS


-- 1.1 Register a new tenant.

INSERT INTO tenants (tenant_name, status)
VALUES ('Nairobi Smart Agriculture Ltd', 'ACTIVE')
ON CONFLICT (tenant_name) DO NOTHING
RETURNING tenant_id, tenant_name, status;


-- 1.2 Register a new engineer.


INSERT INTO engineers (first_name, last_name, email, role)
VALUES (
    'Larissa',
    'Jerop',
    'larissa.jerop@smartguardai.example',
    'FLEET_ENGINEER'
)
ON CONFLICT (email) DO NOTHING
RETURNING engineer_id, first_name, last_name, email;


-- 1.3 Register a new device.


INSERT INTO devices (
    serial_number,
    device_type_id,
    location_id,
    status
)
SELECT
    'SGAI-TEST-DEVICE-001',
    dt.device_type_id,
    l.location_id,
    'PENDING'
FROM device_types dt
CROSS JOIN locations l
WHERE dt.device_type_id = 4
  AND l.location_id = 1
ON CONFLICT (serial_number) DO NOTHING
RETURNING device_id, serial_number, status;


-- 1.4 Verify the created records.

SELECT *
FROM tenants
WHERE tenant_name = 'Nairobi Smart Agriculture Ltd';

SELECT *
FROM engineers
WHERE email = 'larissa.jerop@smartguardai.example';

SELECT *
FROM devices
WHERE serial_number = 'SGAI-TEST-DEVICE-001';



-- SECTION 2: READ OPERATIONS

-- 2.1 Retrieve all registered devices.

SELECT *
FROM devices;


-- 2.2 Retrieve active devices.

SELECT device_id, serial_number, status
FROM devices
WHERE status = 'ACTIVE';


-- 2.3 Retrieve devices by registration date.

SELECT device_id, serial_number, status, registered_at
FROM devices
ORDER BY registered_at DESC;


-- 2.4 Retrieve devices, device types, locations and tenants.

SELECT
    d.device_id,
    d.serial_number,
    dt.name AS device_type,
    l.site_name,
    l.city,
    l.country,
    t.tenant_name,
    d.status
FROM devices d
JOIN device_types dt
    ON d.device_type_id = dt.device_type_id
JOIN locations l
    ON d.location_id = l.location_id
JOIN tenants t
    ON l.tenant_id = t.tenant_id
ORDER BY d.device_id;


-- 2.5 Retrieve device deployment and model information.

SELECT
    d.device_id,
    d.serial_number,
    dep.deployment_id,
    dep.status AS deployment_status,
    m.name AS model_name,
    mv.version_label,
    dep.deployed_at
FROM devices d
LEFT JOIN deployments dep
    ON d.device_id = dep.device_id
LEFT JOIN model_versions mv
    ON dep.model_version_id = mv.model_version_id
LEFT JOIN models m
    ON mv.model_id = m.model_id
ORDER BY d.device_id;


-- 2.6 Retrieve the latest heartbeat for each device.

SELECT DISTINCT ON (h.device_id)
    h.device_id,
    d.serial_number,
    h.recorded_at,
    h.cpu_pct,
    h.memory_pct,
    h.temperature_c
FROM heartbeats h
JOIN devices d
    ON h.device_id = d.device_id
ORDER BY h.device_id, h.recorded_at DESC;


-- 2.7 Retrieve unresolved alerts.

SELECT
    a.alert_id,
    d.serial_number,
    at.name AS alert_type,
    a.raised_at
FROM alerts a
WHERE a.resolved_at IS NULL
ORDER BY a.raised_at DESC;


-- 2.8 Count devices by operational status.

SELECT
    status,
    COUNT(*) AS total_devices
FROM devices
GROUP BY status
ORDER BY total_devices DESC;


-- 2.9 Count devices at each monitoring location.

SELECT
    l.site_name,
    COUNT(d.device_id) AS total_devices
FROM locations l
LEFT JOIN devices d
    ON l.location_id = d.location_id
GROUP BY l.location_id, l.site_name
ORDER BY total_devices DESC;



-- SECTION 3: UPDATE OPERATIONS


-- 3.1 Change the test device from PENDING to ACTIVE.
-- The WHERE clause targets only the test device.

UPDATE devices
SET status = 'ACTIVE'
WHERE serial_number = 'SGAI-TEST-DEVICE-001'
  AND status = 'PENDING'
RETURNING device_id, serial_number, status;


-- 3.2 Verify the updated device.

SELECT device_id, serial_number, status
FROM devices
WHERE serial_number = 'SGAI-TEST-DEVICE-001';



-- SECTION 4: DELETE OPERATIONS


-- 4.1 Demonstrate deletion safely inside a transaction.
-- ROLLBACK restores the deleted test device.
-- No permanent deletion is made by this demonstration.

BEGIN;

DELETE FROM devices
WHERE serial_number = 'SGAI-TEST-DEVICE-001'
RETURNING device_id, serial_number, status;

ROLLBACK;


-- 4.2 Verify that the device still exists after rollback.

SELECT device_id, serial_number, status
FROM devices
WHERE serial_number = 'SGAI-TEST-DEVICE-001';



-- END OF CRUD OPERATIONS
