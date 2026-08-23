CREATE TABLE [raw].[fx_rates] (

	[rate_date] date NOT NULL, 
	[currency] char(3) NOT NULL, 
	[rate_to_eur] decimal(10,4) NULL
);