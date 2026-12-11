CREATE TABLE IF NOT EXISTS Tenants (
   tenant_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
   tenant_name VARCHAR(200) UNIQUE NOT NULL,
   status VARCHAR(30) DEFAULT 'ACTIVE' 

         CHECK(status IN ('ACTIVE','SUSPENDED', 'CLOSED')),
   created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
   updated_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS  Engineers (
    engineer_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    first_name VARCHAR(100),
    last_name VARCHAR(100),
    email VARCHAR(320) UNIQUE NOT NULL,
    role VARCHAR(100)
);

CREATE TABLE IF NOT EXISTS  Device_types (
  device_type_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  name VARCHAR(150),
  manufacturer VARCHAR(150),
  ram_mb INT,
  has_accelerator BOOL
);

CREATE TABLE IF NOT EXISTS  Models (
  model_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  name VARCHAR(200) UNIQUE NOT NULL,
  task_type VARCHAR(100)

);

CREATE TABLE IF NOT EXISTS Alert_types (
  alert_type_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  name VARCHAR(150),
  default_severity VARCHAR(50) NOT NULL
       CHECK (default_severity IN ('LOW', 'MEDIUM', 'HIGH','CRITICAL'))
);

CREATE TABLE IF NOT EXISTS  Tenant_Engineers (
  tenant_id BIGINT NOT NULL,
  engineer_id BIGINT NOT NULL,
  membership_role VARCHAR(50) NOT NULL,
  membership_status VARCHAR(30) DEFAULT 'ACTIVE'
     CHECK(membership_status IN ('ACTIVE','SUSPENDED', 'REVOKED')) NOT NULL,

  joined_at TIMESTAMPTZ DEFAULT CURRENT_TIMESTAMP NOT NULL,

  PRIMARY KEY(tenant_id, engineer_id),
   
   FOREIGN KEY (tenant_id) REFERENCES Tenants(tenant_id),
   
   FOREIGN KEY (engineer_id) REFERENCES Engineers(engineer_id)

);


CREATE TABLE IF NOT EXISTS  Locations (
 location_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
 site_name VARCHAR(200),
 city VARCHAR(100),
 country VARCHAR(100),
 latitude DECIMAL(9,6),
 longitude DECIMAL(9,6),
 
 tenant_id BIGINT NOT NULL
    REFERENCES Tenants(tenant_id)
);

CREATE TABLE IF NOT EXISTS  Model_versions (
  model_version_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  model_id BIGINT NOT NULL
      REFERENCES Models(model_id),
  
  version_label VARCHAR(100) NOT NULL,
  framework VARCHAR(100),
  size_mb DECIMAL(10,2),
  validation_accuracy DECIMAL(5,4),
  released_at TIMESTAMPTZ,

  UNIQUE (model_id, version_label)
);

CREATE TABLE IF NOT EXISTS Audit_logs (
 audit_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
 tenant_id BIGINT
    REFERENCES Tenants(tenant_id),
  
  engineer_id BIGINT
    REFERENCES Engineers(engineer_id),

  actor_type VARCHAR(30) NOT NULL
     CHECK(actor_type IN('ENGINEER', 'SERVICE', 'SYSTEM')),

  action VARCHAR(100) NOT NULL,
  entity_type VARCHAR(100) NOT NULL,
  entity_id BIGINT NOT NULL,
  before_data JSONB,
  after_data JSONB,
  request_id UUID,
  occured_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
  CHECK(actor_type <> 'ENGINEER' OR engineer_id IS NOT NULL)

);

CREATE TABLE IF NOT EXISTS Alert_rules (
  rule_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  alert_type_id BIGINT NOT NULL
    REFERENCES Alert_types(alert_type_id),
  
  tenant_id BIGINT 
    REFERENCES Tenants(tenant_id),
  
  device_type_id BIGINT NOT NULL
    REFERENCES Device_types(device_type_id),
  
  rule_name VARCHAR(200) NOT NULL,
  metric_name VARCHAR(100) NOT NULL,
  comparison_operator VARCHAR(20) NOT NULL
     CHECK(comparison_operator IN ('GT', 'GTE', 'LT', 'LTE', 'EQ', 'NE')),
   
   threshold_value NUMERIC(18,4) NOT NULL,
   threshold_unit VARCHAR(30),
   evaluation_window_seconds INTEGER NOT NULL DEFAULT 60
      CHECK(evaluation_window_seconds > 0),

   severity VARCHAR(50) NOT NULL
       CHECK(severity IN ('LOW','MEDIUM','HIGH', 'CRITICAL')),
   
   is_enabled BOOLEAN NOT NULL DEFAULT TRUE,
   created_by BIGINT NOT NULL
      REFERENCES Engineers(engineer_id),
   
   created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
   updated_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP

);

CREATE TABLE IF NOT EXISTS Devices (
  device_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  serial_number VARCHAR(200) NOT NULL UNIQUE,
  device_type_id BIGINT NOT NULL
      REFERENCES Device_types(device_type_id),

  location_id BIGINT NOT NULL
      REFERENCES Locations(location_id),
  
  status VARCHAR(50) NOT NULL DEFAULT 'PENDING'
      CHECK(status IN (

           'PENDING',
            'ACTIVE',
             'MAINTENANCE',
              'SUSPENDED',
               'DECOMMISSIONED'
        )),

  registered_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP

);

CREATE TABLE IF NOT EXISTS Device_location_history (
  history_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  device_id BIGINT NOT NULL
     REFERENCES Devices(device_id),
  
  location_id BIGINT NOT NULL
     REFERENCES Locations(location_id),

  valid_from TIMESTAMPTZ NOT NULL,
  valid_to TIMESTAMPTZ,
  changed_by BIGINT
     REFERENCES Engineers(engineer_id),
  
  changed_reason VARCHAR(500),
  created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CHECK(valid_to IS NULL OR valid_to >= valid_from)

);

CREATE UNIQUE INDEX IF NOT EXISTS
  idx_device_location_history_one_current
ON Device_location_history(device_id)
WHERE valid_to IS NULL;

CREATE TABLE IF NOT EXISTS Deployments (
  deployment_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  device_id BIGINT NOT NULL
     REFERENCES Devices(device_id),
  
  model_version_id BIGINT NOT NULL
     REFERENCES Model_versions(model_version_id),

  deployed_by BIGINT NOT NULL
     REFERENCES Engineers(engineer_id),
  
  deployed_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
  ended_at TIMESTAMPTZ,

  status VARCHAR(50) NOT NULL DEFAULT 'PENDING'
      CHECK (status IN ('PENDING','ACTIVE','FAILED','SUPERSEDED', 'ROLLED_BACK', 'CANCELLED')),

  CHECK(ended_at IS NULL OR ended_at >= deployed_at),
  CHECK(status <> 'ACTIVE' OR ended_at IS NULL)

);

CREATE UNIQUE INDEX IF NOT EXISTS
  idx_deployments_one_active_per_device
ON Deployments (device_id)
WHERE status = 'ACTIVE';


CREATE TABLE IF NOT EXISTS Heartbeats (
  heartbeat_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  device_id BIGINT NOT NULL
     REFERENCES Devices(device_id),

  recorded_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

  cpu_pct DECIMAL(5,2)
     CHECK(cpu_pct BETWEEN 0 AND 100),

  memory_pct DECIMAL(5,2)
     CONSTRAINT heartbeats_memory_pct_check
     CHECK(memory_pct BETWEEN 0 AND 100),
 
  temperature_c DECIMAL(5,2)

);

CREATE INDEX IF NOT EXISTS idx_heartbeats_device_recorded_at
ON Heartbeats (device_id, recorded_at DESC);


CREATE TABLE IF NOT EXISTS Deployment_logs (
  log_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  deployment_id BIGINT NOT NULL
     REFERENCES Deployments(deployment_id),

  performed_by BIGINT
     REFERENCES Engineers(engineer_id),


  event_type VARCHAR(100) NOT NULL,
  status VARCHAR(30) NOT NULL,
  message TEXT,
  details JSONB,
  occurred_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
);


CREATE TABLE IF NOT EXISTS Inference_events (
  event_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  deployment_id BIGINT NOT NULL
     REFERENCES Deployments(deployment_id),

  occurred_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
  latency_ms INTEGER NOT NULL
    CHECK(latency_ms > 0),

  confidence DECIMAL(5,4)
    CHECK(confidence BETWEEN 0 AND 1),
  
  predicted_label VARCHAR(200),

  payload JSONB
);


CREATE TABLE IF NOT EXISTS Alerts (
  alert_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  device_id BIGINT NOT NULL
    REFERENCES Devices(device_id)
    ON DELETE RESTRICT,


  alert_type_id BIGINT NOT NULL
    REFERENCES Alert_types(alert_type_id)
    ON DELETE RESTRICT,

  raised_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
  resolved_at TIMESTAMPTZ,

  resolved_by BIGINT
    REFERENCES Engineers(engineer_id)
    ON DELETE SET NULL,

  rule_id BIGINT
     REFERENCES Alert_rules(rule_id)
     ON DELETE SET NULL,

  triggering_heartbeat_id BIGINT
    REFERENCES Heartbeats(heartbeat_id)
    ON DELETE SET NULL,

  triggering_event_id BIGINT
    REFERENCES Inference_events(event_id)
    ON DELETE SET NULL,

  CHECK(resolved_at IS NULL OR resolved_at >= raised_at),
  
  CHECK(resolved_by IS NULL OR resolved_at IS NOT NULL),
  
  CHECK(triggering_heartbeat_id IS NULL OR triggering_event_id IS NULL)

  
);
