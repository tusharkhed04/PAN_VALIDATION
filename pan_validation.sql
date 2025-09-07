-- Table: public.pan_number_dataset

-- DROP TABLE IF EXISTS public.pan_number_dataset;

CREATE TABLE IF NOT EXISTS public.pan_number_dataset
(
    pan_number text COLLATE pg_catalog."default"
)

TABLESPACE pg_default;

ALTER TABLE IF EXISTS public.pan_number_dataset
    OWNER to postgres;

SELECT * FROM pan_number_dataset;

-- 1. Identify and handle missing data
SELECT * FROM pan_number_dataset WHERE pan_number IS NULL; 

-- 2. Check for duplicates
SELECT pan_number, COUNT(1) 
FROM pan_number_dataset 
WHERE pan_number IS NOT NULL
GROUP BY pan_number
HAVING COUNT(1) > 1; 

-- 3. Handle leading/trailing spaces
SELECT *
FROM pan_number_dataset 
WHERE pan_number <> TRIM(pan_number);

-- 4. Correct letter case
SELECT *
FROM pan_number_dataset 
WHERE pan_number != UPPER(pan_number);

-- New cleaned table:
SELECT DISTINCT UPPER(TRIM(pan_number)) AS pan_number
FROM pan_number_dataset
WHERE pan_number IS NOT NULL 
AND TRIM(pan_number) != '';

-- Function to check if adjacent characters are repetative. 
-- Returns true if adjacent characters are adjacent else returns false

CREATE OR REPLACE FUNCTION check_adjacent_charecters(pan text)
RETURNS BOOLEAN 
LANGUAGE plpgsql
AS $$
BEGIN
	FOR i IN 1 ..(LENGTH(pan)-1)
	LOOP 
		IF SUBSTRING(pan, i, 1) = SUBSTRING(pan, i+1, 1)
		THEN
			RETURN TRUE; -- have adjacent charecters
		END IF;
	END LOOP;
	RETURN FALSE;
END;
$$ 

-- Function to check if characters are sequencial such as ABCDE, LMNOP, XYZ etc. 
-- Returns true if characters are sequencial else returns false

CREATE OR REPLACE FUNCTION check_char_sequence(pan text)
RETURNS BOOLEAN 
LANGUAGE plpgsql
AS $$
BEGIN
	FOR i IN 1 ..(LENGTH(pan)-1)
	LOOP 
		IF ASCII(SUBSTRING(pan, i+1,1)) - ASCII(SUBSTRING(pan, i,1)) != 1
		THEN 
			RETURN FALSE; -- string does not forming a sequence
		END IF;
	END LOOP;
	RETURN TRUE; -- string is forming a sequence
END;
$$ 

SELECT check_char_sequence('ABCFE');


-- regular expression to validate the pattern of PAN number

SELECT * 
FROM pan_number_dataset
WHERE pan_number ~'[A-Z]{5}[0-9]{4}[A-Z]$';

-- Valid Invalid PAN categorization 
CREATE OR REPLACE VIEW valid_invalid_pans
AS
WITH clened_pan AS
		(SELECT DISTINCT UPPER(TRIM(pan_number)) AS pan_number
		FROM pan_number_dataset
		WHERE pan_number IS NOT NULL
		AND TRIM(pan_number) != ''),
	valid_pan AS
		(SELECT *
		FROM clened_pan
		WHERE check_adjacent_charecters(pan_number) = FALSE
		AND check_char_sequence(SUBSTRING(pan_number, 1, 5)) = FALSE
		AND check_char_sequence(SUBSTRING(pan_number, 6, 4)) = FALSE
		AND pan_number ~'[A-Z]{5}[0-9]{4}[A-Z]$')
SELECT cln.pan_number
, CASE WHEN vld.pan_number IS NOT NULL
			THEN 'Valid PAN'
		ELSE 'Invalid PAN'
	END AS status
FROM clened_pan cln
LEFT JOIN valid_pan vld ON vld.pan_number = cln.pan_number;


SELECT * FROM valid_invalid_pans;

-- Summary report
pan_number_dataset
valid_invalid_pans
WITH cte AS
		(SELECT 
		  (SELECT COUNT(*) FROM pan_number_dataset) AS total_processed_records
		, COUNT(*) FILTER(WHERE status = 'Valid PAN') AS total_valid_pans
		, COUNT(*) FILTER(WHERE status = 'Invalid PAN') AS total_invalid_pans
		FROM valid_invalid_pans)
SELECT total_processed_records, total_valid_pans, total_invalid_pans
, (total_processed_records - (total_valid_pans + total_invalid_pans)) AS total_missing_pan
FROM cte;

