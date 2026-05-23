create schema if not exists raw;

create table raw.customers (
    customer_id  int primary key,
    full_name    text not null,
    email        text not null,
    country_code text not null,
    signed_up_at timestamp not null,
    updated_at   timestamp not null
);

create table raw.orders (
    order_id     int primary key,
    customer_id  int not null references raw.customers(customer_id),
    ordered_at   timestamp not null,
    status       text not null,
    total_cents  int not null
);

insert into raw.customers values
    (1, 'Aisha Khan',       'aisha@example.com',    'MY', '2024-01-04 10:11:00', '2024-01-04 10:11:00'),
    (2, 'Ben Carter',       'ben@example.com',      'US', '2024-01-09 14:22:00', '2024-03-01 09:00:00'),
    (3, 'Chiamaka Obi',     'chi@example.com',      'NG', '2024-02-01 08:00:00', '2024-02-01 08:00:00'),
    (4, 'Daichi Yamamoto',  'daichi@example.com',   'JP', '2024-02-15 19:45:00', '2024-02-15 19:45:00'),
    (5, 'Elena Rossi',      'elena@example.com',    'IT', '2024-03-03 12:30:00', '2024-03-03 12:30:00'),
    (6, 'Farouk Idris',     'farouk@example.com',   'MY', '2024-03-12 07:15:00', '2024-04-01 11:00:00'),
    (7, 'Grace Park',       'grace@example.com',    'KR', '2024-04-01 22:00:00', '2024-04-01 22:00:00'),
    (8, 'Hugo Martin',      'hugo@example.com',     'FR', '2024-04-18 09:09:00', '2024-04-18 09:09:00');

insert into raw.orders values
    (1001, 1, '2024-01-10 11:00:00', 'completed', 4500),
    (1002, 1, '2024-02-14 16:20:00', 'completed', 12000),
    (1003, 2, '2024-01-22 09:00:00', 'completed', 8500),
    (1004, 2, '2024-03-05 13:45:00', 'returned',  3200),
    (1005, 3, '2024-02-10 10:10:00', 'completed', 6700),
    (1006, 4, '2024-02-20 21:00:00', 'completed', 4400),
    (1007, 4, '2024-03-15 18:30:00', 'completed', 9900),
    (1008, 5, '2024-03-08 15:00:00', 'shipped',   5500),
    (1009, 6, '2024-03-18 08:00:00', 'completed', 2200),
    (1010, 6, '2024-04-02 12:00:00', 'placed',    7300),
    (1011, 7, '2024-04-10 19:30:00', 'completed',13400),
    (1012, 8, '2024-04-22 11:00:00', 'completed', 4900),
    (1013, 1, '2024-04-25 14:00:00', 'placed',    8800);
