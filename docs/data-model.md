# BloodLink - Data Model

Version 0.2 (draft), 2026-12-13

Logical data model for BloodLink, based on [requirements.md](requirements.md).
Data types are generic here; Oracle-specific types follow in the SQL scripts.

## ER diagram

```mermaid
erDiagram
    DONOR ||--o{ APPOINTMENT : books
    DONATION_SITE ||--o{ APPOINTMENT : offers
    DONOR ||--o{ ELIGIBILITY_CHECK : undergoes
    APPOINTMENT |o--o| ELIGIBILITY_CHECK : "leads to"
    DONATION_SITE ||--o{ ELIGIBILITY_CHECK : "takes place at"
    ELIGIBILITY_CHECK ||--o| DONATION : allows
    DONATION ||--|{ BLOOD_BAG : produces
    BLOOD_BAG ||--o{ TEST_RESULT : has
    TEST_TYPE ||--o{ TEST_RESULT : "used in"
    BLOOD_BAG ||--o| QA_RELEASE : "released by"
    HOSPITAL ||--o{ BLOOD_ORDER : places
    BLOOD_ORDER |o--o{ BLOOD_BAG : contains
    APP_USER ||--o{ ELIGIBILITY_CHECK : "performs (physician)"
    APP_USER ||--o{ DONATION : "draws (nurse)"
    APP_USER ||--o{ TEST_RESULT : enters
    APP_USER ||--o{ QA_RELEASE : "releases / confirms"

    DONOR {
        int donor_id PK
        string first_name
        string last_name
        date birth_date
        string sex
        string phone
        string email
        string blood_group "empty until first lab test"
        timestamp created_at "set automatially"
    }
    DONATION_SITE {
        int site_id PK
        string name
        string address
        int slot_capacity "max donors per time slot"
    }
    APPOINTMENT {
        int appointment_id PK
        int donor_id FK
        int site_id FK
        datetime slot_start
        string status "BOOKED, CHECKED_IN, NO_SHOW, CANCELLED, COMPLETED"
    }
    ELIGIBILITY_CHECK {
        int check_id PK
        int donor_id FK
        int appointment_id FK "empty for walk-ins"
        int site_id FK
        int physician_id FK
        datetime checked_at
        decimal hemoglobin_g_dl
        int bp_systolic
        int bp_diastolic
        char questionnaire_ok "Y/N"
        char is_eligible "Y/N"
        string deferral_reason "only if not eligible"
        string deferral_type "TEMPORARY, PERMANENT; only if not eligible"
        date deferral_until "only if not eligible"
    }
    DONATION {
        int donation_id PK
        int check_id FK "unique, check must be eligible"
        int nurse_id FK
        datetime donated_at
        int volume_ml
    }
    BLOOD_BAG {
        string bag_id PK
        int donation_id FK
        date expiry_date "donated_at + 49 days"
        string status "IN_TESTING, RELEASED, BLOCKED, IN_STOCK, ALLOCATED, DELIVERED, EXPIRED, DISCARDED"
        string storage_location "empty until stored"
        int order_id FK "empty until allocated"
    }
    TEST_TYPE {
        string test_type_id PK "HIV, HBV, HCV, HEV, SYPHILIS, ABO_RH"
        string name
        char required_for_release "Y/N"
    }
    TEST_RESULT {
        string bag_id PK, FK
        string test_type_id PK, FK
        string result "NEGATIVE, POSITIVE, INCONCLUSIVE or blood group"
        datetime tested_at
        int entered_by FK
    }
    QA_RELEASE {
        string bag_id PK, FK
        int released_by FK
        datetime released_at
        int confirmed_by FK "must differ from released_by"
        datetime confirmed_at
    }
    HOSPITAL {
        int hospital_id PK
        string name
        string address
        string api_key_hash "only the hash is stored, never the key"
    }
    BLOOD_ORDER {
        int order_id PK
        int hospital_id FK
        string blood_group
        int quantity
        string urgency "ROUTINE, EMERGENCY"
        string status "RECEIVED, IN_PROGRESS, DELIVERED, CANCELLED"
        datetime ordered_at
    }
    APP_USER {
        int user_id PK
        string username
        string full_name
        string role "REGISTRATION, PHYSICIAN, NURSE, LAB, QA, STORAGE, ORDER_DESK, MANAGEMENT, ADMIN"
        char is_active "Y/N"
    }
```

## Design decisions

- **D-01: Donation and blood bag are separate tables (1:n).**
  In v1 every donation produces exactly one bag (A-01). In reality a donation is split into
  several components, so keeping them separate means the model does not have to change later.

- **D-02: Donation references the eligibility check, not the donor directly.**
  US-05 says a donation is only allowed after a passed check. With `donation.check_id` the
  database can enforce that. The donor and the appointment are reached through the check,
  so they are not stored twice. Walk-in donors are handled in the check (`appointment_id` empty).

- **D-03: Test results are stored in long format (one row per bag and test).**
  New test types (e.g. Parvo B19) only need a new row in `test_type`, not a new column.
  Each test keeps its own date and the user who entered it.

- **D-04: The blood group belongs to the donor, not to the bag.**
  The bag's blood group is found via donation -> eligibility_check -> donor (3NF).

- **D-05: QA release has its own table with `bag_id` as PK.**
  This allows at most one release per bag. The four-eyes rule
  (`confirmed_by` different from `released_by`) will be a CHECK constraint.

- **D-06: Status values are stored as text with a CHECK constraint**
  instead of separate lookup tables, to keep the model small.

## Open points

- Retests: the composite key (bag_id, test_type_id) allows only one result per test.
  In v1 a retest overwrites the result; the history is kept in the audit log (NFR-02).
- Audit log table: will be added together with the triggers in the SQL step.
- Redundancy check: `eligibility_check.site_id` can differ from `appointment.site_id`
  only by mistake. To be enforced by a trigger later.
- Cross-table rules (e.g. donation only after an eligible check) cannot be CHECK constraints, because CHECK only sees one row. They will be implemented with PL/SQL triggers.
