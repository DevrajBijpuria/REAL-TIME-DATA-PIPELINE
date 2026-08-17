
--creating a external  stage for inserting data from s3
CREATE OR REPLACE STAGE SCD.SCD2.customer_ext_stage 
   url= 's3://real-time-data-pipeline-devraj-bijpuria/stream_data'
   credentials=(aws_key_id='' aws_secret_key='');
   
--file foramt that need to be added 
CREATE OR REPLACE FILE FORMAT SCD.SCD2.CSV 
 TYPE = CSV 
 FIELD_DELIMITER=','
 SKIP_HEADER=1;

 --setting up  the snowpipe for auto ingestion of data to the customer raw table
 CREATE OR REPLACE PIPE customer_s3_pipe 
   AUTO_INGEST=TRUE 
   AS 
   COPY INTO customer_raw 
   FROM @customer_ext_stage
   FILE_FORMAT=CSV;

   