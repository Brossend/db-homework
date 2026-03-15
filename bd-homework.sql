set search_path to ivan_lyamtsev_hr, hr, public;

-- Задание 1

select
    concat_ws(' ', p.last_name, p.first_name, p.middle_name) as fio,
    p.dob,
    extract(year from age(current_date, p.dob))::int as years
from hr.employee e
join hr.person p
    on p.person_id = e.person_id
where extract(year from age(current_date, p.dob)) > 65;

-- Задание 2

select
    count(*) as count
from hr."position" p
left join hr.employee e
    on e.pos_id = p.pos_id
where e.emp_id is null;

-- Задание 3

with project_members as (
    select
        p.project_id,
        unnest(coalesce(p.employees_id, '{}'::int[])) as emp_id
    from hr.projects p

    union

    select
        p.project_id,
        p.assigned_id as emp_id
    from hr.projects p
    where p.assigned_id is not null
)
select
    p.name,
    p.employees_id,
    p.assigned_id,
    count(distinct pm.emp_id) as emp_count
from hr.projects p
left join project_members pm
    on pm.project_id = p.project_id
group by p.project_id, p.name, p.employees_id, p.assigned_id;

-- Задание 4

with salary_history as (
    select
        es.emp_id,
        es.salary,
        lag(es.salary) over (
            partition by es.emp_id
            order by es.effective_from, es.order_id
        ) as prev_salary
    from hr.employee_salary es
)
select
    sh.emp_id,
    sh.salary,
    sh.prev_salary,
    round((sh.salary - sh.prev_salary) * 100 / sh.prev_salary, 0)::int as change_percent
from salary_history sh
where sh.prev_salary is not null
  and sh.salary = sh.prev_salary * 1.25;

-- Задание 5

select
    t.year,
    round(avg(t.amount), 2) as avg_amount
from (
    select
        extract(year from p.created_at)::int as year,
        p.amount
    from hr.projects p
) t
group by t.year
order by t.year;

-- Задание 6

with salary_extremes as (
    select
        min(es.salary) as min_salary,
        max(es.salary) as max_salary
    from hr.employee_salary es
)
select
    concat_ws(' ', p.last_name, p.first_name, p.middle_name) as fio,
    es.salary
from hr.employee_salary es
join hr.employee e
    on e.emp_id = es.emp_id
join hr.person p
    on p.person_id = e.person_id
cross join salary_extremes se
where es.salary in (se.min_salary, se.max_salary);

-- Задание 7

with current_salary as (
    select distinct on (es.emp_id)
        es.emp_id,
        es.salary
    from hr.employee_salary es
    order by es.emp_id, es.effective_from desc, es.order_id desc
)
select
    cs.emp_id,
    cs.salary,
    coalesce((
        select string_agg(gs.grade::text, ', ' order by gs.grade)
        from hr.grade_salary gs
        where cs.salary between gs.min_salary and gs.max_salary
    ), '') as grades_as_string
from current_salary cs
order by cs.emp_id;


/*
    Перед выполнением задания 8 я создал свою схему.

    select current_database(), current_user, current_schema(); - Проверил, что я в workspace.

    create schema if not exists ivan_lyamtsev_hr; - Создал схему и проверил, что такой еще нет.

    Проверил, что она создалась:

    select schema_name
    from information_schema.schemata
    where schema_name = 'ivan_lyamtsev_hr';
*/

-- Задание 8

create or replace view ivan_lyamtsev_hr.employee_full_info_v as
with current_salary as (
    select distinct on (es.emp_id)
        es.emp_id,
        es.salary
    from hr.employee_salary es
    order by es.emp_id, es.effective_from desc, es.order_id desc
),
project_members as (
    select
        p.project_id,
        unnest(coalesce(p.employees_id, '{}'::int[])) as emp_id
    from hr.projects p

    union

    select
        p.project_id,
        p.assigned_id as emp_id
    from hr.projects p
    where p.assigned_id is not null
),
projects_by_employee as (
    select
        pm.emp_id,
        array_agg(distinct pm.project_id order by pm.project_id) as project_ids
    from project_members pm
    group by pm.emp_id
)
select
    concat_ws(' ', pr.last_name, pr.first_name, pr.middle_name) as "фио",
    pos.pos_title as "должность",
    s.unit_title as "подразделение",
    extract(year from age(current_date, pr.dob))::int as "кол-во лет",
    (
        extract(year from age(current_date, e.hire_date))::int * 12
        + extract(month from age(current_date, e.hire_date))::int
    ) as "кол-во месяцев",
    cs.salary as "оклад",
    coalesce(pbe.project_ids, '{}'::int[]) as "массив с проектами"
from hr.employee e
join hr.person pr
    on pr.person_id = e.person_id
join hr."position" pos
    on pos.pos_id = e.pos_id
left join hr.structure s
    on s.unit_id = pos.unit_id
left join current_salary cs
    on cs.emp_id = e.emp_id
left join projects_by_employee pbe
    on pbe.emp_id = e.emp_id;

-- Задание 8. Проверка представления

select *
from ivan_lyamtsev_hr.employee_full_info_v
limit 20;
