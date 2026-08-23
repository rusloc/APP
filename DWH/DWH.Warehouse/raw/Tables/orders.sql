CREATE TABLE [raw].[orders] (

	[order_id] bigint NOT NULL, 
	[customer_id] bigint NULL, 
	[order_status] varchar(20) NULL, 
	[currency] char(3) NULL, 
	[created_at] datetime2(6) NULL, 
	[updated_at] datetime2(6) NULL, 
	[is_deleted] bit NULL
);