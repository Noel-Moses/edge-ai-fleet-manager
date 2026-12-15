--Transaction Triggers
--PURPOSE: TRANSACTION MANAGEMENT AND AUTOMATED AUDITING

--1 TRANSACTION MANAGEMENT

BEGIN;

-- Changing test device status temporarily

UPDATE fleet.devices
SET status = 'MAINTENANCE'
WHERE serial_number = 'SGAI-TEST-DEVICE-001';

--Save point
SAVEPOINT before_second_update;

--Another change
UPDATE fleet.devices
SET status = 'SUSPENDED'
WHERE serial_number = 'SGAI-TEST-DEVICE-001';

--Undo the second update
ROLLBACK TO SAVEPOINT before_second_update;

--Confirmation of Rollback
SELECT device_id, serial_number, status
FROM fleet.devices
WHERE serial_number = 'SGAI-TEST-DEVICE-001';

--Reverse the transaction
ROLLBACK;


--2 CREATE AN AUDIT TRIGER FUNCTION

CREATE OR REPLACE FUNCTION fleet.log_device_update()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_tenant_id BIGINT;
BEGIN

   --Do not run updates that do dont change a tuple
    IF OLD IS NOT DISTINCT FROM NEW THEN
       RETURN NEW;
    END IF;

      --Locate the tenant that has the device's location
      SELECT tenant_id
      INTO v_tenant_id
      FROM fleet.locations
      WHERE location_id = NEW.location_id;




     --Insert the change to the audit log
      INSERT INTO fleet.audit_logs (
          tenant_id,
          engineer_id,
          actor_type,
          action,
          entity_type,
          entity_id,
          before_data,
          after_data
     )
     VALUES (
       v_tenant_id,
       NULL,
       'SYSTEM',
       'DEVICE_UPDATED',
       'devices',
       NEW.device_id,
       to_jsonb(OLD),
       to_jsonb(NEW)
     );

     RETURN NEW;
  END;
  $$;


--3 CREATING THE DEVICE UPDATE TRIGGER

DROP TRIGGER IF EXISTS trg_sg_audit_device_update
ON fleet.devices;
CREATE TRIGGER trg_sg_audit_device_update
AFTER UPDATE ON fleet.devices
FOR EACH ROW
EXECUTE FUNCTION fleet.log_device_update();


--4 TEST THE AUDIT TRIGGER

--Moving the test to maintenance
UPDATE fleet.devices
SET status = 'MAINTENANCE'
WHERE serial_number = 'SGAI-TEST-DEVICE-001'
   AND status = 'ACTIVE';

-- Restoring the original status
UPDATE fleet.devices
SET status = 'ACTIVE'
WHERE serial_number = 'SGAI-TEST-DEVICE-001'
  AND status = 'MAINTENANCE';


-- 5. VERIFICATION OF THE DEVICE STATUS

SELECT
   device_id,
   serial_number,
   status
FROM fleet.devices
WHERE serial_number = 'SGAI-TEST-DEVICE-001';


-- 6. VERIFICATION OF AUDIT RECORDS
SELECT
   audit_id,
   tenant_id,
   actor_type,
   action,
   entity_type,
   entity_id,
   before_data ->> 'status' AS previous_status,
   after_data ->> 'status' AS new_status,
   occured_at
FROM fleet.audit_logs
WHERE entity_type = 'devices'
  AND entity_id = (
      SELECT device_id
      FROM fleet.devices
      WHERE serial_number = 'SGAI-TEST-DEVICE-001'
)
ORDER BY occured_at DESC, audit_id DESC;

-- 7 VERIFICATION OF THE TRIGGER EXISTS

SELECT
   trigger_name,
   event_manipulation,
   action_timing,
   event_object_table
FROM information_schema.triggers
WHERE trigger_schema = 'fleet'
  AND trigger_name = 'trg_sg_audit_device_update';
