CREATE TABLE [raw].[order_lines] (

	[order_id] bigint NOT NULL, 
	[line_no] int NOT NULL, 
	[product_id] bigint NULL, 
	[quantity] int NULL, 
	[unit_price] decimal(12,2) NULL, 
	[discount_pct] int NULL, 
	[updated_at] datetime2(6) NULL
);