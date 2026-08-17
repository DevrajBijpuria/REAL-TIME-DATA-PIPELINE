--SCD1 
MERGE INTO customer AS c 
 USING customer_raw AS cr 
  ON  c.customer_id = cr.customer_id
   WHEN MATCHED AND ( 
        c.first_name  <> cr.first_name   OR 
        c.last_name   <> cr.last_name   OR
        c.email       <> cr.email       OR
        c.street      <> cr.street      OR
        c.city        <> cr.city        OR
        c.state       <> cr.state       OR
        c.country     <> cr.country
        ) 
      THEN UPDATE SET 
         c.first_name  = cr.first_name,
         c.last_name   = cr.last_name,
         c.email       = cr.email,
         c.street      = cr.street,
         c.city        = cr.city,
         c.state       = cr.state,
         c.country     = cr.country, 
         c.update_timestamp = CURRENT_TIMESTAMP()
    WHEN NOT MATCHED THEN  INSERT 
    (customer_id,first_name,last_name,email,street ,city ,state ,country)
    VALUES 
     (cr.customer_id, cr.first_name, cr.last_name, cr.email, cr.street, cr.city, cr.state, cr.country);

--creating the procedure for the merge query 
CREATE OR REPLACE PROCEDURE pdr_scd_demo()
RETURNS STRING NOT NULL
LANGUAGE JAVASCRIPT
AS
$$
  var cmd = `
    MERGE INTO customer c
    USING customer_raw cr
        ON c.customer_id = cr.customer_id
    WHEN MATCHED AND (
        c.first_name <> cr.first_name OR c.last_name <> cr.last_name OR
        c.email <> cr.email OR c.street <> cr.street OR
        c.city <> cr.city OR c.state <> cr.state OR c.country <> cr.country
    ) THEN UPDATE SET
        c.first_name = cr.first_name, c.last_name = cr.last_name,
        c.email = cr.email, c.street = cr.street,
        c.city = cr.city, c.state = cr.state, c.country = cr.country,
        c.update_timestamp = current_timestamp()
    WHEN NOT MATCHED THEN INSERT
        (customer_id, first_name, last_name, email, street, city, state, country)
        VALUES
        (cr.customer_id, cr.first_name, cr.last_name, cr.email, cr.street, cr.city, cr.state, cr.country);
  `;
  var cmd1 = "TRUNCATE TABLE SCD_DEMO.SCD2.customer_raw;";
  var sql = snowflake.createStatement({sqlText: cmd});
  var sql1 = snowflake.createStatement({sqlText: cmd1});
  var result = sql.execute();
  var result1 = sql1.execute();
  return cmd + '\n' + cmd1;
$$;

USE ROLE ACCOUNTADMIN;

GRANT USAGE ON WAREHOUSE COMPUTE_WH
TO ROLE SYSADMIN;

GRANT CREATE TASK
ON SCHEMA SCD.SCD2
TO ROLE SYSADMIN;

GRANT EXECUTE TASK
ON ACCOUNT
TO ROLE SYSADMIN;
-- created a task which will run every 1 min to call  the procedure
CREATE OR REPLACE TASK  SCD.SCD2.tsk_scd_raw 
  WAREHOUSE = COMPUTE_WH
  SCHEDULE ='1 minute'
  ERROR_ON_NONDETERMINISTIC_MERGE=FALSE 
AS 
  CALL pdr_scd_demo()

ALTER TASK tsk_scd_raw RESUME;