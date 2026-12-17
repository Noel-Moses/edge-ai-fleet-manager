 Edge AI Fleet Management System

A PostgreSQL-based system for managing edge AI devices, monitoring their performance, and tracking model deployments across multiple tenants.

I built this project to explore how databases can support real-world AI infrastructure, particularly systems that rely on connected devices and continuous sensor data.

 Features

- Manage tenants, engineers, devices, and locations.
- Track device health through CPU, memory, and temperature readings.
- Manage AI models, versions, and deployments.
- Record alerts, inference events, and deployment activity.
- Enforce data separation using PostgreSQL Row-Level Security (RLS).
- Use constraints, indexes, transactions, and triggers to maintain data integrity and improve performance.

 Tech Stack

- PostgreSQL 16
- SQL

 Project Structure

```text
edge-ai-fleet-manager/
├── sql/
│   ├── 01_schema.sql
│   ├── 02_seed.sql
│   ├── 03_queries_crud.sql
│   ├── 04_queries_advanced.sql
│   ├── 05_optimization.sql
│   └── 06_transactions_triggers.sql
└── README.md
```

 Getting Started

1. Install PostgreSQL.
2. Create a database named `edge_ai_fleet`.
3. Run the SQL files in order:

```bash
psql -d edge_ai_fleet -f sql/01_schema.sql
psql -d edge_ai_fleet -f sql/02_seed.sql
psql -d edge_ai_fleet -f sql/03_queries_crud.sql
psql -d edge_ai_fleet -f sql/04_queries_advanced.sql
psql -d edge_ai_fleet -f sql/05_optimization.sql
psql -d edge_ai_fleet -f sql/06_transactions_triggers.sql
```

 Project Status

The database schema, sample data, CRUD operations, advanced queries, and tenant-level security have been implemented and pushed to GitHub.

Author: Noel Moses
