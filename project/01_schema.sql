-- Library network: PostgreSQL object-relational core (step 1: schema)

-- COMPOSITE TYPE: an address is one value made of several fields
CREATE TYPE address_t AS (
    street      text,
    city        text,
    postal_code text
);

CREATE TABLE branch (
    branch_id int GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    name      text      NOT NULL UNIQUE,
    address   address_t NOT NULL
);

-- INHERITANCE: members and librarians are both people
CREATE SEQUENCE person_id_seq;

CREATE TABLE person (
    person_id int  NOT NULL DEFAULT nextval('person_id_seq'),
    full_name text NOT NULL,
    email     text NOT NULL CHECK (email LIKE '%_@_%'),
    phones    text[] NOT NULL DEFAULT '{}',      -- ARRAY column
    CHECK (false) NO INHERIT                     -- no rows directly in person
);

-- PK and UNIQUE are NOT inherited, so each child declares its own
CREATE TABLE member (
    joined_on date NOT NULL DEFAULT current_date,
    max_loans int  NOT NULL DEFAULT 3 CHECK (max_loans BETWEEN 1 AND 10),
    PRIMARY KEY (person_id),
    UNIQUE (email)
) INHERITS (person);

CREATE TABLE librarian (
    branch_id int  NOT NULL REFERENCES branch,
    hired_on  date NOT NULL,
    PRIMARY KEY (person_id),
    UNIQUE (email)
) INHERITS (person);

CREATE TABLE category (
    category_id int GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    name        text NOT NULL UNIQUE
);

-- A "title" is the work; a "copy" is a physical object on a shelf
CREATE TABLE title (
    title_id     int GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    isbn         text NOT NULL UNIQUE,
    name         text NOT NULL,
    category_id  int  NOT NULL REFERENCES category,
    publish_year int  CHECK (publish_year BETWEEN 1450 AND 2100),
    keywords     text[] NOT NULL DEFAULT '{}'    -- ARRAY column (GIN index later)
);

-- Authors are normalized (not an array): they are shared between titles
CREATE TABLE author (
    author_id int GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    full_name text NOT NULL
);

CREATE TABLE title_author (
    title_id  int NOT NULL REFERENCES title ON DELETE CASCADE,
    author_id int NOT NULL REFERENCES author,
    PRIMARY KEY (title_id, author_id)
);

CREATE TABLE copy (
    copy_id   int GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    title_id  int  NOT NULL REFERENCES title,
    branch_id int  NOT NULL REFERENCES branch,
    barcode   text NOT NULL UNIQUE,
    status    text NOT NULL DEFAULT 'available'
              CHECK (status IN ('available', 'loaned', 'lost', 'repair'))
);

-- The main "event" table
CREATE TABLE loan (
    loan_id     bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    copy_id     int  NOT NULL REFERENCES copy,
    member_id   int  NOT NULL REFERENCES member,
    borrowed_on date NOT NULL DEFAULT current_date,
    due_on      date NOT NULL DEFAULT current_date + 14,
    returned_on date,                            -- NULL = still out
    CHECK (due_on >= borrowed_on),
    CHECK (returned_on >= borrowed_on)
);

-- Safety net: a copy can have only ONE open loan at a time
CREATE UNIQUE INDEX one_open_loan_per_copy
    ON loan (copy_id) WHERE returned_on IS NULL;

CREATE TABLE fine (
    fine_id int GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    loan_id bigint       NOT NULL UNIQUE REFERENCES loan,
    amount  numeric(8,2) NOT NULL CHECK (amount > 0),
    paid    boolean      NOT NULL DEFAULT false
);
