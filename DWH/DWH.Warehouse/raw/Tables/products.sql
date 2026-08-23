CREATE TABLE [raw].[products] (

	[product_id] bigint NOT NULL, 
	[product_name] varchar(100) NULL, 
	[category] varchar(20) NULL, 
	[unit_price] decimal(12,2) NULL, 
	[is_discontinued] bit NULL, 
	[modified_at] datetime2(6) NULL
);