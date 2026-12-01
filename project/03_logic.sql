-- Step 2: functions, trigger, procedures (safe to re-run)

-- FUNCTION 1: late fee = 50 per day late
CREATE OR REPLACE FUNCTION fine_amount(p_due date, p_returned date)
RETURNS numeric LANGUAGE plpgsql IMMUTABLE AS $$
BEGIN
    RETURN GREATEST(p_returned - p_due, 0) * 50;
END $$;

-- FUNCTION 2: how many books a member has out now
CREATE OR REPLACE FUNCTION open_loans(p_member int)
RETURNS int LANGUAGE plpgsql AS $$
BEGIN
    RETURN (SELECT count(*) FROM loan
            WHERE member_id = p_member AND returned_on IS NULL);
END $$;

-- TRIGGER: keep copy.status in step with loan
CREATE OR REPLACE FUNCTION sync_copy_status()
RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    UPDATE copy
    SET status = CASE WHEN NEW.returned_on IS NULL THEN 'loaned' ELSE 'available' END
    WHERE copy_id = NEW.copy_id;
    RETURN NEW;
END $$;

-- Fires on a new loan, or when a book is returned (not for old, finished loans)
CREATE OR REPLACE TRIGGER loan_opened
AFTER INSERT ON loan FOR EACH ROW
WHEN (NEW.returned_on IS NULL)
EXECUTE FUNCTION sync_copy_status();

CREATE OR REPLACE TRIGGER loan_closed
AFTER UPDATE OF returned_on ON loan FOR EACH ROW
WHEN (OLD.returned_on IS NULL AND NEW.returned_on IS NOT NULL)
EXECUTE FUNCTION sync_copy_status();

-- PROCEDURE 1: borrow a copy (the CRITICAL operation)
-- Run at the default isolation level, READ COMMITTED
CREATE OR REPLACE PROCEDURE borrow_copy(p_member int, p_copy int)
LANGUAGE plpgsql AS $$
DECLARE
    v_max    int;
    v_status text;
BEGIN
    -- Lock the member: stops two borrows both passing the loan limit
    SELECT max_loans INTO v_max FROM member
    WHERE person_id = p_member FOR UPDATE;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Member % does not exist', p_member;
    END IF;

    -- Lock the copy: a second borrower WAITS here until we finish
    SELECT status INTO v_status FROM copy
    WHERE copy_id = p_copy FOR UPDATE;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Copy % does not exist', p_copy;
    END IF;

    IF v_status <> 'available' THEN
        RAISE EXCEPTION 'Copy % is not available (%)', p_copy, v_status;
    END IF;
    IF open_loans(p_member) >= v_max THEN
        RAISE EXCEPTION 'Member % reached the limit of % loans', p_member, v_max;
    END IF;

    INSERT INTO loan (copy_id, member_id) VALUES (p_copy, p_member);
END $$;

-- PROCEDURE 2: return a copy and create a fine if late
CREATE OR REPLACE PROCEDURE return_copy(p_copy int)
LANGUAGE plpgsql AS $$
DECLARE
    v_loan loan%ROWTYPE;
BEGIN
    UPDATE loan SET returned_on = current_date
    WHERE copy_id = p_copy AND returned_on IS NULL
    RETURNING * INTO v_loan;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Copy % is not on loan', p_copy;
    END IF;

    IF fine_amount(v_loan.due_on, current_date) > 0 THEN
        INSERT INTO fine (loan_id, amount)
        VALUES (v_loan.loan_id, fine_amount(v_loan.due_on, current_date));
    END IF;
END $$;
