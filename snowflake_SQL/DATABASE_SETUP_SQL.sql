CREATE DATABASE IF NOT EXISTS scd ;
USE DATABASE scd;
CREATE SCHEMA IF NOT EXISTS scd2;
USE SCHEMA scd2

-- STAGING TABLE WHERE RAW DATA IS STORED FROM S3
CREATE OR REPLACE TABLE customer_raw(
 customer_id NUMBER ,
 first_name VARCHAR ,
 last_name VARCHAR,
 email VARCHAR ,
 street VARCHAR,
 city VARCHAR,
 state VARCHAR,
 country VARCHAR
);

-- SCD1 where changes been  made are stored(overwritten)
CREATE OR REPLACE TABLE customer(
 customer_id NUMBER ,
 first_name VARCHAR ,
 last_name VARCHAR,
 email VARCHAR ,
 street VARCHAR,
 city VARCHAR,
 state VARCHAR,
 country VARCHAR,
 update_timestamp TIMESTAMP_NTZ DEFAULT CURRENT_TIMESTAMP()
);

--SCD2 for storing the history  of the changes 
CREATE OR REPLACE TABLE customer_history(
 customer_id NUMBER ,
 first_name VARCHAR ,
 last_name VARCHAR,
 email VARCHAR ,
 street VARCHAR,
 city VARCHAR,
 state VARCHAR,
 country VARCHAR,
 start_timestamp TIMESTAMP_NTZ DEFAULT CURRENT_TIMESTAMP(),
 end_timestamp TIMESTAMP_NTZ DEFAULT CURRENT_TIMESTAMP(),
 is_current BOOLEAN
);

CREATE OR REPLACE STREAM customer_table_changes ON TABLE customer;
