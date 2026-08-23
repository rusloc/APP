CREATE TABLE [raw].[customers] (

	[customer_id] bigint NOT NULL, 
	[customer_name] varchar(100) NULL, 
	[email] varchar(200) NULL, 
	[country_code] varchar(2) NULL, 
	[segment] varchar(20) NULL, 
	[credit_limit] decimal(12,2) NULL, 
	[is_active] bit NULL, 
	[modified_at] datetime2(6) NULL
);