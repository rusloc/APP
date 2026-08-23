CREATE TABLE [raw].[events] (

	[event_id] bigint NOT NULL, 
	[customer_id] bigint NULL, 
	[event_type] varchar(20) NULL, 
	[event_at] datetime2(6) NULL, 
	[session_id] varchar(10) NULL, 
	[page] varchar(50) NULL
);