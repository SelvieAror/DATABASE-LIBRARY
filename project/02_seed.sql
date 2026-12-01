-- Small hand-written sample data (the big generated data set comes later)
INSERT INTO branch (name, address) VALUES
 ('Central', ROW('1 Marina Rd','Lagos','101001')),
 ('Yaba',    ROW('22 Herbert Macaulay Way','Lagos','101212'));

INSERT INTO member (full_name, email, phones, max_loans) VALUES
 ('Ada Obi',    'ada@example.com',   '{"0801-000-0001"}', 3),
 ('Tunde Bello','tunde@example.com', '{"0801-000-0002","0801-000-0003"}', 5);

INSERT INTO librarian (full_name, email, branch_id, hired_on) VALUES
 ('Ngozi Eze', 'ngozi@example.com', 1, '2022-03-01');

INSERT INTO category (name) VALUES ('Fiction'), ('Computing');

INSERT INTO title (isbn, name, category_id, publish_year, keywords) VALUES
 ('ISBN-001','Things Fall Apart',1,1958,'{classic,africa}'),
 ('ISBN-002','Database Basics',  2,2020,'{sql,databases}');

INSERT INTO author (full_name) VALUES ('Chinua Achebe'), ('Sample Author');
INSERT INTO title_author VALUES (1,1), (2,2);

INSERT INTO copy (title_id, branch_id, barcode) VALUES
 (1,1,'BC-0001'), (1,2,'BC-0002'), (2,1,'BC-0003');

INSERT INTO loan (copy_id, member_id, borrowed_on, due_on, returned_on)
VALUES (1, 1, '2026-10-01', '2026-10-15', '2026-10-20');
INSERT INTO fine (loan_id, amount) VALUES (1, 250.00);

INSERT INTO loan (copy_id, member_id) VALUES (3, 2);
UPDATE copy SET status = 'loaned' WHERE copy_id = 3;
