-- Step 3: views, materialized view, roles, row-level security (safe to re-run)

-- VIEW: loans currently out, with readable names.
-- security_invoker = the view obeys the CALLER's row-level security
CREATE OR REPLACE VIEW v_active_loans WITH (security_invoker = true) AS
SELECT l.loan_id, m.full_name AS member, t.name AS title, b.name AS branch,
       l.borrowed_on, l.due_on, (current_date > l.due_on) AS overdue
FROM loan l
JOIN member m ON m.person_id = l.member_id
JOIN copy   c ON c.copy_id   = l.copy_id
JOIN title  t ON t.title_id  = c.title_id
JOIN branch b ON b.branch_id = c.branch_id
WHERE l.returned_on IS NULL;

-- MATERIALIZED VIEW: stored summary, must be refreshed to update
DROP MATERIALIZED VIEW IF EXISTS mv_title_popularity;
CREATE MATERIALIZED VIEW mv_title_popularity AS
SELECT t.title_id, t.name, count(l.loan_id) AS times_borrowed
FROM title t
LEFT JOIN copy c ON c.title_id = t.title_id
LEFT JOIN loan l ON l.copy_id  = c.copy_id
GROUP BY t.title_id, t.name;
CREATE UNIQUE INDEX ON mv_title_popularity (title_id);
-- later: REFRESH MATERIALIZED VIEW CONCURRENTLY mv_title_popularity;

-- ROLES (created only if missing)
DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname='app_read')  THEN CREATE ROLE app_read;  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname='app_write') THEN CREATE ROLE app_write; END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname='app_admin') THEN CREATE ROLE app_admin; END IF;
END $$;

REVOKE ALL ON ALL TABLES IN SCHEMA public FROM app_read, app_write, app_admin;

-- app_read: a member using the website
GRANT SELECT ON branch, category, title, author, title_author, copy,
                loan, v_active_loans, mv_title_popularity TO app_read;
GRANT SELECT (person_id, full_name, joined_on) ON member TO app_read;  -- no email/phones

-- app_write: a librarian at the desk
GRANT SELECT ON ALL TABLES IN SCHEMA public TO app_write;
GRANT INSERT, UPDATE ON loan, copy, fine TO app_write;
GRANT USAGE ON SEQUENCE person_id_seq TO app_write;
GRANT EXECUTE ON PROCEDURE borrow_copy(int,int), return_copy(int) TO app_write;

-- app_admin: everything
GRANT ALL ON ALL TABLES IN SCHEMA public TO app_admin;
GRANT ALL ON ALL SEQUENCES IN SCHEMA public TO app_admin;
GRANT EXECUTE ON ALL ROUTINES IN SCHEMA public TO app_admin;

-- ROW-LEVEL SECURITY on loan
ALTER TABLE loan ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS own_loans   ON loan;
DROP POLICY IF EXISTS staff_loans ON loan;

-- a reader sees only the loans of the member id set for the session
CREATE POLICY own_loans ON loan FOR SELECT TO app_read
  USING (member_id = nullif(current_setting('app.member_id', true), '')::int);
-- staff and admin see and change all loans
CREATE POLICY staff_loans ON loan FOR ALL TO app_write, app_admin
  USING (true) WITH CHECK (true);
