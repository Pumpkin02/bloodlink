-- Donors: people who give blood
CREATE TABLE donor (
    donor_id NUMBER GENERATED ALWAYS AS IDENTITY,
    first_name VARCHAR2(50 CHAR) NOT NULL,
    last_name VARCHAR2(50 CHAR) NOT NULL,
    birth_date DATE NOT NULL,
    sex CHAR(1) NOT NULL,
    phone VARCHAR2(30),
    email VARCHAR2(100),
    blood_group VARCHAR2(3),
    created_at TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL,

    CONSTRAINT pk_donor PRIMARY KEY (donor_id),
    CONSTRAINT ck_donor_sex CHECK (sex IN ('F', 'M')),
    CONSTRAINT ck_donor_blood_group
        CHECK (blood_group IN ('A+', 'A-', 'B+', 'B-', 'AB+', 'AB-', 'O+', 'O-')),
    CONSTRAINT ck_donor_contact
        CHECK (phone IS NOT NULL OR email IS NOT NULL)
);

-- Donation sites: places where blood is taken
CREATE TABLE donation_site (
    site_id NUMBER GENERATED ALWAYS AS IDENTITY,
    name VARCHAR2(100 CHAR) NOT NULL,
    address VARCHAR2(200 CHAR) NOT NULL,
    slot_capacity NUMBER(3) NOT NULL,

    CONSTRAINT pk_donation_site PRIMARY KEY (site_id),
    CONSTRAINT uq_donation_site_name UNIQUE (name),
    CONSTRAINT ck_donation_site_capacity CHECK (slot_capacity > 0)
);

-- Appointments: scheduled blood donations
CREATE TABLE appointment (
    appointment_id NUMBER GENERATED ALWAYS AS IDENTITY,
    donor_id NUMBER NOT NULL,
    site_id NUMBER NOT NULL,
    slot_start TIMESTAMP NOT NULL,
    status VARCHAR2(20) DEFAULT 'BOOKED' NOT NULL,

    CONSTRAINT pk_appointment PRIMARY KEY (appointment_id),
    CONSTRAINT fk_appointment_donor FOREIGN KEY (donor_id) REFERENCES donor (donor_id),
    CONSTRAINT fk_appointment_site FOREIGN KEY (site_id) REFERENCES donation_site (site_id),
    CONSTRAINT ck_appointment_status CHECK (status IN ('BOOKED', 'CHECKED_IN', 'NO_SHOW', 'CANCELLED', 'COMPLETED'))
);

-- App users: people who can log in to the system
CREATE TABLE app_user (
    user_id NUMBER GENERATED ALWAYS AS IDENTITY,
    username VARCHAR2(50 CHAR) NOT NULL,
    full_name VARCHAR2(100 CHAR) NOT NULL,
    role VARCHAR2(20) NOT NULL,
    is_active CHAR(1) DEFAULT 'Y' NOT NULL,

    CONSTRAINT pk_app_user PRIMARY KEY (user_id),
    CONSTRAINT uq_app_user_username UNIQUE (username),
    CONSTRAINT ck_app_user_role CHECK (role IN ('REGISTRATION', 'PHYSICIAN', 'NURSE', 'LAB', 'QA', 'STORAGE', 'ORDER_DESK', 'MANAGEMENT', 'ADMIN')),
    CONSTRAINT ck_app_user_is_active CHECK (is_active IN ('Y', 'N'))
);

-- Eligibility checks: performed by physicians to determine if a donor can donate blood
CREATE TABLE eligibility_check (
    check_id NUMBER GENERATED ALWAYS AS IDENTITY,
    donor_id NUMBER NOT NULL,
    appointment_id NUMBER,
    site_id NUMBER NOT NULL,
    physician_id NUMBER NOT NULL,
    hemoglobin_g_dl NUMBER(4, 1),
    questionnaire_ok CHAR(1) NOT NULL,
    is_eligible CHAR(1) NOT NULL,
    checked_at TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL,
    deferral_reason VARCHAR2(200 CHAR),
    bp_systolic NUMBER(3),
    bp_diastolic NUMBER(3),
    deferral_until DATE,
    deferral_type VARCHAR2(9),

    CONSTRAINT pk_ec PRIMARY KEY (check_id),
    CONSTRAINT fk_ec_donor FOREIGN KEY (donor_id) REFERENCES donor (donor_id),
    CONSTRAINT fk_ec_appointment FOREIGN KEY (appointment_id) REFERENCES appointment (appointment_id),
    CONSTRAINT fk_ec_donation_site FOREIGN KEY (site_id) REFERENCES donation_site (site_id),
    CONSTRAINT fk_ec_physician FOREIGN KEY (physician_id) REFERENCES app_user (user_id),
    CONSTRAINT ck_ec_questionnaire_ok CHECK (questionnaire_ok IN ('Y', 'N')),
    CONSTRAINT ck_ec_is_eligible CHECK (is_eligible IN ('Y', 'N')),
    CONSTRAINT ck_ec_hb CHECK (hemoglobin_g_dl BETWEEN 3 AND 25),
    CONSTRAINT ck_ec_deferral_type CHECK (deferral_type IN ('TEMPORARY', 'PERMANENT')),
    CONSTRAINT ck_ec_questionnaire_required CHECK (
        is_eligible = 'N' OR questionnaire_ok = 'Y'
    ),
    CONSTRAINT ck_ec_deferral_after_check CHECK (deferral_until IS NULL OR deferral_until > CAST(checked_at AS DATE)),
    CONSTRAINT ck_ec_eligible_measured CHECK (
        is_eligible = 'N'
        OR (hemoglobin_g_dl IS NOT NULL AND bp_systolic IS NOT NULL AND bp_diastolic IS NOT NULL)
    ),

    -- Eligible donors have no deferral data at all
    CONSTRAINT ck_ec_eligible_no_deferral CHECK (
        is_eligible = 'N'
        OR (deferral_type IS NULL AND deferral_reason IS NULL AND deferral_until IS NULL)
    ),
    -- Not eligible: type and reason are required
    CONSTRAINT ck_ec_not_eligible_required CHECK (
        is_eligible = 'Y'
        OR (deferral_type IS NOT NULL AND deferral_reason IS NOT NULL)
    ),
    -- Temporary deferral needs an end date, permanent deferral must not have one
    CONSTRAINT ck_ec_deferral_until CHECK (
        deferral_type IS NULL
        OR (deferral_type = 'TEMPORARY' AND deferral_until IS NOT NULL)
        OR (deferral_type = 'PERMANENT' AND deferral_until IS NULL)
    )
);

-- Hospitals: places that order blood
CREATE TABLE hospital (
    hospital_id NUMBER GENERATED ALWAYS AS IDENTITY,
    name VARCHAR2(100 CHAR) NOT NULL,
    address VARCHAR2(200 CHAR) NOT NULL,
    api_key_hash VARCHAR2(64 CHAR) NOT NULL,
    CONSTRAINT pk_hospital PRIMARY KEY (hospital_id),
    CONSTRAINT uq_hospital_name UNIQUE (name)
);

-- Blood orders: requests for blood from hospitals
CREATE TABLE blood_order (
    order_id NUMBER GENERATED ALWAYS AS IDENTITY,
    hospital_id NUMBER NOT NULL,
    blood_group VARCHAR2(3) NOT NULL,
    quantity NUMBER(3) NOT NULL,
    urgency VARCHAR2(20) NOT NULL,
    status VARCHAR2(20) DEFAULT 'RECEIVED' NOT NULL,
    ordered_at TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL,

    CONSTRAINT pk_blood_order PRIMARY KEY (order_id),
    CONSTRAINT fk_blood_order_hospital FOREIGN KEY (hospital_id) REFERENCES hospital (hospital_id),
    CONSTRAINT ck_blood_order_blood_group CHECK (blood_group IN ('A+', 'A-', 'B+', 'B-', 'AB+', 'AB-', 'O+', 'O-')),
    CONSTRAINT ck_blood_order_quantity CHECK (quantity > 0),
    CONSTRAINT ck_blood_order_urgency CHECK (urgency IN ('ROUTINE', 'EMERGENCY')),
    CONSTRAINT ck_blood_order_status CHECK (status IN ('RECEIVED', 'IN_PROGRESS', 'DELIVERED', 'CANCELLED'))
);


-- Donations: blood donations made by donors
CREATE TABLE donation (
    donation_id NUMBER GENERATED ALWAYS AS IDENTITY,
    check_id NUMBER NOT NULL,
    nurse_id NUMBER NOT NULL,
    donated_at TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL,
    volume_ml NUMBER NOT NULL,

    CONSTRAINT pk_donation PRIMARY KEY (donation_id),
    CONSTRAINT uq_donation_check UNIQUE (check_id),
    CONSTRAINT fk_donation_check FOREIGN KEY (check_id) REFERENCES eligibility_check (check_id),
    CONSTRAINT fk_donation_nurse FOREIGN KEY (nurse_id) REFERENCES app_user (user_id),
    CONSTRAINT ck_donation_volume CHECK (volume_ml BETWEEN 200 AND 600)
);

-- Blood bags: units of blood collected from donations
CREATE TABLE blood_bag (
    bag_id VARCHAR2(20 CHAR),
    donation_id NUMBER NOT NULL,
    expiry_date DATE NOT NULL,
    status VARCHAR2(20) DEFAULT 'IN_TESTING' NOT NULL,
    storage_location VARCHAR2(50 CHAR),
    order_id NUMBER,

    CONSTRAINT pk_blood_bag PRIMARY KEY (bag_id),
    CONSTRAINT fk_blood_bag_donation FOREIGN KEY (donation_id) REFERENCES donation (donation_id),
    CONSTRAINT fk_blood_bag_order FOREIGN KEY (order_id) REFERENCES blood_order (order_id),
    CONSTRAINT ck_blood_bag_status CHECK (status IN ('IN_TESTING', 'RELEASED', 'BLOCKED', 'IN_STOCK', 'ALLOCATED', 'DELIVERED', 'EXPIRED', 'DISCARDED')),
    CONSTRAINT ck_blood_bag_status_order CHECK (
        status NOT IN ('ALLOCATED', 'DELIVERED') OR order_id IS NOT NULL
    ),
    CONSTRAINT ck_blood_bag_status_storage CHECK (
        status  <> 'IN_STOCK' OR storage_location IS NOT NULL
    )
);

-- Test types: types of tests performed on blood donations
CREATE TABLE test_type (
    test_type_id VARCHAR2(20 CHAR),
    name VARCHAR2(100 CHAR) NOT NULL,
    required_for_release CHAR(1) DEFAULT 'Y' NOT NULL,

    CONSTRAINT pk_test_type PRIMARY KEY (test_type_id),
    CONSTRAINT ck_test_type_required_for_release CHECK (required_for_release IN ('Y', 'N'))
);

-- Test results: results of tests performed on blood donations
CREATE TABLE test_result (
    bag_id VARCHAR2(20 CHAR),
    test_type_id VARCHAR2(20 CHAR),
    result VARCHAR2(12) NOT NULL,
    tested_at TIMESTAMP NOT NULL,
    entered_by NUMBER NOT NULL,

    CONSTRAINT pk_test_result PRIMARY KEY (bag_id, test_type_id),
    CONSTRAINT fk_test_result_bag FOREIGN KEY (bag_id) REFERENCES blood_bag (bag_id),
    CONSTRAINT fk_test_result_test_type FOREIGN KEY (test_type_id) REFERENCES test_type (test_type_id),
    CONSTRAINT fk_test_result_entered_by FOREIGN KEY (entered_by) REFERENCES app_user (user_id),
    CONSTRAINT ck_test_result_result CHECK (
        (test_type_id = 'ABO_RH'
            AND result IN ('A+', 'A-', 'B+', 'B-', 'AB+', 'AB-', 'O+', 'O-', 'INCONCLUSIVE'))
        OR (test_type_id <> 'ABO_RH'
            AND result IN ('NEGATIVE', 'POSITIVE', 'INCONCLUSIVE'))
    )
);

-- QA release: records the release of blood bags after testing
CREATE TABLE qa_release (
    bag_id VARCHAR2(20 CHAR),
    released_by NUMBER NOT NULL,
    released_at TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL,
    confirmed_by NUMBER NOT NULL,
    confirmed_at TIMESTAMP NOT NULL,

    CONSTRAINT pk_qa_release PRIMARY KEY (bag_id),
    CONSTRAINT fk_qa_release_bag FOREIGN KEY (bag_id) REFERENCES blood_bag (bag_id),
    CONSTRAINT fk_qa_release_released_by FOREIGN KEY (released_by) REFERENCES app_user (user_id),
    CONSTRAINT fk_qa_release_confirmed_by FOREIGN KEY (confirmed_by) REFERENCES app_user (user_id),
    CONSTRAINT ck_qa_release_release_confirm CHECK (released_by <> confirmed_by),
    CONSTRAINT ck_qa_release_confirm_after_release CHECK (confirmed_at >= released_at)
);
