{{ config(materialized='table') }}

with numbers as (

    select top (40000) row_number() over (order by (select null)) - 1 as n
    from sys.all_columns as a
    cross join sys.all_columns as b

),

dates as (

    select dateadd(day, n, cast('{{ var("date_dim_start") }}' as date)) as date_day
    from numbers

),

final as (

    select
        cast(format(date_day, 'yyyyMMdd') as int)                        as date_key,
        date_day,
        year(date_day)                                                   as year_number,
        datepart(quarter, date_day)                                      as quarter_number,
        month(date_day)                                                  as month_number,
        cast(datename(month, date_day) as varchar(20))                   as month_name,
        datepart(iso_week, date_day)                                     as iso_week_number,
        (datediff(day, '1900-01-01', date_day) % 7) + 1                  as iso_weekday_number,
        cast(datename(weekday, date_day) as varchar(20))                 as weekday_name,
        cast(case when (datediff(day, '1900-01-01', date_day) % 7) >= 5 then 1 else 0 end as bit) as is_weekend,
        datefromparts(year(date_day), month(date_day), 1)                as month_start_date,
        eomonth(date_day)                                                as month_end_date
    from dates
    where date_day <= cast('{{ var("date_dim_end") }}' as date)

)

select * from final
